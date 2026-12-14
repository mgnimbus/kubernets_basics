# 01 · Architecture & Core Objects

**Domain:** Cluster Architecture (25%), and the base for every other topic · **Est.:** 4h (1h flashcards, 2h lab, 1h quiz + review)

## Objectives
- Name every control-plane and node component, what it does, and where it runs on a kubeadm cluster.
- Trace a `kubectl apply` from the API server to a running container.
- Create, label, select and scale pods, ReplicaSets, Deployments and Namespaces imperatively in seconds.
- Tell namespaced resources from cluster-scoped ones, and find any resource's short name or API group.
- Read pod status and events, and map them to a cause.

## Flashcards

In [FLASHCARDS.md → 01 Architecture and Core Objects](FLASHCARDS.md#01-architecture-and-core-objects) (22 cards). Do them before the lab, and again before the quiz.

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
