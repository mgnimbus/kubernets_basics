# 01 · Architecture & Core Objects

**Domain:** Cluster Architecture (25%), and the base for every other topic · **Est.:** 4h (1h flashcards, 2h lab, 1h quiz + review)

## Objectives
- Name every control-plane and node component, what it does, and where it runs on a kubeadm cluster.
- Trace a `kubectl apply` from the API server to a running container.
- Create, label, select and scale pods, ReplicaSets, Deployments and Namespaces imperatively in seconds.
- Tell namespaced resources from cluster-scoped ones, and find any resource's short name or API group.
- Read pod status and events, and map them to a cause.

## Flashcards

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

## Speed pointers

```bash
k run web --image=nginx -l app=web,tier=fe --port=80
k create deploy web --image=nginx:1.27 --replicas=3 -n app
k scale deploy web --replicas=5 -n app
k set image deploy/web nginx=nginx:1.28 -n app
k label no w1 disk=ssd
k get po -n app -L app,tier                      # labels as columns
k describe po x -n app | sed -n '/Events/,$p'    # events only
k get events -n app --sort-by=.lastTimestamp
k logs x -n app --previous                       # last crashed container
k get po x -n app -o yaml > x.yaml              # export → edit → replace --force
```

Minimal Deployment skeleton (normally generated with `$do`):

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
  namespace: app
spec:
  replicas: 3
  selector:
    matchLabels: {app: web}
  template:
    metadata:
      labels: {app: web}
    spec:
      containers:
      - name: nginx
        image: nginx:1.27
        ports:
        - containerPort: 80
```

**Docs:** Concepts → Overview → Components · Workloads → Pods / Deployments · `kubectl` quick reference.

## Lab: build (~45 min)

On the lab CP node:

1. **Explore the control plane.**
   ```bash
   ls /etc/kubernetes/manifests/
   sudo grep staticPodPath /var/lib/kubelet/config.yaml
   k get po -n kube-system -o wide
   sudo crictl ps --name kube-apiserver
   systemctl status kubelet --no-pager
   ```
   Write down which components are pods, which are DaemonSets, and which are systemd services.
2. **Create your own static pod.** Write `/etc/kubernetes/manifests/static-web.yaml` (nginx). Confirm `static-web-cp` appears, then try `k delete po static-web-cp` and watch it come back. Remove the file and watch it go.
3. **Namespaces and objects.** Create ns `app`, deploy `web` (3 replicas), expose it as ClusterIP, then scale to 5 and back to 2. Watch with `k get rs,po -n app -w` in a second WezTerm pane.
4. **RS adoption.** Create a bare pod labelled `app=orphan`, then an RS (write the YAML by hand) with selector `app=orphan` and replicas=3. Count the pods. Then remove the label from one pod and watch the RS replace it.
5. **API discovery.** Using `k api-resources`, list every cluster-scoped kind and every kind in the `apps` group.

## Lab: break/fix (~45 min)

Ideally get someone (or Claude) to inject these without telling you which is which. Otherwise run them in a random order. Diagnose each using only `get`, `describe`, `logs` and `events`.

| # | Inject | Symptom to recognise | Fix |
|---|---|---|---|
| B1 | `k set image deploy/web nginx=nginx:does-not-exist -n app` | `ImagePullBackOff`, old pods still running | `k rollout undo deploy/web -n app` |
| B2 | `k run crash --image=busybox -- false` | `CrashLoopBackOff`, `--previous` logs empty, exit code 1 | correct the command |
| B3 | `k run big --image=nginx` with `requests.cpu: 64` | `Pending`, "Insufficient cpu" | lower the requests |
| B4 | Deployment whose template labels don't match the selector | apply rejected: `selector does not match template labels` | fix the labels |
| B5 | `sudo mv /etc/kubernetes/manifests/kube-scheduler.yaml /tmp/` then create a deploy | New pods stay `Pending` with no scheduler events | move the manifest back |
| B6 | Pod referencing `configMapRef: missing` | `CreateContainerConfigError` | create the cm |

## Edge cases that cost points
- Creating the object in the **wrong namespace**. Always pass `-n` and check the task text twice.
- `k run` with `--` passes **args**, not command. Busybox needs a long-running command or it exits and the pod lands in `Completed` or `CrashLoopBackOff`.
- The selector is immutable. To change it, delete and recreate the Deployment.
- `k get all` hides ConfigMaps, Secrets, PVCs and Ingresses, so they're easy to miss.
- Deleting a static mirror pod with kubectl doesn't remove it. Remove the manifest file.
- If the scheduler is down, nothing gets scheduled, but pods that are already running stay up.

## Quiz

Pass mark 80% (10/12). Items marked ⏱ are hands-on; target 4 min each.

1. Which control-plane component is the only one that reads and writes etcd?
2. Where does a kubeadm cluster keep its static pod manifests, and which component watches that directory?
3. What is the `ownerReferences` kind of a static mirror pod?
4. A pod shows `Pending` with no events at all. What's the most likely cause?
5. Name three cluster-scoped resource kinds other than Node and Namespace.
6. What does `k run x --image=busybox -- sleep 3600` set: `command` or `args`?
7. ⏱ In ns `quiz1`, create deployment `api` with image `nginx:1.27`, 3 replicas, and labels `app=api,team=core` on the pods.
8. ⏱ Label node `w2` with `zone=b`, then list nodes showing the `zone` label as a column.
9. ⏱ Create a static pod `audit` (image `busybox:1.36`, command `sleep 1d`) on the **control-plane node**, and confirm it shows in kubectl.
10. ⏱ Write all pod names in `kube-system` that run on node `cp` to `/tmp/cp-pods.txt`, one per line.
11. ⏱ Deployment `broken` in ns `quiz1` won't create pods (you inject this one: selector `app=x`, template label `app=y`; apply via `k create -f` fails). Make it run with 2 replicas.
12. What's the difference between `k replace --force -f x.yaml` and `k apply -f x.yaml`?

<details><summary>Answers</summary>

1. kube-apiserver.
2. `/etc/kubernetes/manifests/` (set by `staticPodPath` in the kubelet config), watched by the **kubelet**.
3. `Node`.
4. No scheduler is running (kube-scheduler is down or its manifest was removed). With a scheduler present you'd at least see a `FailedScheduling` event.
5. Any three of: PersistentVolume, StorageClass, ClusterRole, ClusterRoleBinding, IngressClass, CustomResourceDefinition, PriorityClass.
6. `args` (add `--command` to set `command`).
7. ```bash
   k create ns quiz1
   k create deploy api --image=nginx:1.27 --replicas=3 -n quiz1 $do > api.yaml
   # set metadata.labels in the template and matchLabels to app=api,team=core (or just add team=core to both)
   k apply -f api.yaml && k get po -n quiz1 --show-labels
   ```
8. ```bash
   k label no w2 zone=b
   k get no -L zone
   ```
9. ```bash
   k run audit --image=busybox:1.36 $do --command -- sleep 1d | sudo tee /etc/kubernetes/manifests/audit.yaml
   k get po audit-cp          # in the default namespace
   ```
10. ```bash
    k get po -n kube-system --field-selector spec.nodeName=cp -o name | cut -d/ -f2 > /tmp/cp-pods.txt
    ```
11. Edit the YAML so `selector.matchLabels` and `template.metadata.labels` match (both `app=x`, say), set `replicas: 2`, then apply it. Check with `k get deploy broken -n quiz1`, which should show `2/2`.
12. `apply` merges the change into the live object, which fails on immutable fields. `replace --force` deletes and recreates the object, so immutable fields can change but pods restart and the UID changes.
</details>

## Done criteria
- [ ] Quiz ≥ 10/12, each hands-on item in under 4 min
- [ ] Can list the components and their locations without notes
- [ ] All six break/fix cases diagnosed from `describe` and `logs` alone
- [ ] Score logged in [progress.md](progress.md)
