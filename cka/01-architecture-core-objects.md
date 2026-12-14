# 01 · Architecture & Core Objects

Back to: [Progress](progress.md) · [Flashcards](FLASHCARDS.md#01-architecture-and-core-objects) · [00 Terminal speed](00-terminal-speed.md)

**Domain:** Cluster Architecture (25%), and the base for every other topic · **Est.:** 4h (1h sections + cards, 2h lab, 1h quiz + review) · **Prereqs:** [00](00-terminal-speed.md) (`k` alias, `$do` = `--dry-run=client -o yaml`, `$now` = `--force --grace-period 0`)

**Docs to know:** Concepts → Overview → Components · Workloads → Pods / ReplicaSet / Deployments · Overview → Namespaces, Labels and Selectors · [kubectl Quick Reference](https://kubernetes.io/docs/reference/kubectl/quick-reference/)

**Lab-verified:** not yet (offline checks: yq parse, `bash -n`, 2026-12-14). Run every block on the lab and note anything that differs.

**Setup:** the examples use namespace `app`: run `k create ns app` once per lab.

## Objectives
- Name every control-plane and node component, what it does, and where it runs on a kubeadm cluster.
- Trace a `kubectl apply` from the API server to a running container.
- Create, label, select and scale Pods, ReplicaSets, Deployments and Namespaces imperatively in seconds.
- Tell namespaced resources from cluster-scoped ones, and find any resource's short name or API group.
- Read pod status and events, and map them to a cause.

## Flashcards

In [FLASHCARDS.md → 01 Architecture and Core Objects](FLASHCARDS.md#01-architecture-and-core-objects) (11 cards): the request path, then one per section below, in this order. Skim them daily while you're on 01 and 02.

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

- **Control plane:** kube-apiserver (REST API, authn/authz/admission, the only etcd client), etcd (all cluster state), kube-scheduler (picks a node), kube-controller-manager (the reconcile loops: Deployment, ReplicaSet, Node, EndpointSlice, ServiceAccount, Job, …).
- **Every node:** kubelet (systemd service, not a pod), the container runtime (containerd via CRI), kube-proxy (DaemonSet that programs iptables/IPVS for Services), the CNI agent (DaemonSet, e.g. `calico-node`).
- cloud-controller-manager talks to a cloud for load balancers, routes and node lifecycle. The kubeadm lab doesn't run one.
- If the scheduler is down, nothing new is scheduled, but running pods keep running.

| Component | Runs as (kubeadm) | Where |
|---|---|---|
| kube-apiserver, etcd, kube-scheduler, kube-controller-manager | static pods | control-plane node, `/etc/kubernetes/manifests/` |
| kubelet, containerd | systemd services | every node |
| kube-proxy, CNI agent | DaemonSets in `kube-system` | every node |
| CoreDNS | Deployment in `kube-system` | any node |

```bash
k get po -n kube-system -o wide              # control-plane pods are suffixed with the node name
k get ds,deploy -n kube-system               # kube-proxy, calico-node, coredns
ls /etc/kubernetes/manifests/                # on cp: the static pod manifests
systemctl status kubelet --no-pager          # on any node
sudo crictl ps --name kube-apiserver         # the container behind the pod, seen by the runtime
```

## Static pods

- The kubelet runs them straight from files in `staticPodPath` (`/etc/kubernetes/manifests/` on kubeadm). No scheduler or controller is involved.
- The kubeadm control plane runs this way: edit a manifest and the kubelet recreates that pod.
- The apiserver shows a read-only **mirror pod** named `<pod>-<node>` whose `ownerReferences` kind is `Node`.
- ⚠️ `k delete` on a mirror pod does nothing lasting; the kubelet recreates it. Remove the file to stop it.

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

```bash
sudo grep staticPodPath /var/lib/kubelet/config.yaml                     # find the directory
systemctl cat kubelet                                                    # or: ps aux | grep kubelet, look for --config
k run static-web --image=nginx:1.27 -n default $do | sudo tee /etc/kubernetes/manifests/static-web.yaml
k get po static-web-cp -n default                                        # the mirror pod
k get po static-web-cp -n default -o jsonpath='{.metadata.ownerReferences[0].kind}'   # Node
sudo rm /etc/kubernetes/manifests/static-web.yaml                        # the only real delete
```

## Pod

- One or more containers that share a network namespace (one IP, `localhost` between them), IPC and volumes. Kubernetes manages pods, not containers.
- `restartPolicy`: `Always` (default; the only value Deployments, ReplicaSets and DaemonSets accept), `OnFailure` or `Never` (Jobs need one of these two).
- `command` overrides the image ENTRYPOINT, `args` overrides CMD. With `k run`, everything after `--` becomes **args**; add `--command` to make it the command.
- ⚠️ busybox exits at once without a long-running command, so the pod ends `Completed` or `CrashLoopBackOff`.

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

```bash
k run web --image=nginx:1.27 -l app=web,tier=fe --port=80 -n app           # imperative
k run web --image=nginx:1.27 -l app=web,tier=fe --port=80 -n app $do > web.yaml
k apply -f web.yaml
k run sleeper --image=busybox:1.36 -n app -- sleep 3600                     # sets args
k run sleeper-cmd --image=busybox:1.36 -n app --command -- sleep 3600       # sets command
k get po -n app -o wide                                                     # node and pod IP
k get po -A --field-selector spec.nodeName=w1                               # everything on one node
k exec -it web -n app -- sh
k delete po web -n app $now                                                 # skip the grace period
```

## Labels, selectors and annotations

- Labels are short identifying key/values. Selectors match on labels only: Services, ReplicaSets, Deployments and `-l` all use them.
- Equality (`app=web`, `tier!=db`) and set-based (`env in (prod,stg)`, `!canary`) selectors; several terms are ANDed.
- Annotations hold non-identifying metadata (`kubernetes.io/change-cause`, tool config). Nothing selects on them.

```yaml
metadata:
  labels:
    app: web
    env: prod
  annotations:
    kubernetes.io/change-cause: "bump to 1.28"
```

```bash
k label po web env=prod -n app
k label po web env=stg --overwrite -n app            # change a value
k label po web env- -n app                           # remove the key
k label no w1 disk=ssd                               # nodes are cluster-scoped: no -n
k get po -n app -L app,tier                          # labels as columns
k get po -n app --show-labels
k get po -n app -l 'app=web,tier!=db'
k get po -n app -l 'env in (prod,stg)'
k get po -n app -l '!canary'                         # key absent
k annotate deploy web kubernetes.io/change-cause="bump to 1.28" -n app
```

## ReplicaSet

- Keeps N pods matching its selector running. You almost never create one directly: a Deployment manages them.
- It **adopts** any existing pod that matches its selector and has no controller owner, so it may create fewer new pods than `replicas`.
- Removing the label from one of its pods orphans that pod, and the ReplicaSet creates a replacement.
- There is no `k create rs` generator: generate a Deployment, change `kind`, and delete `strategy` and `status`.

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

```bash
k create deploy orphan-rs --image=nginx:1.27 --replicas=3 -n app $do > rs.yaml
vim rs.yaml                                          # kind: ReplicaSet; remove strategy and status
k apply -f rs.yaml
k get rs,po -n app -w                                # watch it in a second pane
k scale rs orphan-rs --replicas=5 -n app
k label po "$POD" app- -n app                        # POD = one of its pods: orphaned, the RS replaces it
k delete rs orphan-rs -n app                         # also deletes its pods
```

## Deployment

- Manages ReplicaSets, which manage Pods. A template change creates a new ReplicaSet and rolls pods over (default `RollingUpdate`).
- ⚠️ `spec.selector` is immutable and must match `spec.template.metadata.labels`, or the apiserver rejects the object.
- Scale with `k scale`; autoscaling (`k autoscale`) needs metrics-server and comes in topic 03.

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
  template:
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

```bash
k create deploy web --image=nginx:1.27 --replicas=3 -n app                  # imperative
k create deploy web --image=nginx:1.27 --replicas=3 -n app $do > web-deploy.yaml
vim web-deploy.yaml                                                         # add what flags can't set
k apply -f web-deploy.yaml
k get deploy,rs,po -n app -l app=web
k scale deploy web --replicas=5 -n app
# k autoscale deploy web --min=2 --max=5 --cpu-percent=70 -n app            # topic 03: needs metrics-server
k set image deploy/web nginx=nginx:1.28 -n app                              # new ReplicaSet
k rollout undo deploy/web -n app                                            # back to the previous one
k delete deploy web -n app                                                  # also deletes its ReplicaSets and pods
```

## Namespace

- Scopes names: a name must be unique per kind within a namespace. Only namespaced kinds live in one.
- Cluster-scoped kinds include Node, PersistentVolume, StorageClass, Namespace, ClusterRole, ClusterRoleBinding, IngressClass, CRD and PriorityClass. PVC and Role are namespaced.
- Built-in: `default`, `kube-system` (control plane, CoreDNS, CNI, kube-proxy), `kube-public` (the `cluster-info` ConfigMap, readable by anyone), `kube-node-lease` (node heartbeat Leases).
- ⚠️ `k get all` lists the common workload kinds and Services only, not ConfigMaps, Secrets, PVCs, Roles or Ingresses.

```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: app
```

```bash
k create ns app
k create ns app $do > ns.yaml
k get ns --show-labels                                # kubernetes.io/metadata.name is set on every ns
k get po -A                                           # all namespaces
k config set-context --current --namespace=app        # changes the default; tasks still need -n
k get all -n app
kubectl api-resources --verbs=list --namespaced -o name | xargs -n1 kubectl get -n app --ignore-not-found --show-kind   # really everything
k delete ns app                                       # deletes everything inside it
```

## API discovery

- `k api-resources` lists every kind with its short name, API group/version, and whether it's namespaced.
- `k explain` prints field docs from the apiserver, so it matches the cluster's version. Field paths don't Tab-complete; read the field list.
- Short names worth knowing: `deploy`, `rs`, `ds`, `sts`, `cm`, `sa`, `pv`, `pvc`, `sc`, `netpol`, `ing`, `ep`, `cj`, `hpa`, `pc`.

```bash
k api-resources | grep -i deploy                      # NAME SHORTNAMES APIVERSION NAMESPACED KIND
k api-resources --namespaced=false                    # cluster-scoped kinds
k api-resources --api-group=apps                      # kinds in one group
k explain deploy.spec.strategy
k explain pod.spec.containers --recursive | less
```

## Pod status and events

- Pod **phase**: Pending, Running, Succeeded, Failed, Unknown. Container **state**: Waiting (with a reason), Running, Terminated (with a reason and exit code). `k get po` STATUS shows the most specific reason.
- Read events first, then logs. `--previous` shows the last crashed container's logs.
- A `Pending` pod with **no events at all** usually means no scheduler is running.

| STATUS | Meaning | Look at |
|---|---|---|
| `Pending` | no node chosen yet | `describe` Events: insufficient CPU, taints, affinity, unbound PVC |
| `ContainerCreating` | node chosen, setup stuck | Events: volume mount, CNI, missing Secret or ConfigMap |
| `CreateContainerConfigError` | a referenced ConfigMap/Secret or key is missing | Events |
| `ImagePullBackOff` / `ErrImagePull` | wrong image or tag, or private registry without `imagePullSecrets` | Events |
| `CrashLoopBackOff` | the app keeps exiting | `logs --previous`, then command and args |

```bash
k describe po x -n app | sed -n '/Events/,$p'         # events only
k get events -n app --sort-by=.lastTimestamp
k events --for pod/x -n app
k logs x -n app --previous                            # last crashed container
k get po x -n app -o jsonpath='{.status.containerStatuses[0].state}'
```

## create, apply, replace

- `create` errors if the object exists. `apply` creates or merges (three-way, tracked by the last-applied annotation or server-side apply).
- `replace` swaps in the full object and errors if it's missing. `replace --force` deletes and recreates it.
- ⚠️ Immutable fields (a Deployment's selector, most of a pod's spec) can only change with `replace --force` or delete + create. Pods restart and the UID changes.

```bash
k create -f web-deploy.yaml                           # fails if web exists
k apply -f web-deploy.yaml                            # create or merge
k get po x -n app -o yaml > x.yaml                    # export → edit → replace --force
vim x.yaml
k replace --force -f x.yaml                           # delete + recreate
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

## Lab: break/fix (~45 min)

Ideally get someone (or Claude) to inject these without telling you which is which. Otherwise run them in a random order. Diagnose each using only `get`, `describe`, `logs` and `events`.

| # | Inject | Symptom to recognise |
|---|---|---|
| B1 | `k set image deploy/web nginx=nginx:does-not-exist -n app` | `ImagePullBackOff`, old pods still running |
| B2 | `k run crash --image=busybox:1.36 -n app -- false` | `CrashLoopBackOff`, `--previous` logs empty, exit code 1 |
| B3 | `k run big --image=nginx -n app $do > big.yaml`, add `resources.requests.cpu: "64"`, apply | `Pending`, "Insufficient cpu" |
| B4 | a Deployment whose template labels don't match the selector | apply rejected: `selector does not match template labels` |
| B5 | `sudo mv /etc/kubernetes/manifests/kube-scheduler.yaml /tmp/`, then create a deploy | new pods stay `Pending` with no scheduler events |
| B6 | a pod with `envFrom: - configMapRef: name: missing` | `CreateContainerConfigError` |

<details><summary>B1 fix</summary>

The new ReplicaSet can't pull the image; the old ReplicaSet keeps serving. → `k rollout undo deploy/web -n app` → verify with `k rollout status deploy/web -n app`.
</details>

<details><summary>B2 fix</summary>

`false` exits 1 immediately, so the container restarts forever. → recreate it with a long-running command (`-- sleep 3600`) → verify `k get po crash -n app` is `Running`.
</details>

<details><summary>B3 fix</summary>

No node has 64 CPUs, so the scheduler can't place it. → lower `requests.cpu` (e.g. `100m`) and `k replace --force -f big.yaml` → verify the pod is `Running`.
</details>

<details><summary>B4 fix</summary>

`spec.selector.matchLabels` must match `spec.template.metadata.labels`. → make them equal and apply again → verify `k get deploy -n app` shows the expected READY count.
</details>

<details><summary>B5 fix</summary>

No scheduler, so no `FailedScheduling` events and nothing gets a node. → `sudo mv /tmp/kube-scheduler.yaml /etc/kubernetes/manifests/` → verify `k get po -n kube-system -l component=kube-scheduler` is `Running` and the pending pods get scheduled.
</details>

<details><summary>B6 fix</summary>

The referenced ConfigMap doesn't exist. → `k create cm missing -n app` (or fix the reference) → verify the pod reaches `Running`.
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

No scheduler is running; with one present you'd at least see `FailedScheduling`. Check `k get po -n kube-system -l component=kube-scheduler` and `ls /etc/kubernetes/manifests/`. → [Pod status and events](#pod-status-and-events)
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

## Done criteria
- [ ] Quiz ≥ 10/12, each hands-on item in under 4 min
- [ ] Can list the components and their locations without notes
- [ ] Every lab step verified
- [ ] All six break/fix cases diagnosed from `describe` and `logs` alone
- [ ] Challenge gate passed (`cka/challenge/01-challenge.md`, ≥ 90%; written before you start it)
- [ ] Score logged in [progress.md](progress.md)
