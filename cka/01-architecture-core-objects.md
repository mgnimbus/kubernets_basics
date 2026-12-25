# 01 · Architecture & Core Objects

Back to: [Progress](progress.md) · [Flashcards](FLASHCARDS.md#01-architecture-and-core-objects) · [00 Terminal speed](00-terminal-speed.md)

**Domain:** Cluster Architecture (25%), and the base for every other topic · **Est.:** 5h (2h sections + cards, 1.5h labs, 1h quiz + review, ½h gate) · **Prereqs:** [00](00-terminal-speed.md) (`k` alias, `$do` = `--dry-run=client -o yaml`, `$now` = `--force --grace-period 0`)

**Docs to know:** Concepts → Overview → Components · Getting started → Production environment → Container Runtimes · Workloads → Pods / ReplicaSet / Deployments · Overview → Namespaces, Labels and Selectors · [kubectl Quick Reference](https://kubernetes.io/docs/reference/kubectl/quick-reference/)

**Lab-verified:** not yet (offline checks: yq parse, `bash -n`, field names through `kubectl`, 2026-12-25). Run every block on the lab and note anything that differs.

**Setup:** the examples use namespace `app`: run `k create ns app` once per lab.

## Objectives
- Name every control-plane and node component, what it does, and where it runs on a kubeadm cluster.
- Map each component to its EKS equivalent, and say who operates it with a managed node group.
- Find which container runtime a node uses, and explain what CRI and OCI each standardise.
- Trace a `kubectl apply` from the API server to a running container.
- Create, label, select and scale Pods, ReplicaSets, Deployments and Namespaces imperatively in seconds.
- Tell namespaced resources from cluster-scoped ones, and find any resource's short name or API group.
- Read pod status and events, and map them to a cause.

## Flashcards

In [FLASHCARDS.md → 01 Architecture and Core Objects](FLASHCARDS.md#01-architecture-and-core-objects) (13 cards): the request path, then one per section below, in this order. Skim them daily while you're on 01 and 02.

## Mental model: a request's path

```text
kubectl ──► kube-apiserver ──► authn ► authz (RBAC) ► mutating admission ► schema validation ► validating admission ──► etcd
                 ▲
                 │ watch
   Deployment controller ─► creates ReplicaSet ─► ReplicaSet controller ─► creates Pods (no node yet)
   kube-scheduler ─► binds each Pod to a node (sets spec.nodeName)
   kubelet on that node ─► CRI (containerd): pull image, start containers ─► reports status to the apiserver
```

- Only the apiserver talks to etcd. Every other component watches the apiserver and writes back through it.
- Each controller fixes one gap between desired and actual state, so a missing step points at one component.

## Cluster components

A cluster is a set of small programs that each do one job and talk only through the apiserver. If you know which program does which job, and how it runs, a symptom tells you which one to look at.

```text
        kubectl
           │ HTTPS :6443
           ▼
┌─ cp: control plane ──────────────────────────────────────────┐
│                                                              │
│  kube-scheduler ──► kube-apiserver ◄── kube-controller-mgr   │
│                          │                                   │
│                          ▼ :2379                             │
│                        etcd                                  │
│                                                              │
│  plus everything in the box below: cp is a node too          │
└──────────────────────────▲───────────────────────────────────┘
                           │ kubelet, kube-proxy and the CNI agent
                           │ watch the apiserver and report to it
┌─ every node: cp, w1, w2 ─┴───────────────────────────────────┐
│                                                              │
│  kubelet ──CRI──► containerd ──► runc ──► containers         │
│  kube-proxy ────► iptables rules for Services                │
│  calico-node ───► pod network: IPs and routes                │
│                                                              │
└──────────────────────────────────────────────────────────────┘
```

- Arrows show who opens the connection. The apiserver doesn't push work to the scheduler or the controllers: they watch it for changes and write their results back.
- ⚠️ Running pods survive a control-plane outage. What stops is change: no scheduling, no scaling, no replacing of failed pods.
- ⚠️ The kubelet, the runtime, kube-proxy and the CNI agent run on **every** node, `cp` included. Many diagrams show them only on workers.

### Control plane: what each one does

- **kube-apiserver** is the front door. It authenticates, authorizes, admits and validates every request, stores the object in etcd, and streams changes to everyone who watches. It keeps no state of its own, so an HA cluster runs several behind a load balancer.
- **etcd** is the cluster's database: a key-value store holding every object, spec and status. Logs, metrics and images aren't in it.
  - It needs a majority of members to accept writes: 3 members survive the loss of 1, and 5 survive 2. The lab has one member, so losing `/var/lib/etcd` means losing the cluster unless you have a snapshot (topic 11).
  - ⚠️ By default the apiserver stores Secrets in etcd as plain text, so anyone who can read etcd or a snapshot can read them.
- **kube-scheduler** picks a node for each pod that has none. It filters out nodes that can't take the pod (requests, taints, affinity, volumes), scores the rest, and writes the winner to `spec.nodeName`. It starts nothing, and it never moves a pod that's already placed.
- **kube-controller-manager** is one process running many reconcile loops. Each one compares desired state with actual state and fixes the difference:

  | Loop | What it does |
  |---|---|
  | Deployment | creates and scales ReplicaSets |
  | ReplicaSet | creates and deletes pods to match `replicas` |
  | Node | marks a silent node `Unknown`, taints it, and evicts its pods about 5 minutes later |
  | EndpointSlice | lists the ready pod IPs behind each Service |
  | ServiceAccount | creates the `default` ServiceAccount in each namespace |
  | Job, CronJob, Namespace, … | the same pattern for their own kinds |

- **cloud-controller-manager** (optional) talks to a cloud API for load balancers, routes and node details. The kubeadm lab doesn't run one, so a `type: LoadBalancer` Service stays `<pending>`.

### Every node: what each one does

- **kubelet** is the node's agent. It registers the node, watches for pods bound to it, asks the runtime to start them, mounts volumes, runs the probes and reports status. It also serves port 10250, which the apiserver calls for `k logs` and `k exec`. It's a systemd service because something has to start the first containers.
- **Container runtime** (containerd here) pulls images and runs containers. See [Container runtime, CRI and OCI](#container-runtime-cri-and-oci).
- **kube-proxy** turns Services into rules in the node's kernel. Traffic doesn't pass through the kube-proxy process, so existing rules keep working when it's down.
  - It uses iptables by default. nftables is the newer mode; IPVS is deprecated (kubernetes.io for v1.37, checked 2026-12-22).
  - It's optional: some CNI plugins do this job themselves.
- **CNI agent** (`calico-node` here) gives pods their IPs and makes them reachable across nodes. kube-proxy handles only Service addresses; pod-to-pod traffic is the CNI's job.
- **CoreDNS** isn't a node component. It's an ordinary Deployment that resolves Service names.

### How each one runs, and where its logs are

| Component | Runs as (kubeadm) | Where | Read its logs with |
|---|---|---|---|
| kube-apiserver, etcd, kube-scheduler, kube-controller-manager | static pods | control-plane node, `/etc/kubernetes/manifests/` | `k logs -n kube-system <pod>`; `sudo crictl logs` when the apiserver is down |
| kubelet, containerd | systemd services | every node | `sudo journalctl -u kubelet`, `sudo journalctl -u containerd` |
| kube-proxy, CNI agent | DaemonSets in `kube-system` | every node | `k logs -n kube-system <pod>` |
| CoreDNS | Deployment in `kube-system` | any node | `k logs -n kube-system -l k8s-app=kube-dns` |

### What you see when one is down

Use this table backwards: start from the symptom.

| Down | Symptom |
|---|---|
| kube-apiserver | every `k` command fails: `The connection to the server … was refused` |
| etcd | the apiserver fails with it: timeouts, or it restarts in a loop |
| kube-scheduler | new pods stay `Pending` with **no events** |
| kube-controller-manager | a new Deployment gets no ReplicaSet, scaling does nothing, deleted pods aren't replaced |
| kubelet on one node | the node goes `NotReady` after about a minute; its pods can't be changed |
| containerd on one node | the node goes `NotReady` with `container runtime is down`; its running containers keep running, but `crictl` can't connect |
| kube-proxy on one node | Service changes don't reach that node; old rules keep working |
| CNI agent | new pods stay in `ContainerCreating` with `FailedCreatePodSandBox` |
| CoreDNS | names don't resolve, IP addresses still work |

### Commands

```bash
k get no -o wide                             # all Ready, same version
k get po -n kube-system -o wide              # control-plane pods are suffixed with the node name
k get ds,deploy -n kube-system               # kube-proxy, calico-node, coredns
ls /etc/kubernetes/manifests/                # on cp: the static pod manifests
systemctl status kubelet --no-pager          # on any node: active (running)
sudo journalctl -u kubelet -n 30 --no-pager  # its last log lines
sudo crictl ps --name kube-apiserver         # the container behind the pod, seen by the runtime
sudo crictl ps -a | grep -v Running          # exited containers, when k doesn't work
k get --raw='/readyz?verbose'                # the apiserver's own health checks, etcd included
```

## The same cluster on EKS

EKS runs the same components, but AWS operates the control plane and you operate the nodes. This section maps the lab to an EKS cluster with a **managed node group** (EC2 instances that EKS creates and replaces for you), so you can see what your work clusters do for you and what the exam expects you to do by hand.

```text
┌─ AWS's account: no login, no pods, no nodes to see ──────────┐
│  kube-apiserver ×2 or more      etcd ×3, across 3 AZs        │
│  kube-scheduler   kube-controller-manager   cloud controller │
└──────────────────────────▲───────────────────────────────────┘
                           │ 2–4 network interfaces that EKS
                           │ creates in your subnets
┌─ your account, your VPC ─┴───────────────────────────────────┐
│  managed node group = Auto Scaling group + launch template   │
│                                                              │
│  ┌─ EC2 node (EKS-optimized AL2023 AMI) ──────────────────┐  │
│  │  systemd:     kubelet, containerd (with runc)          │  │
│  │  DaemonSets:  aws-node (VPC CNI), kube-proxy           │  │
│  │  pods:        yours, plus the 2 CoreDNS replicas       │  │
│  └────────────────────────────────────────────────────────┘  │
└──────────────────────────────────────────────────────────────┘
```

- `kubectl get nodes` on EKS lists only your workers, and `kube-system` has no apiserver, etcd or scheduler pods. They exist, but in AWS's account.
- The worker side is nearly identical: same kubelet, same containerd, same kube-proxy DaemonSet. What you learn on `w1` applies to an EKS node.
- ⚠️ AWS builds patched AMIs, but **you** roll them out. A managed node group stays on its AMI until you start an update.
- ⚠️ Don't fix a managed node by hand and leave it: the next update or scale-in replaces the instance. Put the change in the launch template.
- With EKS Auto Mode, AWS runs the nodes too, and networking and DNS are built into them instead of running as DaemonSets and a Deployment.

EKS facts in this section: docs.aws.amazon.com and the `amazon-eks-ami` changelog, checked 2026-12-25.

### Component by component

| Piece | This lab (kubeadm on EC2) | EKS with a managed node group |
|---|---|---|
| kube-apiserver | one static pod on `cp` | at least two, run by AWS; you get an endpoint URL |
| etcd | one static pod, data in `/var/lib/etcd`; you back it up | three members across three AZs; no access |
| Scheduler, controller-manager | static pods; you can edit their flags | run by AWS; you can't edit their manifests |
| Control-plane logs | `k logs`, `crictl logs` | CloudWatch: `api`, `audit`, `authenticator`, `controllerManager`, `scheduler`. All off by default, and there's no etcd log |
| Data in etcd | plain text unless you set up encryption | encrypted with a KMS key by default since 1.28 |
| `kubectl` login | client certificate in `/etc/kubernetes/admin.conf` | an IAM identity, mapped by an access entry (older clusters: the `aws-auth` ConfigMap) |
| Load balancers | nothing creates them: `<pending>` | the built-in controller makes Classic LBs; the AWS Load Balancer Controller, if you install it, makes NLBs and ALBs |
| Node OS | Ubuntu 24.04 | Amazon Linux 2023 by default, or Bottlerocket |
| Runtime | containerd 2.2.1, runc 1.3.4 (Ubuntu's packages on 2026-12-25) | containerd 2.3.7, runc 1.4.4 (AL2023 AMI for 1.37, release 20261216) |
| CNI | Calico; pod IPs from `192.168.0.0/16`, inside the cluster only | VPC CNI (`aws-node`); pod IPs come from your subnets |
| Pods per node | 110, the kubelet default | limited by the instance's ENIs and IPs, and capped at 110 (250 above 30 vCPUs) |
| kube-proxy, CoreDNS | installed by `kubeadm init` | installed as add-ons; you update their versions |
| Storage | no StorageClass | EBS CSI driver, once you install the add-on |
| More nodes | change Terraform | change the group's desired size, or run Cluster Autoscaler |

⚠️ Pod IPs are the difference that bites most at work: on EKS, a subnet that runs out of free addresses leaves pods in `ContainerCreating`. With Calico's own range, that can't happen to your VPC.

### How a node joins

| Step | This lab | Managed node group |
|---|---|---|
| 1. The instance starts | Terraform | the Auto Scaling group, from the launch template |
| 2. kubelet and containerd are installed | `user_data` installs them with `apt` | already in the AMI |
| 3. The node learns where the cluster is | `kubeadm join <endpoint> --token … --discovery-token-ca-cert-hash …` | `nodeadm` reads a `NodeConfig` (cluster name, endpoint, CA, Service CIDR) that EKS puts in the user data |
| 4. The kubelet proves who it is | the token gets it a signed client certificate | the node's IAM role, allowed in by an access entry that EKS creates |
| 5. Pods get a network | Calico's DaemonSet starts on the node | `aws-node` starts on the node |
| 6. The node is `Ready` | `k get no` | `kubectl get nodes`, with the label `eks.amazonaws.com/nodegroup` |

**Fails when:** a step breaks, and the node never appears or stays `NotReady`. Missing from `get nodes`: steps 3–4 (endpoint, security group, token or IAM role). Listed but `NotReady`: usually step 5, the CNI. The split is the same on both.

### How a version upgrade runs

The order is the same in both worlds: control plane first, then nodes. What differs is that kubeadm upgrades a node **in place**, and a managed node group **replaces** it.

```text
kubeadm (topic 10)                      managed node group
──────────────────                      ──────────────────
kubeadm upgrade apply on cp             update the cluster version (AWS does it)
for each node:                          update the node group version:
  k drain <node>                          start new nodes from the new AMI
  upgrade the kubeadm package             wait until they are Ready
  kubeadm upgrade node                    cordon and drain an old node
  upgrade kubelet, restart it             terminate it
  k uncordon <node>                       repeat until no old node is left
                                        update vpc-cni, coredns, kube-proxy
```

- `updateConfig.maxUnavailable` sets how many nodes are replaced at once. The default is 1.
- An update respects PodDisruptionBudgets. If a node can't be drained in 15 minutes, the update fails with `PodEvictionFailure` unless you force it. The usual cause is a PDB that allows no disruption.
- ⚠️ Lowering the desired size, or an AZ rebalance, does **not** respect PDBs: after 15 minutes the node is terminated anyway.

### What the exam asks that EKS hides

| Task | Lab and exam | EKS | Topic |
|---|---|---|---|
| Fix a wrong apiserver or scheduler flag | edit `/etc/kubernetes/manifests/*.yaml` | not possible, and not your job | 01, 14 |
| Give a person access | sign a certificate, build a kubeconfig, add RBAC | IAM role, access entry, then an access policy or RBAC | 09 |
| Install or upgrade a cluster | `kubeadm` | EKS API, Terraform, `eksctl` | 10 |
| Back up and restore etcd | `etcdctl snapshot save`, `etcdutl snapshot restore` | no etcd access; back up the objects instead | 11 |
| Fix a `NotReady` node | `ssh`, `systemctl`, `journalctl`, repair it | often replace the instance; node auto repair can do that if you turn it on | 14 |

### Commands

Read-only. Run these on your laptop against a work cluster, not on the lab.

```bash
P=obsrv; R=ap-south-2                # AWS profile and region: change both to the cluster's
C=my-cluster; NG=my-nodegroup        # placeholders: your cluster and node group names
CTX=my-context                       # placeholder: its name in `kubectl config get-contexts`

aws eks describe-cluster --profile "$P" --region "$R" --name "$C" \
  --query 'cluster.{version:version,endpoint:endpoint,auth:accessConfig.authenticationMode,logs:logging.clusterLogging}'
aws eks describe-nodegroup --profile "$P" --region "$R" --cluster-name "$C" --nodegroup-name "$NG" \
  --query 'nodegroup.{version:version,ami:releaseVersion,os:amiType,size:scalingConfig,update:updateConfig,asg:resources.autoScalingGroups[].name}'
aws eks list-addons --profile "$P" --region "$R" --cluster-name "$C"            # vpc-cni, coredns, kube-proxy, …
aws eks list-access-entries --profile "$P" --region "$R" --cluster-name "$C"    # who can log in, node role included

kubectl --context "$CTX" get no -o wide -L eks.amazonaws.com/nodegroup          # VERSION ends in -eks-…, runtime is containerd://
kubectl --context "$CTX" get po -n kube-system -o wide                          # no etcd, apiserver or scheduler pods
kubectl --context "$CTX" get ds,deploy -n kube-system                           # aws-node, kube-proxy, coredns
```

## Container runtime, CRI and OCI

The kubelet can't start a container itself. It asks a **container runtime** on the same node, which pulls the image, isolates the process and starts it. Two standards keep the parts replaceable: **CRI** is how the kubelet talks to the runtime, and **OCI** is what images and low-level runtimes must look like.

```text
kubelet
  │   CRI: gRPC over /run/containerd/containerd.sock
  ▼
containerd                 high-level runtime: pulls and stores images,
  │                        creates the pod sandbox, calls the CNI plugin
  │   OCI runtime spec: a config.json plus a root filesystem
  ▼
containerd-shim-runc-v2    one per pod; stays as the containers' parent
  │
  ▼
runc                       low-level runtime: creates the namespaces and
  │                        cgroups, starts the process, then exits
  ▼
nginx                      an ordinary Linux process on the node
```

- **Why a runtime exists:** Linux has no "container" object. A container is a process with its own namespaces (what it can see), cgroups (what it can use) and root filesystem. Something has to set those up, and that's runc.
- **Why CRI exists:** without it, the kubelet would need its own code for every runtime. It had such code for Docker (dockershim) until 1.24 removed it. Now any runtime that speaks CRI v1 works.
- **Why OCI exists:** without it, an image built by one tool would run only on that tool's runtime. Because Docker builds OCI-compatible images, they run unchanged on containerd: your nodes don't need Docker.
- The runtime, not the kubelet, calls the CNI plugin when it creates a pod: config in `/etc/cni/net.d/`, binaries in `/opt/cni/bin/`. With no CNI config, the node stays `NotReady` with `cni plugin not initialized`.
- Every pod has one extra container, `pause`. It holds the pod's network namespace, so the IP survives when an app container restarts. `crictl ps` hides it; `crictl pods` shows the sandbox it belongs to.
- ⚠️ Containers keep running when containerd stops, because the shim is their parent, not containerd. The node goes `NotReady`, though, and nothing new starts there.

| OCI spec | What it defines | Where you meet it |
|---|---|---|
| Image | a manifest, a config (entrypoint, env) and layers | `crictl images`, `crictl inspecti <image>` |
| Distribution | the HTTP API for pushing and pulling | Docker Hub, ECR and `registry.k8s.io` all work the same way |
| Runtime | `config.json` + root filesystem, and create/start/kill/delete | `crictl inspect <id>`, under `runtimeSpec` |

| Runtime | Level | CRI socket | Where you'll see it |
|---|---|---|---|
| containerd | high | `/run/containerd/containerd.sock` | this lab; EKS on AL2023 and Bottlerocket |
| CRI-O | high | `/var/run/crio/crio.sock` | OpenShift |
| Docker Engine | high, needs the `cri-dockerd` adapter | `/run/cri-dockerd.sock` | clusters that kept Docker after 1.24 |
| runc | low | none: containerd or CRI-O runs it | the usual default under both |
| gVisor (`runsc`), Kata | low, with stronger isolation | none | chosen per pod with a RuntimeClass |

The interfaces come in threes: CRI for containers, CNI for pod networking, CSI for storage. Topic 13 covers them together.

### Find which runtime a node uses

Start with kubectl. Go to the node when you need the socket or the low-level runtime.

```bash
k get no -o wide                                   # last column, CONTAINER-RUNTIME: containerd://2.2.1
k get no -o custom-columns=NAME:.metadata.name,RUNTIME:.status.nodeInfo.containerRuntimeVersion

# on the node
sudo grep containerRuntimeEndpoint /var/lib/kubelet/config.yaml /var/lib/kubelet/instance-config.yaml   # the socket the kubelet uses
sudo crictl version                                # RuntimeName: containerd, RuntimeApiVersion: v1
sudo crictl info | grep -i defaultRuntimeName      # "runc": the low-level runtime
runc --version                                     # its version; "spec:" is the OCI runtime spec version
```

**Result:** the part before `://` is the high-level runtime: `containerd://`, `cri-o://` or `docker://`. On this lab all three nodes say `containerd://`. An EKS AL2023 node says the same, with a newer version.

**Fails when:** the runtime is down. `k get no` still shows the last value the kubelet reported, so check `systemctl is-active containerd` on the node. If `crictl` can't connect, compare its socket in `/etc/crictl.yaml` with the kubelet's.

**Doesn't do:** the kubectl column never shows runc. Only `crictl info` or `crictl inspect` does.

### Follow one container down to its process

Do this once. It makes every layer in the diagram visible.

```bash
k run peek --image=nginx:1.27 -n app
k get po peek -n app -o wide                       # note the NODE, then ssh to it

# on that node
CID=$(sudo crictl ps --name peek -q)
sudo crictl inspect "$CID" | jq '.info | {pid, runtimeType, oci: .runtimeSpec.ociVersion}'
PID=$(sudo crictl inspect "$CID" | jq .info.pid)
ps -o pid,ppid,cmd -p "$PID"                       # nginx: master process …
SHIM=$(ps -o ppid= -p "$PID" | tr -d ' ')
ps -o pid,ppid,cmd -p "$SHIM"                     # containerd-shim-runc-v2 …, whose own parent is PID 1
sudo lsns -p "$PID"                                # its namespaces: net, mnt, pid, ipc, uts, …
cat "/proc/$PID/cgroup"                            # a path with kubepods in it: where its limits live
```

**Result:** `runtimeType` is `io.containerd.runc.v2`, and nginx shows up in `ps` like any other process. There's no running `runc`: it exits once the container has started.

**Fails when:** you're on the wrong node. `crictl` sees only its own node, so `CID` is empty.

### Configure containerd for Kubernetes

Use it when you prepare a node by hand (topic 10), or when the kubelet can't talk to the runtime. The lab's `user_data` already did this. The kubelet and the runtime must use the same **cgroup driver**, and on a systemd distribution that's `systemd`.

```toml
# /etc/containerd/config.toml, containerd 2.x
version = 3

[plugins.'io.containerd.cri.v1.runtime'.containerd.runtimes.runc.options]
  SystemdCgroup = true
```

```bash
containerd config default | sudo tee /etc/containerd/config.toml >/dev/null        # a full file with CRI enabled
sudo sed -i 's/SystemdCgroup = false/SystemdCgroup = true/' /etc/containerd/config.toml
sudo systemctl restart containerd
grep SystemdCgroup /etc/containerd/config.toml                                     # true
sudo grep cgroupDriver /var/lib/kubelet/config.yaml                                # systemd, once kubeadm has run
```

**Result:** `sudo crictl info` answers without an error and the node goes `Ready`. Running containers aren't restarted.

**Fails when:**
- CRI is switched off. containerd packages from Docker's repository ship with `disabled_plugins = ["cri"]`, and `kubeadm init` stops at preflight with `container runtime is not running` and `unknown service runtime.v1.RuntimeService`. Write the default config as above and restart.
- The drivers differ. Pods, control plane included, restart again and again after an install that looked fine. containerd 2.x tells the kubelet which driver it uses, so this mostly hits containerd 1.x, where the table is named `plugins."io.containerd.grpc.v1.cri"…` instead.

### Run a pod with another runtime: RuntimeClass

Use it when some pods need stronger isolation than runc gives. A RuntimeClass gives a cluster-wide name to a **handler**, which is a runtime entry in the node's containerd config.

```yaml
apiVersion: node.k8s.io/v1
kind: RuntimeClass
metadata:
  name: plain                    # cluster-scoped, so no namespace
handler: runc                    # must match runtimes.<name> in config.toml
---
apiVersion: v1
kind: Pod
metadata:
  name: with-class
  namespace: app
spec:
  runtimeClassName: plain        # pod level, beside containers
  containers:
    - name: nginx
      image: nginx:1.27
```

**Result:** the pod runs. `runc` is the default handler anyway, so nothing else changes, but you've tested the whole path. For gVisor you'd install `runsc` on the nodes, add it to `config.toml`, and set `handler: runsc`.

**Fails when:** the RuntimeClass doesn't exist: the pod is rejected on create with `RuntimeClass "…" not found`. If the class exists but the node has no such handler, the pod doesn't start, and `k describe po` shows `no runtime for "runsc" is configured`.

**Doesn't do:** it installs nothing. If only some nodes have the runtime, set `scheduling.nodeSelector` in the RuntimeClass so pods land there.

### Commands

`crictl` is the tool to know: it works with any CRI runtime and still answers when the apiserver is down. `ctr` is containerd's own debug tool.

| You want | `docker` habit | On a node |
|---|---|---|
| running containers | `docker ps` | `sudo crictl ps` |
| all containers, exited too | `docker ps -a` | `sudo crictl ps -a` |
| logs | `docker logs <id>` | `sudo crictl logs <id>` |
| a shell | `docker exec -it <id> sh` | `sudo crictl exec -it <id> sh` |
| images | `docker images` | `sudo crictl images` |
| details | `docker inspect <id>` | `sudo crictl inspect <id>` |
| build an image | `docker build` | not possible: build elsewhere, push to a registry |

```bash
sudo crictl pods                                   # pod sandboxes on this node
sudo crictl ps -a --name kube-apiserver            # works without the apiserver
sudo crictl pull nginx:1.27                        # test a pull without a pod
sudo ctr -n k8s.io containers ls                   # ⚠️ without -n k8s.io the list is empty
systemctl status containerd --no-pager
sudo journalctl -u containerd -n 30 --no-pager
k get runtimeclass                                 # empty on a fresh cluster
k delete po peek with-class -n app $now
k delete runtimeclass plain
```

⚠️ Don't use `crictl stop` or `crictl rm` to fix a pod: the kubelet starts the container again. Change the pod or its manifest instead.

## Static pods

A static pod is started by one kubelet from a file on its node, without the apiserver, scheduler or any controller. That's how kubeadm solves the chicken-and-egg problem: the control plane itself runs this way.

- The kubelet watches `staticPodPath` (`/etc/kubernetes/manifests/` on kubeadm). Add a file and the pod starts; change it and the pod is recreated; remove it and the pod stops.
- The apiserver shows a read-only **mirror pod** named `<pod>-<node>` whose `ownerReferences` kind is `Node`.
- ⚠️ `k delete` on a mirror pod does nothing lasting; the kubelet recreates it. Remove the file to stop it.
- The file must be a plain Pod, not a Deployment. It can't use a ServiceAccount, ConfigMap or Secret, because the kubelet can't rely on the apiserver.
- It always runs on the node that holds the file, so `ssh` to the right node first.

### Run your own

Use it when a task says "static pod", or "a pod managed by the kubelet on node X".

```yaml
# /etc/kubernetes/manifests/static-web.yaml
apiVersion: v1
kind: Pod
metadata:
  name: static-web
  namespace: default
spec:
  containers:
    - name: nginx
      image: nginx:1.27
```

**Result:** within about 20 seconds `k get po -n default` shows `static-web-cp`, `Running`, with the node name added.

**Fails when:** the YAML is invalid. No pod appears and kubectl shows nothing; the parse error is only in `sudo journalctl -u kubelet`. If a valid file is ignored, check that `staticPodPath` really is the directory you wrote to.

### Change a control-plane component

Use it to add an apiserver flag or fix a broken manifest. You edit the file; there's nothing to apply.

```bash
sudo cp /etc/kubernetes/manifests/kube-scheduler.yaml /root/                 # back up OUTSIDE the directory
sudo vim /etc/kubernetes/manifests/kube-scheduler.yaml                       # saving restarts it
sudo crictl ps --name kube-scheduler                                         # new container, age in seconds
k get po -n kube-system -l component=kube-scheduler                          # Running again
```

**Result:** the kubelet recreates that pod, usually within a minute. For the apiserver, `k` fails until it's back.

**Fails when:** a flag or path is wrong. The container exits again and again: `sudo crictl ps -a --name kube-scheduler` lists it as `Exited`, and `sudo crictl logs <id>` says why. ⚠️ Don't leave the backup in the manifests directory: the kubelet reads every file there except dotfiles, so it would run the copy too.

### Commands

```bash
sudo grep staticPodPath /var/lib/kubelet/config.yaml                     # find the directory
systemctl cat kubelet                                                    # or: ps aux | grep kubelet, look for --config
k run static-web --image=nginx:1.27 -n default $do | sudo tee /etc/kubernetes/manifests/static-web.yaml
k get po static-web-cp -n default                                        # the mirror pod
k get po static-web-cp -n default -o jsonpath='{.metadata.ownerReferences[0].kind}'   # Node
k delete po static-web-cp -n default                                     # comes back with a new AGE
sudo rm /etc/kubernetes/manifests/static-web.yaml                        # the only real delete
```

## Pod

A pod is the smallest thing Kubernetes runs: one or more containers that are always placed on the same node and share an address. Everything else (Deployments, Jobs, DaemonSets) only creates pods for you.

- Containers in a pod share a network namespace (one IP, `localhost` between them), IPC and volumes.
- A bare pod isn't replaced if it's deleted or its node dies. That's a controller's job.
- `restartPolicy`: `Always` (default; the only value Deployments, ReplicaSets and DaemonSets accept), `OnFailure` or `Never` (Jobs need one of these two). Restarts happen on the same node, with a growing delay: 10s, 20s, 40s, up to 5 minutes.
- `imagePullPolicy` defaults to `Always` for `:latest` or no tag, and to `IfNotPresent` for any other tag.
- ⚠️ Most of `spec` can't change on a running pod. The main exceptions are `containers[*].image`, extra `tolerations`, and resources through the `resize` subresource. For the rest, use [`replace --force`](#create-apply-replace).
- `containerPort` is only documentation. It opens nothing, and leaving it out blocks nothing.

### A pod that keeps running

Use it for a server you want to test. For anything real, use a Deployment.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: web
  namespace: app
  labels:
    app: web
    tier: fe
spec:
  containers:
    - name: web
      image: nginx:1.27
      ports:
        - containerPort: 80
```

**Result:** `k get po web -n app -o wide` shows `READY 1/1`, `Running`, a pod IP and the node. From any pod or node, `curl <pod-ip>` returns the nginx page.

**Fails when:** the image is wrong (`ErrImagePull`, `ImagePullBackOff`), or the program exits. ⚠️ busybox exits at once without a long-running command, so the pod ends `Completed` or `CrashLoopBackOff`.

### A pod that runs once and stops

Use it for a one-off command: a check, a migration, a script.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: once
  namespace: app
spec:
  restartPolicy: Never           # pod level, beside containers
  containers:
    - name: once
      image: busybox:1.36
      command: ["sh", "-c", "echo done"]
```

**Result:** `STATUS` ends as `Completed`, `READY 0/1`, and `k logs once -n app` prints `done`.

**Fails when:** the command exits non-zero. What you see depends on the policy:

| `restartPolicy` | Exit 0 | Exit 1 |
|---|---|---|
| `Always` | restarts, `CrashLoopBackOff` | restarts, `CrashLoopBackOff` |
| `OnFailure` | `Completed` | restarts, `CrashLoopBackOff` |
| `Never` | `Completed` | `Error`, no restart |

### Commands

```bash
k run web --image=nginx:1.27 -l app=web,tier=fe --port=80 -n app            # imperative
k run web --image=nginx:1.27 -l app=web,tier=fe --port=80 -n app $do > web.yaml
k apply -f web.yaml
k run once --image=busybox:1.36 --restart=Never -n app -- echo done         # Never; without the flag: Always
k run sleeper --image=busybox:1.36 -n app -- sleep 3600                     # sets args
k run sleeper-cmd --image=busybox:1.36 -n app --command -- sleep 3600       # sets command
k get po -n app -o wide                                                     # node and pod IP
k get po -A --field-selector spec.nodeName=w1                               # everything on one node
k exec -it web -n app -- sh
k set image po/web web=nginx:1.28 -n app                                    # container name = image; RESTARTS goes to 1
k delete po web -n app $now                                                 # skip the grace period (default 30s)
```

## Labels, selectors and annotations

Kubernetes objects don't hold lists of each other. A Service or a Deployment finds its pods by their labels, so a wrong label is enough to break a working app.

- Labels are short identifying key/values (value: up to 63 characters). Services, ReplicaSets, Deployments, NetworkPolicies and `-l` select on them.
- Several terms are ANDed. There is no OR between keys; `in (a,b)` is an OR between values of one key.
- Annotations hold non-identifying metadata (`kubernetes.io/change-cause`, tool config) and can be long. Nothing selects on them.
- ⚠️ Labels on a Deployment itself (`metadata.labels`) aren't the pods' labels. Those are in `spec.template.metadata.labels`, and a Service needs the second set.
- ⚠️ Changing a pod's label takes effect at once: it can leave its Service or its ReplicaSet.

### Put labels and annotations on an object

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: labelled
  namespace: app
  labels:
    app: web
    env: prod
  annotations:
    kubernetes.io/change-cause: "bump to 1.28"
spec:
  containers:
    - name: web
      image: nginx:1.27
```

**Result:** `k get po labelled -n app --show-labels` ends with `app=web,env=prod`. Annotations show up only in `describe` and `-o yaml`.

**Fails when:** you change an existing value without `--overwrite`: `error: 'env' already has a value (prod), and --overwrite is false`.

### Select with `-l`

Use it to list, delete or read logs for a group of objects.

| `-l` value | Matches objects where |
|---|---|
| `app=web` | `app` is `web` |
| `tier!=db` | `tier` isn't `db`, **or there is no `tier` at all** |
| `app=web,env=prod` | both are true |
| `'env in (prod,stg)'` | `env` is one of the two |
| `'env notin (dev)'` | `env` isn't `dev`, or is absent |
| `canary` | the key exists |
| `'!canary'` | the key doesn't exist |

**Fails when:** nothing matches. You get `No resources found`, not an error, so check the spelling with `--show-labels`. Quote anything with `!`, spaces or brackets, or the shell changes it.

### Select in a manifest

Use `matchLabels` for plain equality, and `matchExpressions` when you need a list or "key exists". A Service takes only a plain map.

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: picky
  namespace: app
spec:
  replicas: 1
  selector:
    matchLabels:
      app: picky
    matchExpressions:                # ANDed with matchLabels
      - key: track
        operator: In                 # In, NotIn, Exists, DoesNotExist
        values: ["stable", "canary"]
  template:
    metadata:
      labels:
        app: picky
        track: stable                # must satisfy both parts
    spec:
      containers:
        - name: nginx
          image: nginx:1.27
---
apiVersion: v1
kind: Service
metadata:
  name: picky
  namespace: app
spec:
  selector:
    app: picky                       # no matchLabels here
  ports:
    - port: 80
```

**Result:** `k get endpointslices -l kubernetes.io/service-name=picky -n app` lists the pod's IP.

**Fails when:** the Service selector doesn't match the pod labels. The Service exists and has a ClusterIP, but its endpoints are empty and connections are refused. It's the first thing to check when a Service "doesn't work".

### Commands

```bash
k label po web env=prod -n app
k label po web env=stg --overwrite -n app            # change a value
k label po web env- -n app                           # remove the key
k label po --all env=dev -n app                      # every pod in the namespace
k label no w1 disk=ssd                               # nodes are cluster-scoped: no -n
k get po -n app -L app,tier                          # labels as columns
k get po -n app --show-labels
k get po -n app -l 'app=web,tier!=db'
k get po -n app -l 'env in (prod,stg)'
k get po -n app -l '!canary'                         # key absent
k annotate deploy web kubernetes.io/change-cause="bump to 1.28" -n app
k get deploy web -n app -o jsonpath='{.spec.selector.matchLabels}'   # what a Deployment selects on
```

## ReplicaSet

A bare pod is gone when it's deleted or its node fails. A ReplicaSet keeps N copies running by counting the pods that match its selector and creating or deleting the difference. You almost never create one directly: a Deployment manages them.

- It only counts. It doesn't check that the pods it finds came from its own template.
- It **adopts** any existing pod that matches its selector and has no controller owner, so it may create fewer new pods than `replicas`. If there are already too many, it deletes the extra ones.
- ⚠️ Changing its template (e.g. the image) doesn't touch existing pods. Only a Deployment rolls them.
- The selector is immutable and must match the template labels.
- There is no `k create rs` generator: generate a Deployment, change `kind`, and delete `strategy` and `status`.

### Keep N copies running

```yaml
apiVersion: apps/v1
kind: ReplicaSet
metadata:
  name: orphan-rs
  namespace: app
spec:
  replicas: 3
  selector:
    matchLabels:
      app: orphan
  template:
    metadata:
      labels:
        app: orphan          # must match the selector
    spec:
      containers:
        - name: nginx
          image: nginx:1.27
```

**Result:** `k get rs orphan-rs -n app` shows `DESIRED 3`, `CURRENT 3`, `READY 3`. Delete a pod and a new one appears within seconds.

**Fails when:** pods can't be created (quota, a missing ServiceAccount). `CURRENT` stays low, there is no failing pod to look at, and `k describe rs orphan-rs -n app` shows `FailedCreate`.

### Adopt a pod, or take one out

Use it to understand odd pod counts, or to pull a broken pod out of service and keep it for debugging.

```bash
k run orphan --image=nginx:1.27 -l app=orphan -n app      # a bare pod that matches the selector
k apply -f rs.yaml                                        # creates 2 pods, not 3
k get po orphan -n app -o jsonpath='{.metadata.ownerReferences[0].name}'   # orphan-rs: adopted
k label po orphan app- -n app                             # take it out: it keeps running, without an owner
k get po -n app -L app                                    # 3 with the label, plus the orphan without it
```

**Result:** the ReplicaSet is back at 3 pods within seconds, and `orphan` stays until you delete it.

**Doesn't do:** adopt a pod that another controller owns.

### Commands

```bash
k create deploy orphan-rs --image=nginx:1.27 --replicas=3 -n app $do > rs.yaml
vim rs.yaml                                          # kind: ReplicaSet; remove strategy and status; labels app: orphan
k apply -f rs.yaml
k get rs,po -n app -w                                # watch it in a second pane
k describe rs orphan-rs -n app                       # events: SuccessfulCreate, FailedCreate
k scale rs orphan-rs --replicas=5 -n app
k delete rs orphan-rs -n app                         # also deletes its pods
# k delete rs orphan-rs -n app --cascade=orphan      # deletes only the ReplicaSet, keeps the pods
```

## Deployment

A ReplicaSet keeps pods running but can't update them. A Deployment adds that: every change to the pod template gets a new ReplicaSet, and the pods move over step by step, so you can also go back.

- Deployment → ReplicaSet → Pods. The names show it: `web` → `web-6d4b9c7f5b` → `web-6d4b9c7f5b-x2k8p`.
- Only a change under `spec.template` starts a rollout. Scaling doesn't.
- Default strategy `RollingUpdate`, with `maxSurge` and `maxUnavailable` both 25%. Old ReplicaSets are kept at 0 pods for rollback (10 by default).
- ⚠️ `spec.selector` is immutable and must match `spec.template.metadata.labels`, or the apiserver rejects the object.
- ⚠️ A pod you edit by hand is overwritten at the next rollout. Change the Deployment.

### Create one

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
  namespace: app
spec:
  replicas: 3
  selector:
    matchLabels:
      app: web
  template:                  # from here on: a pod, without apiVersion and kind
    metadata:
      labels:
        app: web
    spec:
      containers:
        - name: nginx
          image: nginx:1.27
          ports:
            - containerPort: 80
```

**Result:** a healthy `k get deploy web -n app` looks like this:

```text
NAME   READY   UP-TO-DATE   AVAILABLE   AGE
web    3/3     3            3           40s
```

| Column | Counts |
|---|---|
| `READY` | ready pods / wanted pods |
| `UP-TO-DATE` | pods running the current template |
| `AVAILABLE` | pods ready for at least `minReadySeconds` (0 by default) |

**Fails when:** the labels don't match: `selector does not match template labels`, and nothing is created. If it's created but stays at `0/3`, go down one level at a time: `k describe deploy`, then the ReplicaSet, then a pod.

### Change the image, and go back

Use it for every update. This is the short version; topic 03 covers rollouts in full.

```bash
k set image deploy/web nginx=nginx:1.28 -n app       # nginx = the container name, not the image
k rollout status deploy/web -n app                   # deployment "web" successfully rolled out
k get rs -n app                                      # the new ReplicaSet at 3, the old one at 0
k rollout undo deploy/web -n app                     # back to the previous template
```

**Fails when:** the new pods don't become ready, e.g. a tag that doesn't exist. The rollout stops by itself and the old pods keep serving. With 3 replicas you see `READY 3/3`, `UP-TO-DATE 1` and one extra pod in `ImagePullBackOff`. `k rollout status` hangs, and after 10 minutes it reports `exceeded its progress deadline`. ⚠️ `READY 3/3` alone doesn't prove that an update worked; check `UP-TO-DATE` too.

### Commands

```bash
k create deploy web --image=nginx:1.27 --replicas=3 --port=80 -n app        # imperative
k create deploy web --image=nginx:1.27 --replicas=3 --port=80 -n app $do > web-deploy.yaml
vim web-deploy.yaml                                                         # add what flags can't set
k apply -f web-deploy.yaml
k get deploy,rs,po -n app -l app=web                                        # all three levels
k describe deploy web -n app | sed -n '/Conditions/,$p'                     # conditions, ReplicaSets, events
k scale deploy web --replicas=5 -n app                                      # same ReplicaSet, more pods
# k autoscale deploy web --min=2 --max=5 --cpu=70% -n app                   # topic 03: needs metrics-server
k rollout restart deploy/web -n app                                         # new pods, same template
k delete deploy web -n app                                                  # also deletes its ReplicaSets and pods
```

## Namespace

A namespace divides one cluster into parts. Names have to be unique only inside it, and quotas, RBAC roles and network policies apply per namespace.

- A name must be unique per kind within a namespace. Only namespaced kinds live in one.
- Built-in: `default`, `kube-system` (control plane, CoreDNS, CNI, kube-proxy), `kube-public` (the `cluster-info` ConfigMap, readable by anyone), `kube-node-lease` (node heartbeat Leases).
- It isn't a network border. Pods reach each other across namespaces unless a NetworkPolicy forbids it.
- ConfigMaps, Secrets and ServiceAccounts can be used only by pods in the same namespace.
- ⚠️ `k get all` lists the common workload kinds and Services only, not ConfigMaps, Secrets, PVCs, Roles or Ingresses.

| Scope | Kinds |
|---|---|
| namespaced | Pod, Deployment, Service, ConfigMap, Secret, ServiceAccount, PVC, Role, RoleBinding, Ingress, NetworkPolicy, ResourceQuota |
| cluster-scoped | Node, PersistentVolume, StorageClass, Namespace, ClusterRole, ClusterRoleBinding, IngressClass, CRD, PriorityClass |

### Create one and work in it

```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: app
```

**Result:** `k get ns app` shows `Active`. Every namespace also gets the label `kubernetes.io/metadata.name=<name>`, which network policies can select on.

**Fails when:** you forget `-n`. The object lands in the context's default namespace, without any error. To find a lost object, use `-A`: `k get deploy -A | grep web`. If the namespace doesn't exist, you get `namespaces "ap" not found`.

### Reach a Service in another namespace

Use the longer DNS name. The short name works only inside the Service's own namespace.

| From | Name that works |
|---|---|
| a pod in `app` | `web` |
| a pod in any namespace | `web.app` or `web.app.svc.cluster.local` |

```bash
k run tmp --rm -it --restart=Never --image=busybox:1.36 -n default -- wget -qO- web.app     # nginx page
```

**Fails when:** you use the short name from another namespace: `bad address 'web'`.

### Commands

```bash
k create ns app
k create ns app $do > ns.yaml
k get ns --show-labels
k get po -A                                           # all namespaces
k config set-context --current --namespace=app        # changes the default; tasks still need -n
k config view --minify -o jsonpath='{..namespace}'    # what the default is now
k get all -n app
kubectl api-resources --verbs=list --namespaced -o name | xargs -n1 kubectl get -n app --ignore-not-found --show-kind   # really everything
k delete ns app                                       # deletes everything inside it; Terminating until it's empty
```

## API discovery

You don't have to remember every kind, short name or field path. The cluster describes itself, and in the exam that's faster than searching the docs.

- `k api-resources` lists every kind with its short name, API group/version, and whether it's namespaced. Installed CRDs are included.
- `k explain` prints field docs from the apiserver, so it matches the cluster's version. Field paths don't Tab-complete; read the field list.
- Short names worth knowing: `deploy`, `rs`, `ds`, `sts`, `cm`, `sa`, `pv`, `pvc`, `sc`, `netpol`, `ing`, `ep`, `cj`, `hpa`, `pc`.

### Find a kind

Use it when you need the `apiVersion` for a manifest, the short name, or the scope.

```bash
k api-resources | grep -i deploy                      # NAME SHORTNAMES APIVERSION NAMESPACED KIND
k api-resources --namespaced=false                    # cluster-scoped kinds
k api-resources --api-group=apps                      # kinds in one group
```

**Result:** the first line prints `deployments   deploy   apps/v1   true   Deployment`. So the manifest needs `apiVersion: apps/v1`, and the object needs `-n`.

**Fails when:** the kind isn't installed, e.g. Gateway API on a fresh cluster. Then nothing is listed, and applying a manifest gives `no matches for kind "Gateway" in version …`.

### Find a field

Use it when you know roughly what you want but not where it goes.

```bash
k explain deploy.spec.strategy                        # type and description of one field
k explain pod.spec.containers --recursive | less      # the whole tree, names and types only
k explain pod --recursive | grep -n -i toleration     # does it exist, and how is it spelled?
```

**Result:** the first command prints `FIELD: strategy <DeploymentStrategy>`, a description, and its sub-fields `rollingUpdate` and `type`. `<[]Object>` means a list (start with `-`), `<map[string]string>` means plain key/values, and `-required-` marks what you can't leave out.

**Fails when:** the path is wrong: `error: field "strategi" does not exist`. Go up one level and read the list.

## Pod status and events

`k get po` tells you that something is wrong; events and logs tell you why. The status shows how far the pod got, so it also tells you which of the two to read.

- Pod **phase**: Pending, Running, Succeeded, Failed, Unknown. Container **state**: Waiting (with a reason), Running, Terminated (with a reason and exit code). `k get po` STATUS shows the most specific reason.
- Before the container starts, read the **events**. After it has started, read the **logs**. `--previous` shows the last crashed container's logs.
- `Running` doesn't mean working: check `READY` and `RESTARTS` too.
- Events disappear after about an hour. On an old problem, recreate the pod or delete it so its controller makes a new one.
- ⚠️ A `Pending` pod with **no events at all** usually means no scheduler is running.

| STATUS | Meaning | Look at |
|---|---|---|
| `Pending` | no node chosen yet | `describe` Events: insufficient CPU, taints, affinity, unbound PVC |
| `ContainerCreating` | node chosen, setup stuck | Events: volume mount, CNI, missing Secret or ConfigMap |
| `CreateContainerConfigError` | a referenced ConfigMap/Secret or key is missing | Events |
| `ImagePullBackOff` / `ErrImagePull` | wrong image or tag, or private registry without `imagePullSecrets` | Events |
| `RunContainerError` | the command isn't in the image | Events |
| `CrashLoopBackOff` | the app keeps exiting | `logs --previous`, then command and args |
| `Running`, `READY 0/1` | the readiness probe fails | Events, then the probe's port and path |
| `Completed` | the program ended with exit code 0 | expected for one-off pods; otherwise the command |
| `Terminating` for minutes | the node is down, or a finalizer is waiting | `k get no`, then `metadata.finalizers` |

### Read a crash

Use this order for any pod that restarts. It takes three commands:

```bash
k get po crash -n app                                 # CrashLoopBackOff, RESTARTS 4
k describe po crash -n app                            # Last State: reason and exit code; Events at the end
k logs crash -n app --previous                        # what it said before it died
```

| Exit code | Usually means |
|---|---|
| 0 | it finished; it needs a long-running command or another `restartPolicy` |
| 1, 2 | the app reported an error: read the logs |
| 126, 127 | a shell found the command not executable, or not at all |
| 137 | killed with SIGKILL: `OOMKilled`, or a failed liveness probe after the grace period |
| 143 | stopped with SIGTERM, e.g. by a liveness probe or a delete |

**Fails when:** `--previous` says `previous terminated container … not found`: there was no restart, so use plain `k logs`. Empty logs mean the program died before printing anything; check command and args.

### Commands

```bash
k get po -n app -o wide                               # STATUS, READY, RESTARTS, node
k describe po x -n app | sed -n '/Events/,$p'         # events only
k get events -n app --sort-by=.lastTimestamp
k events --for pod/x -n app
k events --types=Warning -A                           # everything that's failing, cluster-wide
k logs x -n app --previous                            # last crashed container
k get po x -n app -o jsonpath='{.status.containerStatuses[0].state}'
k get po x -n app -o jsonpath='{.status.containerStatuses[0].lastState.terminated.exitCode}'
```

## create, apply, replace

All three send a manifest to the apiserver. They differ in what happens when the object already exists, and that decides which one works in a given task.

- `create` errors if the object exists. `apply` creates or merges (three-way, tracked by the last-applied annotation or server-side apply).
- `replace` swaps in the full object and errors if it's missing. `replace --force` deletes and recreates it.
- ⚠️ Immutable fields (a Deployment's selector, most of a pod's spec) can only change with `replace --force` or delete + create. Pods restart and the UID changes.
- `apply` removes a field only if it was in the last applied file and isn't in the new one. Changes made with `k edit` or `k scale` stay, unless your file sets that field.

| Command | Object is missing | Object exists | Immutable field changed |
|---|---|---|---|
| `create -f` | creates it | `AlreadyExists` | — |
| `apply -f` | creates it | merges | rejected: `field is immutable` |
| `replace -f` | `NotFound` | overwrites it | rejected |
| `replace --force -f` | creates it | deletes, then creates | works |

### Apply: the default

Use it for anything you may run twice.

```bash
k apply -f web-deploy.yaml                            # deployment.apps/web created
k apply -f web-deploy.yaml                            # deployment.apps/web unchanged
k diff -f web-deploy.yaml                             # what apply would change; no output: nothing
```

**Fails when:** the change is on an immutable field (`spec.selector: Invalid value: … field is immutable`), or on a running pod (`pod updates may not change fields other than …`). Go to `replace --force`. A warning about a missing `last-applied-configuration` annotation is harmless: the object was made with `create`, and `apply` adds it.

### Export, edit, replace

Use it to change a pod you have no file for.

```bash
k get po x -n app -o yaml > x.yaml                    # status and uid in the file do no harm here
vim x.yaml
k replace --force -f x.yaml                           # delete + recreate
k get po x -n app                                     # new AGE, RESTARTS 0
```

**Result:** same name, new pod. ⚠️ If the apiserver rejects your edit, the old pod is already deleted and the new one isn't created. Fix the file and run it again; don't delete the file before the pod runs.

### Commands

```bash
k create -f web-deploy.yaml                           # fails if web exists
k apply -f web-deploy.yaml                            # create or merge
k apply --dry-run=server -f web-deploy.yaml           # full validation, nothing saved
k apply -f ./manifests/                               # every file in a directory
k replace -f web-deploy.yaml                          # the whole object, from the file
k replace --force -f x.yaml                           # delete + recreate
k delete -f web-deploy.yaml                           # delete what the file describes
```

## Lab: build (~45 min)

On the lab CP node:

1. **Explore the control plane.** Run the [Cluster components](#cluster-components) block. Write down which components are pods, which are DaemonSets and which are systemd services.
   **Verify:** `ls /etc/kubernetes/manifests/` → `etcd.yaml  kube-apiserver.yaml  kube-controller-manager.yaml  kube-scheduler.yaml`; `systemctl is-active kubelet` → `active`.
2. **Create your own static pod** from the [Static pods](#static-pods) block. Try `k delete po static-web-cp -n default` and watch it come back. Then remove the file.
   **Verify:** after the delete, `k get po static-web-cp -n default` shows `Running` with a new AGE; after `rm`, it returns `NotFound` within about 20s.
3. **Namespaces and objects.** Create ns `app`, deploy `web` (3 replicas), and expose it: `k expose deploy web --port=80 -n app`. Scale to 5, then back to 2, watching `k get rs,po -n app -w` in a second WezTerm pane.
   **Verify:** `k get deploy web -n app` → `READY 2/2`; `k get svc web -n app` shows a ClusterIP.
4. **RS adoption.** `k run orphan --image=nginx:1.27 -l app=orphan -n app`, then apply the [ReplicaSet](#replicaset) manifest (replicas 3). Count the pods. Remove the label from one pod and watch the RS replace it.
   **Verify:** `k get po -n app -l app=orphan` → 3 pods, and only 2 of them are new; after unlabelling, still 3 with the label, plus the orphan without it.
5. **API discovery.** List every cluster-scoped kind and every kind in the `apps` group.
   **Verify:** `k api-resources --api-group=apps -o name` → `controllerrevisions daemonsets deployments replicasets statefulsets` (with the `.apps` suffix).
6. **Follow a container to its process.** Run the block in [Follow one container down to its process](#follow-one-container-down-to-its-process), then delete the pod.
   **Verify:** `k get no -o wide` shows `containerd://` on all three nodes; on the pod's node, the parent of the nginx process is `containerd-shim-runc-v2`.

## Lab: break/fix (~45 min)

Ideally get someone (or Claude) to inject these without telling you which is which. Otherwise run them in a random order. Diagnose each with the [troubleshooting ladder](troubleshooting-method.md#the-ladder): symptom → evidence → one hypothesis → smallest fix → verify. Use only `get`, `describe`, `logs` and `events` before the fix, and note the rung where you found it.

| # | Inject | Symptom to recognise |
|---|---|---|
| B1 | `k set image deploy/web nginx=nginx:does-not-exist -n app` | `ImagePullBackOff`, old pods still running |
| B2 | `k run crash --image=busybox:1.36 -n app -- false` | `CrashLoopBackOff`, `--previous` logs empty, exit code 1 |
| B3 | `k run big --image=nginx -n app $do > big.yaml`, add `resources.requests.cpu: "64"`, apply | `Pending`, "Insufficient cpu" |
| B4 | a Deployment whose template labels don't match the selector | apply rejected: `selector does not match template labels` |
| B5 | `sudo mv /etc/kubernetes/manifests/kube-scheduler.yaml /tmp/`, then create a deploy | new pods stay `Pending` with no scheduler events |
| B6 | a pod with `envFrom: - configMapRef: name: missing` | `CreateContainerConfigError` |

<details><summary>B1 fix</summary>

Rung 2. The new ReplicaSet can't pull the image; the old ReplicaSet keeps serving. → `k rollout undo deploy/web -n app` → verify with `k rollout status deploy/web -n app`.
</details>

<details><summary>B2 fix</summary>

Rung 3. `false` exits 1 immediately, so the container restarts forever. → recreate it with a long-running command (`-- sleep 3600`) → verify `k get po crash -n app` is `Running`.
</details>

<details><summary>B3 fix</summary>

Rung 2. No node has 64 CPUs, so the scheduler can't place it. → lower `requests.cpu` (e.g. `100m`) and `k replace --force -f big.yaml` → verify the pod is `Running`.
</details>

<details><summary>B4 fix</summary>

Before rung 1: the error is in the apply output. `spec.selector.matchLabels` must match `spec.template.metadata.labels`. → make them equal and apply again → verify `k get deploy -n app` shows the expected READY count.
</details>

<details><summary>B5 fix</summary>

Rung 2 shows no events, rung 6 shows why. No scheduler, so no `FailedScheduling` events and nothing gets a node. → `sudo mv /tmp/kube-scheduler.yaml /etc/kubernetes/manifests/` → verify `k get po -n kube-system -l component=kube-scheduler` is `Running` and the pending pods get scheduled.
</details>

<details><summary>B6 fix</summary>

Rung 2. The referenced ConfigMap doesn't exist. → `k create cm missing -n app` (or fix the reference) → verify the pod reaches `Running`.
</details>

## Edge cases that cost points
- ⚠️ Creating the object in the **wrong namespace**. Always pass `-n` and check the task text twice.
- `k run` with `--` passes **args**, not command. Busybox needs a long-running command.
- ⚠️ The selector is immutable. To change it, delete and recreate the Deployment (or `replace --force`).
- `k get all` hides ConfigMaps, Secrets, PVCs and Ingresses, so they're easy to miss.
- Deleting a static mirror pod with kubectl doesn't remove it. Remove the manifest file.
- If the scheduler is down, nothing gets scheduled, but pods that are already running stay up.

## Quiz

Pass mark 80% (10/12). Items marked ⏱ are hands-on; target 4 min each. Run the items in order: item 1 creates ns `quiz1`, the node-changing items come last with their cleanup, and the final line removes everything. Open each answer only after you've tried.

**1.** ⏱ In a new ns `quiz1`, create deployment `api` with image `nginx:1.27`, 3 replicas, and pod labels `app=api,team=core`.

<details><summary>Answer</summary>

```bash
k create ns quiz1
k create deploy api --image=nginx:1.27 --replicas=3 -n quiz1 $do > api.yaml
vim api.yaml        # add team: core to both selector.matchLabels and template labels
k apply -f api.yaml
k get po -n quiz1 --show-labels      # 3 pods with app=api,team=core
```
→ [Deployment](#deployment), [Labels](#labels-selectors-and-annotations)
</details>

**2.** A teammate says "the scheduler writes pod placements straight to etcd". On the CP node, how do you show from the manifests which component actually talks to etcd?

<details><summary>Answer</summary>

`sudo grep -l etcd-servers /etc/kubernetes/manifests/*.yaml` → only `kube-apiserver.yaml`. The scheduler sets `spec.nodeName` through the apiserver. → [Mental model](#mental-model-a-requests-path)
</details>

**3.** A new pod in `quiz1` sits in `Pending` and `describe` shows **no events at all**. What's the most likely cause, and what do you check first?

<details><summary>Answer</summary>

Rung 6 of the [ladder](troubleshooting-method.md#the-ladder): no scheduler is running; with one present you'd at least see `FailedScheduling`. Check `k get po -n kube-system -l component=kube-scheduler` and `ls /etc/kubernetes/manifests/`. → [Pod status and events](#pod-status-and-events)
</details>

**4.** Without the docs, find whether `ingressclasses` and `persistentvolumeclaims` are namespaced, and their short names.

<details><summary>Answer</summary>

`k api-resources | grep -iE 'ingressclass|persistentvolumeclaim'` → IngressClass is cluster-scoped (no short name); PVC is namespaced (`pvc`). → [API discovery](#api-discovery)
</details>

**5.** ⏱ In `quiz1`, run `k run sleeper --image=busybox:1.36 -n quiz1 -- sleep 3600`. Did that set `command` or `args`? Prove it from the live object.

<details><summary>Answer</summary>

`args`. `k get po sleeper -n quiz1 -o jsonpath='{.spec.containers[0].args}'` → `["sleep","3600"]`, and `.command` is empty. `--command` would set `command`. → [Pod](#pod)
</details>

**6.** ⏱ Write the names of all `kube-system` pods running on node `cp` to `/tmp/cp-pods.txt`, one per line.

<details><summary>Answer</summary>

```bash
k get po -n kube-system --field-selector spec.nodeName=cp -o name | cut -d/ -f2 > /tmp/cp-pods.txt
```
→ [Pod](#pod)
</details>

**7.** ⏱ Apply this into `quiz1`, then make it run with 2 replicas.

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: broken
  namespace: quiz1
spec:
  replicas: 1
  selector:
    matchLabels:
      app: x
  template:
    metadata:
      labels:
        app: y
    spec:
      containers:
        - name: nginx
          image: nginx:1.27
```

<details><summary>Answer</summary>

The apply is rejected: `selector does not match template labels`. Make both `app: x`, set `replicas: 2`, apply again. `k get deploy broken -n quiz1` → `2/2`. → [Deployment](#deployment)
</details>

**8.** You must change the selector of `api` in `quiz1` to `app=api2`. `k apply` fails. Why, and what do you run instead?

<details><summary>Answer</summary>

`spec.selector` is immutable. Export, edit selector and template labels, then `k replace --force -f api.yaml` (delete + recreate; pods restart and the UID changes). → [create, apply, replace](#create-apply-replace)
</details>

**9.** ⏱ In `quiz1`, create a bare pod `lone` labelled `app=orphan`, then a ReplicaSet `adopt-rs` with selector `app=orphan` and 3 replicas. How many pods does the RS create, and why?

<details><summary>Answer</summary>

2. It adopts `lone`, which matches its selector and has no controller owner. `k get po -n quiz1 -l app=orphan` → 3 pods. → [ReplicaSet](#replicaset)
</details>

**10.** What `ownerReferences` kind does `kube-apiserver-cp` have, and what does that tell you about deleting it?

<details><summary>Answer</summary>

`k get po kube-apiserver-cp -n kube-system -o jsonpath='{.metadata.ownerReferences[0].kind}'` → `Node`. It's a static mirror pod: a kubectl delete doesn't stop it; only removing the manifest does. → [Static pods](#static-pods)
</details>

**11.** ⏱ (Changes a node.) Label node `w2` with `zone=b`, then list the nodes with `zone` as a column.

<details><summary>Answer</summary>

```bash
k label no w2 zone=b
k get no -L zone
```
Cleanup: `k label no w2 zone-` → [Labels](#labels-selectors-and-annotations)
</details>

**12.** ⏱ (Changes the CP node.) Create a static pod `audit` (image `busybox:1.36`, command `sleep 1d`) on the control-plane node, and confirm kubectl shows it.

<details><summary>Answer</summary>

```bash
k run audit --image=busybox:1.36 -n default $do --command -- sleep 1d | sudo tee /etc/kubernetes/manifests/audit.yaml
k get po audit-cp -n default
```
Cleanup: `sudo rm /etc/kubernetes/manifests/audit.yaml` → [Static pods](#static-pods)
</details>

**Final cleanup:** `k delete ns quiz1`

### Score → action

> ⚠️ **The gate's scripts haven't run on the lab yet** (tested offline against stubbed commands only, 2026-12-22). If setup fails, or a verify command can't pass, don't count that item: run the reset script and tell a writing session.

| Score | Do this |
|---|---|
| 10–12 | Log it in [progress.md](progress.md), then sit the challenge gate (`cka/challenge/01-challenge.md`) before the next topic |
| 8–9 | Reread the section linked in each missed answer, then redo the missed items cold and timed. Take the gate once all of them pass |
| below 8 | Redo both labs, then the whole quiz |

## Done criteria
- [ ] Quiz ≥ 10/12, each hands-on item in under 4 min
- [ ] Can list the components and their locations without notes
- [ ] Every lab step verified
- [ ] All six break/fix cases diagnosed from `describe` and `logs` alone
- [ ] Challenge gate passed (`cka/challenge/01-challenge.md`, ≥ 90%; sealed: open it only when you sit it)
- [ ] Score logged in [progress.md](progress.md)
