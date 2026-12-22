# Challenge key · 01: Architecture & core objects

> Open only after the time is up. Grade strictly: an item scores only if its verify output matches.

**Lab-verified:** not yet (offline checks only, 2026-12-22). If a verify command can't pass although your solution is right, don't count the item; note it for a writing session.

## 1. Controller-manager down (3 pt)

`idle` has no ReplicaSet and no events (`k describe deploy idle -n gate1`), so nobody is acting on Deployments. That's ladder rung 6.

```bash
k get po -n kube-system                                        # kube-controller-manager-cp not ready, or restarting
sudo crictl ps -a --name kube-controller-manager               # Exited
sudo crictl logs "$(sudo crictl ps -aq --name kube-controller-manager | head -1)"   # stat …/controller-manger.conf: no such file
sudo vim /etc/kubernetes/manifests/kube-controller-manager.yaml   # --kubeconfig=/etc/kubernetes/controller-manager.conf
k get deploy idle -n gate1 -w                                  # expected: 2/2
```
Why: with no controller-manager, a Deployment never gets its ReplicaSet. Common miss: recreating `idle`, or suspecting the scheduler. A scheduler fault would leave `Pending` pods; here there are none at all.

## 2. Stacked faults (4 pt)

| Fault | Evidence that reveals it | Fix |
|---|---|---|
| image tag `1.27.x` | `k describe po` → `ErrImagePull` | `k set image deploy/shop web=nginx:1.27 -n gate1` |
| command `nginxd` | after the image fix: `RunContainerError`, `executable file not found` | `k edit deploy shop -n gate1`: remove `command`, or write `nginx` |
| Service selector `app: shop-web` | `k get endpointslices -l kubernetes.io/service-name=shop -n gate1` → no endpoints | `k set selector svc/shop app=shop -n gate1`, or `k edit svc shop` |

Expected final state: the nginx page, `3/3`, `UP-TO-DATE 3`. Common miss: stopping when the pods run, without testing the Service. All 4 points or none.

## 3. A manifest with three errors (3 pt)

1. `apiVersion: apps/v1beta1` → `apps/v1` (`k api-resources | grep deploy`).
2. The template labels lack `track: stable`: add it. The selector had to stay.
3. `restartPolicy: OnFailure` → delete the line; a Deployment accepts only `Always`.

Common miss: removing `track` from the selector instead.

## 4. Quarantine a pod (2 pt)

```bash
POD="$(k get po -n gate1 -l app=pay -o jsonpath='{.items[0].metadata.name}')"
k label po "$POD" app- -n gate1            # leaves the selector: orphaned, still running
echo "$POD" > ~/gate1/quarantined.txt
```
Why: the ReplicaSet releases a pod that no longer matches, and creates a replacement. Common miss: removing `tier`, which isn't in the selector.

## 5. Move a Deployment (1 pt)

```bash
k get deploy -A | grep cart                                    # gate1-b
k get deploy cart -n gate1-b -o yaml > cart.yaml
vim cart.yaml                                                  # namespace: gate1; delete resourceVersion, uid, status
k create -f cart.yaml
k delete deploy cart -n gate1-b
```
Common miss: leaving `resourceVersion` in: `resourceVersion should not be set on objects to be created`.

## 6. Cluster-scoped kinds (1 pt)

```bash
k api-resources --api-group=rbac.authorization.k8s.io --namespaced=false -o name > ~/gate1/kinds.txt
```
Expected: `clusterrolebindings.rbac.authorization.k8s.io` and `clusterroles.rbac.authorization.k8s.io`. Names without the group count too.

## 7. Custom columns (2 pt)

```bash
k explain node.status.nodeInfo                                 # containerRuntimeVersion
k get no -o custom-columns='NODE:.metadata.name,RUNTIME:.status.nodeInfo.containerRuntimeVersion' > ~/gate1/nodes.txt
```

## 8. CronJob manifest (2 pt)

```bash
k create cj tidy --image=busybox:1.36 --schedule='*/30 * * * *' -n gate1 $do -- sh -c 'date; echo tidy' > ~/gate1/tidy.yaml
vim ~/gate1/tidy.yaml                                          # spec.concurrencyPolicy: Forbid, beside schedule
```
Common miss: `$do` not exported on this host, so the CronJob was really created; or the field placed inside `jobTemplate`.

## 9. Static pod on a worker (2 pt)

```bash
# on cp: generate; w1 has no kubeconfig
k run probe --image=busybox:1.36 -l role=probe -n default $do --command -- sleep 1d
# on w1: paste it into the kubelet's directory
sudo grep staticPodPath /var/lib/kubelet/config.yaml
sudo vim /etc/kubernetes/manifests/probe.yaml                  # sudo mkdir -p the directory if it's missing
```
Common miss: no `--command`, so the words end up in `args`; or the file placed on `cp`, which gives `probe-cp`.
