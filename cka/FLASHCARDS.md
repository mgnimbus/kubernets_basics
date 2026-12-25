# CKA Flashcards

All flashcards in one place, grouped by topic. Each topic's cards recap its lesson section by section, in lesson order: open them to recall what a topic covered. **Skim the current and previous topic every day, and all topics once a week.** Testing happens in each topic's quiz and its sealed challenge gate, not here. Each topic has one card per lesson section: what it is, the minimal YAML or commands, and the ⚠️ gotcha.

| Topic | Cards |
|---|---|
| [00 Terminal Speed](#00-terminal-speed) | 15 |
| [01 Architecture and Core Objects](#01-architecture-and-core-objects) | 13 |
| [02 App Config](#02-app-config) | 11 |

## 00 Terminal Speed

Topic file: [00-terminal-speed.md](00-terminal-speed.md)

<details><summary><b>1. 00 at a glance: one task</b></summary>

- 15–20 tasks in 120 min, each on its own host: `ssh <host>`, do the task, `exit` back to `base`.
- Per task: context → per-host routine → generate YAML (`$do`), edit, apply → verify → exit.
- Exports and vimrc don't follow you to the next host.
- ⚠️ Working in the wrong context or namespace silently costs the whole task.

→ [Mental model: one task](00-terminal-speed.md#mental-model-one-task)
</details>

<details><summary><b>2. ⚠️ Per-host routine: verify → fix → export → (vimrc) → verify → exit</b></summary>

- `k` and completion are preloaded on exam hosts and lab nodes; fix only what's missing.
- Workers have no kubeconfig, so `k get no` failing there is normal.

```bash
hostname; type k; complete -p k; k get no                    # 1 verify (10s)
alias k=kubectl                                              # 2 fix, only if missing
source <(kubectl completion bash); complete -o default -F __start_kubectl k
export do="--dry-run=client -o yaml" now="--force --grace-period 0"   # 3 every host
echo 'set et ts=2 sw=2 ai nu' > ~/.vimrc                     # 4 only if editing YAML
```
⚠️ Exports and vimrc are **lost on the next host**.

→ [Every shell: the per-host routine](00-terminal-speed.md#every-shell-the-per-host-routine)
</details>

<details><summary><b>3. kubectl completion: how it works, what it can't do</b></summary>

- `kubectl completion bash` **prints a script**; `source <(…)` loads it, defining `__start_kubectl`. The alias needs its own `complete` line.
- Each Tab calls `kubectl __complete …`, which asks the **API server**: names only complete with a kubeconfig.
- Tab once completes; Tab Tab lists. No field paths, no container names.

```bash
complete -o default -F __start_kubectl k   # -o default: filenames for -f <Tab>
kubectl __complete get no ""               # cp w1 w2
k explain pod.spec                         # instead of completing field paths
```
⚠️ Tab Tab on `k create ` / `k set ` when you forget a command.

→ [kubectl completion: how it works](00-terminal-speed.md#kubectl-completion-how-it-works)
</details>

<details><summary><b>4. Generate YAML with <code>$do</code> instead of typing it</b></summary>

- `$do` prints the object instead of creating it: redirect, edit, apply.
- `k expose` reads the live object, so apply the deployment before exposing it.
- `k run` = Pod, `k create <kind>` = the rest, `k expose` = a Service from labels.

```bash
k run web --image=nginx --port=80 -n app $do > pod.yaml
k create deploy web --image=nginx --replicas=3 -n app $do > deploy.yaml
k create job j1 --image=busybox -n app $do -- sh -c 'echo hi' > job.yaml
k create cronjob c1 --image=busybox --schedule='*/5 * * * *' -n app $do -- date > cj.yaml
```
⚠️ With `k run … -- cmd`, everything after `--` is **args**; add `--command` for the command.

→ [Generators](00-terminal-speed.md#generators-do-instead-of-typing-yaml)
</details>

<details><summary><b>5. Apply YAML without a file (heredoc)</b></summary>

- `k apply -f -` reads stdin; separate several objects with `---`.

```bash
k apply -n app -f - <<EOF
apiVersion: v1
kind: Pod
metadata:
  name: x
spec:
  containers:
    - name: x
      image: nginx
EOF
```
It works, but a saved file is easier to fix and re-apply in the exam.

→ [Apply from stdin](00-terminal-speed.md#apply-from-stdin-heredoc)
</details>

<details><summary><b>6. ⚠️ Context and namespace safety</b></summary>

- Switch context at the start of every task; pass `-n` on every command.

```bash
k config use-context "$CTX"                      # from the task header, every task
k config current-context
k config set-context --current --namespace="$NS" # or -n on every command (preferred)
```
⚠️ Tab-complete `-n` values to catch typos.

→ [Contexts and namespaces](00-terminal-speed.md#contexts-and-namespaces)
</details>

<details><summary><b>7. jsonpath and custom-columns</b></summary>

- jsonpath: one value, a `range` loop, a `?()` filter; escape dots in key names.
- custom-columns: a table of chosen fields; `[*]` joins lists.

```bash
k get no -o jsonpath='{range .items[*]}{.metadata.name}{"\n"}{end}'
k get no -o jsonpath='{.items[*].status.addresses[?(@.type=="InternalIP")].address}'
k get cm myconfig -n app -o jsonpath='{.data.ca\.crt}'
k get secret s -n app -o jsonpath='{.data.PASS}' | base64 -d
k get po -A -o custom-columns='NS:.metadata.namespace,NAME:.metadata.name,IMAGE:.spec.containers[*].image'
```
⚠️ Find field paths with `k explain pod.spec.tolerations`, not by guessing. Copy the taints view from the Quick Reference.

→ [Reading output](00-terminal-speed.md#reading-output-jsonpath-and-custom-columns)
</details>

<details><summary><b>8. Sort and filter output</b></summary>

- `--sort-by` takes a jsonpath; `--field-selector` filters a few fields server-side; `-l` filters labels.

```bash
k get po -A --sort-by='.status.containerStatuses[0].restartCount'
k get events -A --sort-by=.metadata.creationTimestamp
k get po -n app --field-selector=status.phase=Running
k get no --selector='!node-role.kubernetes.io/control-plane'     # workers only
```

→ [Sort and filter](00-terminal-speed.md#sort-and-filter)
</details>

<details><summary><b>9. Changing live objects: set, edit, patch, scale, replace, delete</b></summary>

- Most pod fields are immutable: a failed `k edit` leaves `/tmp/kubectl-edit-*.yaml` for `replace --force`.
- Patch: strategic merge (default), `--type=merge`, `--type=json`.

```bash
k replace -f /tmp/kubectl-edit-xxx.yaml --force            # delete + recreate
k patch deploy web -n app --subresource=scale --type=merge -p '{"spec":{"replicas":2}}'
k scale --current-replicas=2 --replicas=3 deploy/web -n app
k delete po x -n app --now                                 # 1s grace
```
⚠️ Strategic-merge patches of a container list need `name` (the merge key). `$now` skips the kubelet: stuck pods or no time only.

→ [Changing live objects](00-terminal-speed.md#changing-live-objects-set-edit-patch-scale-replace)
</details>

<details><summary><b>10. Running pods: throwaway, logs, debug, copy</b></summary>

- A throwaway pod tests Services and DNS from inside; `k debug` adds an ephemeral container or a node pod.

```bash
k run tmp --rm -it --restart=Never --image=busybox:1.36 -n app -- sh   # wget -qO- svc:port
k logs x -n app --previous ; k logs -l app=web --all-containers -n app
k debug node/w1 -it --image=busybox:1.36                               # host fs at /host
k cp ns/pod:/tmp/f /tmp/f || k exec -n ns pod -- cat /tmp/f > /tmp/f
```
⚠️ `kubectl cp` needs `tar` in the image. curl: `curlimages/curl`; full tools: `nicolaka/netshoot`.

→ [Working in running pods](00-terminal-speed.md#working-in-running-pods-run-logs-exec-debug-cp)
</details>

<details><summary><b>11. Verbosity</b></summary>

- `--v=6` shows each API URL and status code; `--v=8` adds the bodies. Use it when a command fails oddly.

```bash
k get po -n app --v=6
```

→ [Verbosity](00-terminal-speed.md#verbosity)
</details>

<details><summary><b>12. Quick Reference: where things live</b></summary>

- Allowed in the exam: Ctrl+F the section name or append its `#anchor`.
- `#bash` · `#kubectl-context-and-configuration` · `#creating-objects` · `#viewing-and-finding-resources`
- `#updating-resources` · `#patching-resources` · `#editing-resources` · `#scaling-resources` · `#deleting-resources`
- `#interacting-with-running-pods` · `#interacting-with-nodes-and-cluster` (taints view) · `#formatting-output` · verbosity

→ [Quick Reference: section map](00-terminal-speed.md#quick-reference-section-map)
</details>

<details><summary><b>13. Docs pages to know cold</b></summary>

- Allowed: kubernetes.io/docs, kubernetes.io/blog, helm.sh/docs, gateway-api.sigs.k8s.io. Search within them; no external results.
- Search: "operating etcd", "upgrading kubeadm clusters", "using rbac authorization", "network policies", "persistent volumes", "jsonpath support", "taint and toleration".
- Every flag: `/docs/reference/kubectl/generated/` → the command.

→ [Docs navigation](00-terminal-speed.md#docs-navigation-pages-to-know-cold)
</details>

<details><summary><b>14. ⚠️ Exam keyboard and editors</b></summary>

- Copy/paste: **Ctrl+Shift+C / Ctrl+Shift+V**. ⚠️ **Ctrl+W closes the browser tab**: use Ctrl+Alt+W.
- Insert key disabled: use `i` in vim. Ctrl+F finds text in the docs.

```bash
which nano && export KUBE_EDITOR=nano     # only if it's there
sudo -i                                   # root on any host
```

→ [Exam keyboard and editors](00-terminal-speed.md#exam-keyboard-and-editors)
</details>

<details><summary><b>15. Vim: survive, then the 10 moves</b></summary>

- `vi x.yaml` → `i` → type → `Esc` → `:wq`. Quit without saving: `Esc` `:q!`. Lost? `Esc` `Esc`.
- Moves: `/text` `n` · `:42` · `gg`/`G` · `dd`/`5dd` · `yy`/`p` · `u`/`Ctrl+r` · `o` · `x` · `V`+`j`/`k` then `>`/`<`.
- `:set paste` before pasting from the docs (`:set nopaste` after).

```vim
set expandtab tabstop=2 shiftwidth=2 autoindent number
```

→ [Vim survival](00-terminal-speed.md#vim-survival) · [vim-basics.md](vim-basics.md)
</details>

## 01 Architecture and Core Objects

Topic file: [01-architecture-core-objects.md](01-architecture-core-objects.md)

<details><summary><b>1. 01 at a glance: a request's path</b></summary>

- kubectl → apiserver (authn → RBAC → mutating admission → validation → validating admission) → etcd.
- Deployment controller → ReplicaSet → ReplicaSet controller → Pods → scheduler sets `spec.nodeName` → kubelet → CRI starts containers → status back to the apiserver.
- Only the apiserver talks to etcd; each controller fixes one gap, so a missing step points at one component.

→ [Mental model](01-architecture-core-objects.md#mental-model-a-requests-path)
</details>

<details><summary><b>2. Cluster components: what runs where</b></summary>

- Control plane (static pods on cp): apiserver, etcd, scheduler, controller-manager.
- Every node, cp included: kubelet + containerd (systemd), kube-proxy + CNI agent (DaemonSets). CoreDNS: a Deployment.
- No cloud-controller-manager on the kubeadm lab.

```bash
k get po -n kube-system -o wide
ls /etc/kubernetes/manifests/
systemctl status kubelet --no-pager
sudo crictl ps --name kube-apiserver
```
⚠️ Scheduler down: nothing new gets scheduled, running pods stay up.

→ [Cluster components](01-architecture-core-objects.md#cluster-components)
</details>

<details><summary><b>3. The same cluster on EKS (managed node group)</b></summary>

- AWS runs the control plane in its own account: 2+ apiservers, 3 etcd members, no access to either. You run the nodes: an Auto Scaling group with a launch template.
- The node side matches the lab: kubelet + containerd (systemd), kube-proxy (DaemonSet). The CNI is `aws-node`, and pod IPs come from your subnets.
- Upgrades: control plane first, then nodes. kubeadm upgrades a node in place; a node group replaces it.

```bash
kubectl --context "$CTX" get no -o wide -L eks.amazonaws.com/nodegroup
kubectl --context "$CTX" get ds,deploy -n kube-system                     # aws-node, kube-proxy, coredns
aws eks describe-nodegroup --profile "$P" --region "$R" --cluster-name "$C" --nodegroup-name "$NG"
```
⚠️ AWS builds patched AMIs, but you roll them out. The exam tests what EKS hides: manifests, etcd backup, `kubeadm`, certificates.

→ [The same cluster on EKS](01-architecture-core-objects.md#the-same-cluster-on-eks)
</details>

<details><summary><b>4. Container runtime, CRI and OCI</b></summary>

- kubelet → **CRI** → containerd → shim → runc → your process.
- CRI: how the kubelet talks to any runtime. OCI: the shared format for images, registries and low-level runtimes, so Docker-built images run on containerd.

```bash
k get no -o wide                                   # CONTAINER-RUNTIME: containerd://…
sudo crictl version                                # on the node
sudo crictl info | grep -i defaultRuntimeName      # runc
sudo crictl ps -a                                   # works without the apiserver
grep SystemdCgroup /etc/containerd/config.toml     # true
```
⚠️ containerd down: the node goes `NotReady`, but running containers stay up.

→ [Container runtime, CRI and OCI](01-architecture-core-objects.md#container-runtime-cri-and-oci)
</details>

<details><summary><b>5. ⚠️ Static pods</b></summary>

- The kubelet runs files in `staticPodPath` (`/etc/kubernetes/manifests/`); no scheduler.
- Mirror pod `<pod>-<node>`, `ownerReferences` kind `Node`.

```bash
sudo grep staticPodPath /var/lib/kubelet/config.yaml
k run static-web --image=nginx:1.27 -n default $do | sudo tee /etc/kubernetes/manifests/static-web.yaml
sudo rm /etc/kubernetes/manifests/static-web.yaml        # the only real delete
```
⚠️ `k delete` on a mirror pod does nothing lasting.

→ [Static pods](01-architecture-core-objects.md#static-pods)
</details>

<details><summary><b>6. Pod</b></summary>

- Containers sharing one IP, IPC and volumes. `restartPolicy`: `Always` (controllers' only value), `OnFailure`/`Never` (Jobs).
- `command` = ENTRYPOINT, `args` = CMD.

```bash
k run web --image=nginx:1.27 -l app=web,tier=fe --port=80 -n app $do > web.yaml
k run sleeper --image=busybox:1.36 -n app -- sleep 3600                 # args
k run sleeper-cmd --image=busybox:1.36 -n app --command -- sleep 3600   # command
k get po -A --field-selector spec.nodeName=w1
```
⚠️ busybox without a long-running command exits: `Completed` or `CrashLoopBackOff`.

→ [Pod](01-architecture-core-objects.md#pod)
</details>

<details><summary><b>7. Labels, selectors, annotations</b></summary>

- Selectors match labels only; terms are ANDed. Annotations are never selected on.

```bash
k label po web env=prod -n app ; k label po web env- -n app
k get po -n app -L app,tier
k get po -n app -l 'env in (prod,stg)'
k get po -n app -l '!canary'
```
⚠️ Changing an existing value needs `--overwrite`.

→ [Labels, selectors and annotations](01-architecture-core-objects.md#labels-selectors-and-annotations)
</details>

<details><summary><b>8. ReplicaSet</b></summary>

- Keeps N pods matching its selector; a Deployment normally manages it.
- **Adopts** matching pods with no controller owner; unlabelling a pod orphans it and gets it replaced.

```yaml
spec:
  replicas: 3
  selector:
    matchLabels:
      app: orphan
  template:
    metadata:
      labels:
        app: orphan
```
No `k create rs`: generate a Deployment, change `kind`, drop `strategy` and `status`.

→ [ReplicaSet](01-architecture-core-objects.md#replicaset)
</details>

<details><summary><b>9. ⚠️ Deployment</b></summary>

- Manages ReplicaSets; a template change = a new ReplicaSet + rolling update.

```bash
k create deploy web --image=nginx:1.27 --replicas=3 -n app $do > web-deploy.yaml
k scale deploy web --replicas=5 -n app
k set image deploy/web nginx=nginx:1.28 -n app
k rollout undo deploy/web -n app
```
⚠️ `spec.selector` is immutable and must match the template labels.

→ [Deployment](01-architecture-core-objects.md#deployment)
</details>

<details><summary><b>10. Namespace and cluster scope</b></summary>

- Cluster-scoped: Node, PV, StorageClass, Namespace, ClusterRole(Binding), IngressClass, CRD, PriorityClass. PVC and Role are namespaced.
- Built-in: `default`, `kube-system`, `kube-public` (`cluster-info`), `kube-node-lease` (heartbeats).

```bash
k create ns app
k config set-context --current --namespace=app
kubectl api-resources --verbs=list --namespaced -o name | xargs -n1 kubectl get -n app --ignore-not-found --show-kind
```
⚠️ `k get all` skips ConfigMaps, Secrets, PVCs, Roles and Ingresses.

→ [Namespace](01-architecture-core-objects.md#namespace)
</details>

<details><summary><b>11. API discovery</b></summary>

- `api-resources`: short name, group/version, namespaced. `explain`: field docs from this cluster.
- Short names: `deploy rs ds sts cm sa pv pvc sc netpol ing ep cj hpa pc`.

```bash
k api-resources | grep -i deploy
k api-resources --namespaced=false
k api-resources --api-group=apps
k explain deploy.spec.strategy
```

→ [API discovery](01-architecture-core-objects.md#api-discovery)
</details>

<details><summary><b>12. Pod status and events</b></summary>

- `Pending` → scheduling (Events) · `ContainerCreating` → mounts, CNI, missing cm/secret · `ImagePullBackOff` → image or registry auth · `CrashLoopBackOff` → `logs --previous`, command/args.
- Phase (Pending, Running, Succeeded, Failed, Unknown) vs container state (Waiting, Running, Terminated).

```bash
k describe po x -n app | sed -n '/Events/,$p'
k get events -n app --sort-by=.lastTimestamp
k logs x -n app --previous
```
⚠️ `Pending` with **no events at all**: no scheduler running.

→ [Pod status and events](01-architecture-core-objects.md#pod-status-and-events)
</details>

<details><summary><b>13. create vs apply vs replace</b></summary>

- `create` fails if it exists; `apply` creates or merges; `replace` swaps the whole object; `--force` deletes and recreates.

```bash
k get po x -n app -o yaml > x.yaml       # export → edit → replace --force
k replace --force -f x.yaml
```
⚠️ Immutable fields only change via `replace --force` or delete + create: pods restart, the UID changes.

→ [create, apply, replace](01-architecture-core-objects.md#create-apply-replace)
</details>

## 02 App Config

Topic file: [02-app-config.md](02-app-config.md)

<details><summary><b>1. 02 at a glance: what each field does to a running pod</b></summary>

- env/envFrom: fixed at start, needs a restart. cm/secret volume: synced (≈1 min), never with `subPath`.
- Liveness fail → restart. Readiness fail → out of Service endpoints.
- Requests → scheduling. Limits → CPU throttled, memory → OOMKilled.

→ [Mental model](02-app-config.md#mental-model-what-each-field-does-to-a-running-pod)
</details>

<details><summary><b>2. Command and args</b></summary>

- `command` replaces ENTRYPOINT (and drops CMD); `args` replaces CMD.
- `k run … -- x` sets args; `--command -- x` sets command. `$(VAR)` is expanded by Kubernetes.

```bash
k run sleeper --image=busybox:1.36 -n app -- sleep 3600
k run sleeper --image=busybox:1.36 -n app $do --command -- sleep 3600 > sleeper.yaml
k get po sleeper -n app -o jsonpath='{.spec.containers[0].command} {.spec.containers[0].args}'
```

→ [Command and args](02-app-config.md#command-and-args)
</details>

<details><summary><b>3. Env vars and the downward API</b></summary>

- `env` single values, `envFrom` whole cm/secret; `fieldRef` (`metadata.name`, `spec.nodeName`, `status.podIP`), `resourceFieldRef` (`limits.memory`).

```bash
k set env deploy/web LOG=debug -n app
k set env deploy/web --from=configmap/app -n app
k set env deploy/web --list -n app
```
⚠️ `envFrom` imports file keys too (e.g. `app.conf`; docs for v1.37, not lab-tested), but a shell can't read `$app.conf`: mount files as a volume.

→ [Environment variables](02-app-config.md#environment-variables-and-the-downward-api)
</details>

<details><summary><b>4. ⚠️ ConfigMap: 3 ways in, which update live</b></summary>

- One key: `configMapKeyRef` · all keys: `envFrom.configMapRef` · files: a `configMap` volume.
- Only volume mounts (not `subPath`) update, after ≈1 min. `immutable: true`: no edits, less apiserver load.

```bash
k create cm app --from-literal=MODE=prod --from-file=app.conf --from-file=cfg=app.conf -n app $do > cm.yaml
k create cm app-env --from-env-file=app.env -n app        # env files can't mix with the others
k edit cm app -n app
k rollout restart deploy/web -n app                       # env consumers
```

→ [ConfigMap](02-app-config.md#configmap)
</details>

<details><summary><b>5. ⚠️ Secret</b></summary>

- `data` is base64, **not encrypted**; `stringData` takes plain text. etcd encryption needs `--encryption-provider-config`.
- Private registry: `imagePullSecrets` on the pod or its ServiceAccount. File mode: `defaultMode: 0400`.

```bash
k create secret generic db --from-literal=USER=app --from-literal=PASS=s3cr3t -n app
k create secret tls web-tls --cert=tls.crt --key=tls.key -n app
k create secret docker-registry regcred --docker-server=r.io --docker-username=u --docker-password=p -n app
k get secret db -n app -o jsonpath='{.data.PASS}' | base64 -d
```
⚠️ Plain text in `data:` is rejected or decodes to garbage.

→ [Secret](02-app-config.md#secret)
</details>

<details><summary><b>6. Probes</b></summary>

- Liveness → restart · readiness → out of endpoints, no restart · startup → holds the others off.
- `httpGet`/`tcpSocket`/`exec`/`grpc`; `periodSeconds` 10, `timeoutSeconds` 1, `failureThreshold` 3.

```yaml
startupProbe:
  httpGet:
    path: /
    port: 80
  failureThreshold: 30      # 30 × 5s to boot
  periodSeconds: 5
```
⚠️ "Restart when unhealthy" = **liveness**. Slow boot → startupProbe, not a bigger liveness delay.

→ [Probes](02-app-config.md#probes)
</details>

<details><summary><b>7. Resources and QoS</b></summary>

- Requests → scheduling; limits → CPU throttled, memory OOMKilled (exit 137).
- Guaranteed (requests = limits, or limits only) · Burstable · BestEffort (evicted first).

```bash
k set resources deploy/web -c nginx --requests=cpu=100m,memory=128Mi --limits=cpu=200m,memory=256Mi -n app
k get po sized -n app -o jsonpath='{.status.qosClass}'
```
⚠️ `128m` memory = 0.128 bytes; you meant `128Mi`. No `-c` changes every container.

→ [Resources and QoS](02-app-config.md#resources-and-qos)
</details>

<details><summary><b>8. LimitRange and ResourceQuota</b></summary>

- LimitRange: per-container defaults, min, max. ResourceQuota: namespace totals.
- With a quota on `requests.*`/`limits.*`, pods without them are rejected unless a LimitRange gives defaults.

```bash
k create quota q1 --hard=pods=5,requests.cpu=1,limits.memory=2Gi -n capped
k describe quota -n capped
k describe rs -n capped                     # FailedCreate … exceeded quota
```
⚠️ A blocked Deployment has no pod errors: read the ReplicaSet's events.

→ [LimitRange and ResourceQuota](02-app-config.md#limitrange-and-resourcequota)
</details>

<details><summary><b>9. Init and sidecar containers</b></summary>

- Init containers run one at a time, each to completion, before the app (`Init:0/2`).
- Native sidecar: an init container with `restartPolicy: Always`; starts first, stops last.

```yaml
initContainers:
  - name: log-shipper
    image: busybox:1.36
    restartPolicy: Always
```
```bash
k logs web-with-helpers -c wait-db -n app
```

→ [Init and sidecar containers](02-app-config.md#init-and-sidecar-containers)
</details>

<details><summary><b>10. Multi-container pods</b></summary>

- Shared network: `localhost:<port>`, no two containers on one port. Share files via an `emptyDir`.
- `-c` picks the container; else the `default-container` annotation or the first one.

```bash
k get po duo -n app -o jsonpath='{.spec.containers[*].name}'
k logs duo -c poller -n app
```

→ [Multi-container pods](02-app-config.md#multi-container-pods)
</details>

<details><summary><b>11. The <code>full</code> pod skeleton</b></summary>

- One manifest with every 02 field: `initContainers` (wait + native sidecar), `envFrom` cm, `env` from secret and `fieldRef`, `resources`, startup/liveness/readiness probes, cm volume + `emptyDir`.
- Write it from memory using only `k explain pod.spec.containers` and its sub-fields.

→ [Putting it together](02-app-config.md#putting-it-together)
</details>
