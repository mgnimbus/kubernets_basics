# CKA Flashcards

All flashcards in one place, grouped by topic. Self-test: read the question, answer it out loud, then expand the card. Note any misses in the topic's row in [progress.md](progress.md).

| Topic | Cards |
|---|---|
| [00 Terminal Speed](#00-terminal-speed) | 23 |
| [01 Architecture and Core Objects](#01-architecture-and-core-objects) | 22 |
| [02 App Config](#02-app-config) | 23 |

## 00 Terminal Speed

Topic file: [00-terminal-speed.md](00-terminal-speed.md)

<details><summary>1. What do you type when you ssh into each task's host? (Quick Reference → BASH)</summary>

Every task runs on its own host (`ssh <host>`, then `exit` back to `base`). `k` and bash completion are **already set up on those hosts**, but anything you set yourself is **lost on the next host**. Keep it to one line per host:
```bash
export do="--dry-run=client -o yaml" now="--force --grace-period 0"
```
Only if `k` or completion is missing: `alias k=kubectl; source <(kubectl completion bash); complete -o default -F __start_kubectl k`.
</details>

<details><summary>2. `--now` vs `--force --grace-period 0`?</summary>

`k delete po x --now` uses a 1-second grace period, so it's fast and still clean, and it's listed in the Quick Reference. `$now` (`--force --grace-period 0`) skips waiting for the kubelet altogether. Use it for stuck or terminating pods, or when you're short on time.
</details>

<details><summary>3. Minimal ~/.vimrc for YAML?</summary>

```vim
set expandtab tabstop=2 shiftwidth=2 autoindent number
```
`:set paste` before pasting from the docs (stops auto-indent from doubling up); `:set nopaste` after.
</details>

<details><summary>4. How do you switch context and namespace safely?</summary>

```bash
k config use-context <ctx>                       # copy it from the task header, every task
k config set-context --current --namespace=<ns>  # or pass -n <ns> on every command (preferred)
k config current-context
```
</details>

<details><summary>5. Fastest way to get the field path for e.g. a toleration?</summary>

`k explain pod.spec.tolerations` · recursive view: `k explain pod.spec --recursive | less`
</details>

<details><summary>6. Generate pod / deploy / svc / job / cronjob / cm / secret YAML?</summary>

```bash
k run web --image=nginx --port=80 $do
k create deploy web --image=nginx --replicas=3 $do
k expose deploy web --port=80 --target-port=8080 --type=NodePort $do
k create job j1 --image=busybox $do -- sh -c 'echo hi'
k create cronjob c1 --image=busybox --schedule='*/5 * * * *' $do -- date
k create cm app --from-literal=K=V --from-file=app.conf $do
k create secret generic db --from-literal=PASS=x $do
```
</details>

<details><summary>7. Apply YAML without creating a file (Quick Reference → Creating objects)?</summary>

```bash
k apply -f - <<EOF
apiVersion: v1
kind: Pod
metadata: {name: x}
spec: {containers: [{name: x, image: nginx}]}
EOF
```
Saving to a file is usually better in the exam, because then you can fix it and re-apply.
</details>

<details><summary>8. Run a throwaway debug pod for network tests?</summary>

`k run tmp --rm -it --restart=Never --image=busybox:1.36 -- sh` (`wget -qO- svc:port`, `nslookup svc`). For curl use `--image=curlimages/curl`; for full tools use `nicolaka/netshoot`.
</details>

<details><summary>9. Debug a pod with no shell, or debug a node (Quick Reference → running Pods)?</summary>

```bash
k debug my-pod -it --image=busybox:1.36                     # ephemeral container in the pod
k debug my-pod -it --image=busybox:1.36 --target=<ctr>      # share that container's process namespace
k debug node/w1 -it --image=busybox:1.36                    # host filesystem at /host; chroot /host
```
</details>

<details><summary>10. How do you edit a field that can't be changed in place on a pod?</summary>

`k edit po x`. Saving fails and writes a copy to `/tmp/kubectl-edit-*.yaml`. Then `k replace -f /tmp/kubectl-edit-xxx.yaml --force`, which deletes and recreates the pod.
</details>

<details><summary>11. Merge patch vs JSON patch, and how do you patch replicas?</summary>

```bash
k patch node w1 -p '{"spec":{"unschedulable":true}}'                                         # strategic merge (default)
k patch deploy web --type=json -p='[{"op":"remove","path":"/spec/template/spec/containers/0/livenessProbe"}]'
k patch deploy web --subresource=scale --type=merge -p '{"spec":{"replicas":2}}'
```
In a strategic-merge patch of a container list, the container `name` is required because it's the merge key.
</details>

<details><summary>12. jsonpath: one field, a list, and a filter?</summary>

```bash
k get po x -o jsonpath='{.status.podIP}'
k get no -o jsonpath='{range .items[*]}{.metadata.name}{"\n"}{end}'
k get no -o jsonpath='{.items[*].status.addresses[?(@.type=="InternalIP")].address}'
k get cm myconfig -o jsonpath='{.data.ca\.crt}'                  # escape dots in key names
```
</details>

<details><summary>13. custom-columns: images per pod, and taints per node?</summary>

```bash
k get po -A -o custom-columns='NS:.metadata.namespace,NAME:.metadata.name,IMAGE:.spec.containers[*].image'
k get no -o custom-columns='NODE:.metadata.name,KEY:.spec.taints[*].key,EFFECT:.spec.taints[*].effect'
```
The taints version is on the Quick Reference under Nodes and cluster, so copy it from there rather than typing it.
</details>

<details><summary>14. Sort and filter output?</summary>

```bash
k get po -A --sort-by='.status.containerStatuses[0].restartCount'
k get pv --sort-by=.spec.capacity.storage
k get events -A --sort-by=.metadata.creationTimestamp
k get po --field-selector=status.phase=Running
k get no --selector='!node-role.kubernetes.io/control-plane'     # workers only
```
</details>

<details><summary>15. Decode every key of a secret at once?</summary>

```bash
k get secret s -o go-template='{{range $k,$v := .data}}{{$k}}={{$v|base64decode}}{{"\n"}}{{end}}'
```
For one key: `k get secret s -o jsonpath='{.data.PASS}' | base64 -d`.
</details>

<details><summary>16. Logs: previous crash, one container, all pods of a deployment, by label?</summary>

```bash
k logs x --previous
k logs x -c sidecar
k logs deploy/web
k logs -l app=web --all-containers
```
</details>

<details><summary>17. Copy a file into or out of a pod, and when does `kubectl cp` fail?</summary>

`k cp /tmp/f ns/pod:/tmp/f` · `k cp ns/pod:/tmp/f /tmp/f`. It needs `tar` in the image. Without it, fall back to `k exec -n ns pod -- cat /tmp/f > /tmp/f`.
</details>

<details><summary>18. Watch the API calls kubectl makes (useful to find a resource's API path)?</summary>

`k get po --v=6` shows the URLs and status codes. `--v=8` also shows the request and response bodies.
</details>

<details><summary>19. Exam keyboard gotchas?</summary>

- Terminal: copy **Ctrl+Shift+C**, paste **Ctrl+Shift+V** (or right-click). Other apps: Ctrl+C / Ctrl+V.
- **Ctrl+W closes the browser tab.** Use **Ctrl+Alt+W** to delete a word in the terminal.
- The **Insert key is disabled**, so in vim press `i` to start typing.
- Ctrl+F in the browser does find-in-page (use it on the docs).
</details>

<details><summary>20. Which doc sites are allowed?</summary>

kubernetes.io/docs, kubernetes.io/blog, helm.sh/docs, gateway-api.sigs.k8s.io (CKA). You can search within the sites but not open external results.
</details>

<details><summary>21. Vim survival: open, type, save, quit? (full guide: vim-basics.md)</summary>

`vi x.yaml` → press `i` (insert mode) → type → `Esc` → `:wq` + Enter to save and quit. To quit without saving: `Esc`, then `:q!`. If you're unsure which mode you're in, press `Esc` twice.
</details>

<details><summary>22. Vim: the 10 moves that cover 95% of YAML edits?</summary>

All of these are typed in normal mode (press `Esc` first):

| Keys | Does |
|---|---|
| `/text` + Enter, `n` | search, next match |
| `:42` | go to line 42 (where a YAML error points) |
| `gg` / `G` | top / bottom of the file |
| `dd` / `5dd` | delete (cut) 1 / 5 lines |
| `yy` / `p` | copy a line / paste it below |
| `u` / `Ctrl+r` | undo / redo |
| `o` | open a new line below and start typing |
| `x` | delete one character |
| `V` + `j`/`k` then `>` / `<` | select lines and shift them right / left |
| `:set paste` | before pasting from docs; `:set nopaste` after |
</details>

<details><summary>23. Is nano available in the exam?</summary>

The LF instructions don't say which editors are installed. They do describe vi's insert mode, so plan on **vim**. At the start you can check with `which nano`. If it's there, `export KUBE_EDITOR=nano` makes `k edit` use it, but don't rely on that.
</details>

## 01 Architecture and Core Objects

Topic file: [01-architecture-core-objects.md](01-architecture-core-objects.md)

<details><summary>1. Control-plane components and their jobs?</summary>

- **kube-apiserver**: the only component that talks to etcd. Handles authn, authz and admission, and serves the REST API.
- **etcd**: key-value store holding all cluster state.
- **kube-scheduler**: assigns unscheduled pods to nodes by setting `spec.nodeName`.
- **kube-controller-manager**: runs the reconcile loops (Deployment, ReplicaSet, Node, Endpoint/EndpointSlice, ServiceAccount, Job, …).
- **cloud-controller-manager**: talks to the cloud provider for LBs, routes and node lifecycle. Not present on the lab cluster.
</details>

<details><summary>2. Node components?</summary>

**kubelet** (systemd service, not a pod) · **container runtime** (containerd via CRI) · **kube-proxy** (DaemonSet that programs iptables/IPVS rules for Services) · the CNI plugin's agent (e.g. the calico-node DaemonSet).
</details>

<details><summary>3. On kubeadm, how do the control-plane components run, and where are they defined?</summary>

As **static pods**. The kubelet reads the manifests in `/etc/kubernetes/manifests/` (`kube-apiserver.yaml`, `kube-controller-manager.yaml`, `kube-scheduler.yaml`, `etcd.yaml`). Edit a file and the kubelet recreates the pod. There's no `kubectl apply` involved.
</details>

<details><summary>4. How does the kubelet know where the static pod directory is?</summary>

`staticPodPath` in `/var/lib/kubelet/config.yaml`. Find the config file with `ps aux | grep kubelet` (look for the `--config` flag) or `systemctl cat kubelet`.
</details>

<details><summary>5. How do you recognise a static pod's mirror in `kubectl get po`?</summary>

The node name is appended to the pod name (`kube-apiserver-cp`), and `ownerReferences` points to `kind: Node`. Deleting the mirror pod with kubectl does nothing lasting; the kubelet recreates it.
</details>

<details><summary>6. Request flow for `kubectl create deploy web --image=nginx`?</summary>

kubectl → apiserver (authn → authz/RBAC → mutating admission → schema validation → validating admission) → etcd. Then the Deployment controller creates a ReplicaSet, the ReplicaSet controller creates Pods, the scheduler binds them to nodes, and the kubelet on each node calls CRI to pull the image and start the container. Finally the kubelet reports status back to the apiserver.
</details>

<details><summary>7. Pod vs ReplicaSet vs Deployment, in one line each?</summary>

A **Pod** is one or more containers sharing network and IPC namespaces and volumes. A **ReplicaSet** keeps N pods matching a selector running. A **Deployment** manages ReplicaSets so it can do rolling updates and rollbacks. You almost never create a ReplicaSet directly.
</details>

<details><summary>8. Which Deployment fields are immutable?</summary>

`spec.selector`. The labels in `spec.template.metadata.labels` must match the selector or the apiserver rejects the object.
</details>

<details><summary>9. You hand-create a pod with label `app=web`, then create an RS with selector `app=web` and replicas=3. How many new pods does the RS create?</summary>

2. The RS adopts any existing pod that matches its selector and has no controller owner.
</details>

<details><summary>10. Which are cluster-scoped: Node, PV, PVC, StorageClass, Namespace, ClusterRole, Role, IngressClass?</summary>

Node, PV, StorageClass, Namespace, ClusterRole and IngressClass are cluster-scoped. PVC and Role are namespaced. To check any resource: `k api-resources --namespaced=false`.
</details>

<details><summary>11. How do you find a resource's short name and API group?</summary>

`k api-resources | grep -i <name>` gives NAME, SHORTNAMES, APIVERSION, NAMESPACED and KIND. Examples: `deploy`, `rs`, `ds`, `sts`, `cm`, `sa`, `pv`, `pvc`, `sc`, `netpol`, `ing`, `ep`, `cj`, `hpa`, `pc`.
</details>

<details><summary>12. Label selector syntax for equality and set-based filters?</summary>

`-l app=web,tier!=db` · `-l 'env in (prod,stg)'` · `-l '!canary'` (key absent). To label or unlabel: `k label po x env=prod`, `k label po x env-`, `--overwrite` to change a value.
</details>

<details><summary>13. Labels vs annotations?</summary>

Selectors work on labels, which are short identifying values. Annotations hold arbitrary non-identifying metadata (e.g. `kubernetes.io/change-cause`, tool config). Nothing selects on annotations.
</details>

<details><summary>14. The default namespaces, and what each holds?</summary>

`default` · `kube-system` (control plane, CoreDNS, CNI, kube-proxy) · `kube-public` (the `cluster-info` ConfigMap, readable by anyone) · `kube-node-lease` (Lease objects, the node heartbeats).
</details>

<details><summary>15. Pod phases vs container states?</summary>

Pod **phase**: Pending, Running, Succeeded, Failed, Unknown. Container **state**: Waiting (with a reason such as `ContainerCreating`, `ImagePullBackOff`, `CrashLoopBackOff`), Running, Terminated (with a reason and exit code). The STATUS column in `kubectl get po` shows the most specific reason.
</details>

<details><summary>16. Pending vs ContainerCreating vs ImagePullBackOff vs CrashLoopBackOff: where do you look first?</summary>

- **Pending**: no node was chosen yet, so it's a scheduler problem → `k describe po` Events (insufficient CPU, taints, affinity, unbound PVC).
- **ContainerCreating**: a node was chosen but setup is stuck → Events (volume mount, CNI, Secret or ConfigMap missing).
- **ImagePullBackOff**: wrong image name or tag, or a private registry without `imagePullSecrets`.
- **CrashLoopBackOff**: the app keeps exiting → `k logs po --previous`, then check the command and args.
</details>

<details><summary>17. A pod's `restartPolicy` options, and which ones each workload allows?</summary>

`Always` (default; the only value Deployments, RS and DaemonSets accept) · `OnFailure` and `Never` (Jobs need one of these two). `k run` creates a bare pod with `Always` unless you pass `--restart=Never`.
</details>

<details><summary>18. `kubectl create` vs `apply` vs `replace`?</summary>

`create` errors if the object already exists. `apply` creates or merges (three-way, tracked by the last-applied annotation or server-side apply). `replace` swaps in the full object and errors if it's missing. Add `--force` to delete and recreate, which is how you change immutable fields.
</details>

<details><summary>19. How do you scale a Deployment, and how do you autoscale one?</summary>

`k scale deploy web --replicas=5` · `k autoscale deploy web --min=2 --max=5 --cpu-percent=70` (needs metrics-server; topic 03).
</details>

<details><summary>20. Command vs args in a pod spec, mapped to Docker?</summary>

`command` overrides ENTRYPOINT and `args` overrides CMD. With `k run x --image=busybox -- sleep 3600`, everything after `--` becomes **args**. Add `--command` to make it the **command** instead.
</details>

<details><summary>21. How do you see which node a pod landed on, and its IP?</summary>

`k get po -o wide`. To filter by node: `k get po -A --field-selector spec.nodeName=w1`.
</details>

<details><summary>22. How do you list everything in a namespace?</summary>

`k get all -n ns` covers the common workload kinds and Services only, not ConfigMaps, Secrets, PVCs, Roles or Ingresses. For a complete list: `kubectl api-resources --verbs=list --namespaced -o name | xargs -n1 kubectl get -n ns --ignore-not-found --show-kind`.
</details>

## 02 App Config

Topic file: [02-app-config.md](02-app-config.md)

<details><summary>1. Three ways to consume a ConfigMap in a pod?</summary>

A single key via `env[].valueFrom.configMapKeyRef` · all keys via `envFrom[].configMapRef` · files via `volumes[].configMap` plus a `volumeMount`.
</details>

<details><summary>2. You edit a ConfigMap. Which consumers see the change without a restart?</summary>

Only **volume mounts** (not `subPath`), and only after the kubelet sync delay (up to about a minute). Env vars and `subPath` mounts need the pod to restart: `k rollout restart deploy/x`.
</details>

<details><summary>3. Create a cm from a literal, a file, a file under a different key, and an env file?</summary>

```bash
k create cm app --from-literal=MODE=prod --from-file=app.conf --from-file=cfg=app.conf --from-env-file=app.env
```
</details>

<details><summary>4. What does `immutable: true` on a cm or secret do?</summary>

It blocks changes to the data (you have to delete and recreate the object) and lets the kubelet stop watching it, which reduces apiserver load.
</details>

<details><summary>5. Secret `data` vs `stringData`?</summary>

Values in `data` must be base64-encoded. `stringData` takes plain text, which the apiserver encodes and merges into `data` on write. Decode with `k get secret s -o jsonpath='{.data.PASS}' | base64 -d`.
</details>

<details><summary>6. Imperative commands for generic, TLS and registry secrets?</summary>

```bash
k create secret generic db --from-literal=USER=app --from-literal=PASS=s3cr3t
k create secret tls web-tls --cert=tls.crt --key=tls.key
k create secret docker-registry regcred --docker-server=r.io --docker-username=u --docker-password=p
```
</details>

<details><summary>7. Are Secrets encrypted in etcd by default?</summary>

No, they're only base64-encoded. Encryption at rest needs an `EncryptionConfiguration` file passed to the apiserver with `--encryption-provider-config`. Existing secrets are only encrypted after you rewrite them: `k get secrets -A -o json | k replace -f -`.
</details>

<details><summary>8. How does a pod pull from a private registry?</summary>

Set `spec.imagePullSecrets: [{name: regcred}]` on the pod, or attach the secret to the ServiceAccount so every pod using it gets it.
</details>

<details><summary>9. Liveness vs readiness vs startup probe: what does each failure cause?</summary>

- **Liveness** fail: the kubelet **restarts** the container.
- **Readiness** fail: the pod is **removed from Service endpoints**. No restart.
- **Startup**: liveness and readiness are held off until it succeeds. If it fails, the container is restarted.
</details>

<details><summary>10. Probe mechanisms and key timing fields?</summary>

`httpGet`, `tcpSocket`, `exec`, `grpc` · `initialDelaySeconds`, `periodSeconds` (default 10), `timeoutSeconds` (1), `failureThreshold` (3), `successThreshold` (must be 1 for liveness and startup).
</details>

<details><summary>11. A slow-booting app (up to 120s) keeps getting killed by its liveness probe. What's the clean fix?</summary>

Add a `startupProbe` with `failureThreshold × periodSeconds ≥ 120` (e.g. 30 × 5s). Don't just inflate `initialDelaySeconds` on liveness.
</details>

<details><summary>12. Requests vs limits?</summary>

The scheduler places pods based on **requests**. The kernel enforces **limits** through cgroups: going over the CPU limit means **throttling**, going over the memory limit means **OOMKilled** (exit code 137).
</details>

<details><summary>13. QoS classes and the rule for each?</summary>

- **Guaranteed**: every container sets CPU and memory requests equal to limits. Setting only limits works too, because requests default to the limits.
- **Burstable**: at least one request or limit is set, but the pod isn't Guaranteed.
- **BestEffort**: nothing is set. These pods are evicted first under node pressure.

Check with `k get po x -o jsonpath='{.status.qosClass}'`.
</details>

<details><summary>14. CPU and memory unit gotchas?</summary>

`500m` = 0.5 CPU. `128Mi` (mebibytes) is not `128M` (megabytes), and `128m` memory means 0.128 **bytes**, which is a classic typo.
</details>

<details><summary>15. LimitRange vs ResourceQuota?</summary>

A **LimitRange** works per container or pod within a namespace: it sets default requests and limits and enforces min, max and ratio. A **ResourceQuota** caps **namespace totals**: `requests.cpu`, `limits.memory`, `pods`, `count/deployments.apps`, and so on.
</details>

<details><summary>16. A namespace has a ResourceQuota on `requests.cpu`. You create a pod with no requests. What happens?</summary>

It's **rejected** ("must specify requests.cpu"), unless a LimitRange in the namespace supplies defaults.
</details>

<details><summary>17. A Deployment exists but has 0 pods after a quota was added. Where's the error?</summary>

Not on the pods, because none exist. Look at the ReplicaSet's events: `k describe rs -n ns` shows `FailedCreate … exceeded quota`.
</details>

<details><summary>18. Init container semantics?</summary>

Init containers run **sequentially**, each **to completion**, before the app containers start. If one fails, the pod restarts it according to `restartPolicy`. Pod status shows `Init:0/2`, `Init:Error` or `Init:CrashLoopBackOff`. Logs: `k logs po -c <init-name>`.
</details>

<details><summary>19. How do you declare a native sidecar?</summary>

Put it in `initContainers` with `restartPolicy: Always`. It starts before the app containers, keeps running alongside them, and is stopped after them, which matters for Jobs.
</details>

<details><summary>20. How do containers in a pod share data and network?</summary>

They share the network namespace, so they reach each other on `localhost:<port>` and can't both bind the same port. For files, mount an `emptyDir` volume into each container.
</details>

<details><summary>21. Expose the pod's name and node to the app without hard-coding?</summary>

Use the downward API: `env[].valueFrom.fieldRef.fieldPath: metadata.name`, `spec.nodeName`, `status.podIP`. For resources: `resourceFieldRef.resource: limits.memory`.
</details>

<details><summary>22. Set env or resources on an existing Deployment without editing YAML?</summary>

```bash
k set env deploy/web --from=configmap/app
k set env deploy/web LOG=debug
k set resources deploy/web -c nginx --requests=cpu=100m,memory=128Mi --limits=cpu=200m,memory=256Mi
```
</details>

<details><summary>23. Container status shows `OOMKilled` and restarts keep climbing. What are the two fixes?</summary>

Raise `limits.memory`, or fix the app's memory use. Confirm first with `k describe po` (`Last State: Terminated, Reason: OOMKilled, Exit Code: 137`).
</details>
