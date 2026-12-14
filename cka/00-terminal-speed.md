# 00 · Terminal Speed

The exam has 15–20 tasks in 120 min. Every 30s you save on typing is time you can spend verifying.

> The exam terminal is **bash** on a remote Linux desktop, not your zsh/WezTerm. Practice these habits in bash on the lab CP node so they're automatic.

## Objectives
- Set up the shell in under 60s at the start of the exam.
- Generate any common manifest imperatively rather than typing YAML.
- Find the right docs page in under 30s.
- Never run a task in the wrong context or namespace.

## Flashcards

<details><summary>What do you type first when the exam starts?</summary>

```bash
alias k=kubectl                       # usually pre-set; harmless to redo
export do="--dry-run=client -o yaml"  # k run x --image=nginx $do > x.yaml
export now="--force --grace-period 0" # k delete po x $now
complete -o default -F __start_kubectl k   # only if completion for k is missing
```
</details>

<details><summary>Minimal ~/.vimrc for YAML?</summary>

```vim
set expandtab tabstop=2 shiftwidth=2 autoindent number
```
`:set paste` before pasting from the docs (stops auto-indent from doubling up); `:set nopaste` after.
</details>

<details><summary>How do you switch context and namespace safely?</summary>

```bash
k config use-context <ctx>                     # copy it from the task header, every task
k config set-context --current --namespace=<ns> # or pass -n <ns> on every command (preferred)
k config current-context
```
</details>

<details><summary>Fastest way to get the field path for e.g. a toleration?</summary>

`k explain pod.spec.tolerations` · recursive view: `k explain pod.spec --recursive | less`
</details>

<details><summary>Generate pod / deploy / svc / job / cronjob / cm / secret YAML?</summary>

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

<details><summary>Run a throwaway debug pod for network tests?</summary>

`k run tmp --rm -it --restart=Never --image=busybox:1.36 -- sh` (`wget -qO- svc:port`, `nslookup svc`). For curl use `--image=curlimages/curl`; for full tools use `nicolaka/netshoot`.
</details>

<details><summary>How do you edit a field that can't be changed in place on a pod?</summary>

`k edit po x`. Saving fails and writes a copy to `/tmp/kubectl-edit-*.yaml`. Then `k replace -f /tmp/kubectl-edit-xxx.yaml --force`, which deletes and recreates the pod.
</details>

<details><summary>Get just one field, or watch something change?</summary>

`k get po x -o jsonpath='{.status.podIP}'` · `k get po -w` · `k get po -o wide --show-labels`
</details>

<details><summary>Sort and filter output?</summary>

`k get po -A --sort-by=.metadata.creationTimestamp` · `k get po --field-selector status.phase=Running` · `-l app=web`
</details>

<details><summary>Copy text in the exam terminal?</summary>

Ctrl+Shift+C / Ctrl+Shift+V in the terminal. Plain Ctrl+C/V works in Firefox. Ctrl+W closes the browser tab, so never use it to delete a word in the terminal.
</details>

<details><summary>Which doc sites are allowed?</summary>

kubernetes.io/docs, kubernetes.io/blog, helm.sh/docs, gateway-api.sigs.k8s.io (CKA). You can search within the sites but not open external results.
</details>

## Docs navigation: pages to know cold

| Need | kubernetes.io path / search term |
|---|---|
| kubectl cheat sheet | `/docs/reference/kubectl/quick-reference/` |
| PV/PVC YAML | search "persistent volumes" |
| NetworkPolicy YAML | search "network policies" |
| Ingress YAML | search "ingress" |
| etcd backup | search "operating etcd" |
| kubeadm upgrade | search "upgrading kubeadm clusters" |
| RBAC | search "using rbac authorization" |
| Taints/affinity | search "taint and toleration", "assign pods nodes" |
| Gateway API | gateway-api.sigs.k8s.io → Guides → HTTP routing |

## Lab
1. In `lab/`, bring the cluster up (see [lab/README.md](lab/README.md)).
2. On the CP node: set up the aliases and `~/.vimrc` from memory, then time yourself. The target is under 60s.
3. Speed drill: generate YAML for a pod, deployment, svc, job, cronjob, cm and secret with `$do` in under 5 min total.

## Quiz
Target: each item under 1 min.

1. Generate pod `p1` (image `nginx:1.27`, label `tier=fe`) YAML into `p1.yaml`, then create the pod from that file.
2. Create deployment `d1` with 2 replicas of `httpd`, in namespace `q0` (create the ns too).
3. Expose `d1` as a ClusterIP on port 8080 → targetPort 80.
4. Print only the node names, one per line.
5. Create pod `p2` (`nginx`), then force-delete it immediately.
6. Show the field documentation for `deployment.spec.strategy`.
7. Change pod `p1`'s image (pods allow image changes in place). Then try changing its `resources` with `k edit`. What happens?
8. Test the service from a throwaway pod and print the HTML.
9. List all pods in all namespaces, sorted by restart count.
10. What's the kubernetes.io page for an etcd snapshot?

<details><summary>Answers</summary>

```bash
k run p1 --image=nginx:1.27 -l tier=fe $do > p1.yaml && k apply -f p1.yaml    # 1
k create ns q0 && k create deploy d1 --image=httpd --replicas=2 -n q0          # 2
k expose deploy d1 --port=8080 --target-port=80 -n q0                          # 3
k get no -o jsonpath='{range .items[*]}{.metadata.name}{"\n"}{end}'            # 4 (or: k get no -o name)
k run p2 --image=nginx && k delete po p2 $now                                 # 5
k explain deploy.spec.strategy                                                 # 6
k set image po/p1 p1=nginx:1.28                                                # 7 works; a normal edit of resources is rejected (only the resize subresource may change them: k edit po p1 --subresource resize). Other forbidden fields → replace --force
k run tmp --rm -it --restart=Never --image=busybox:1.36 -n q0 -- wget -qO- d1:8080   # 8
k get po -A --sort-by='.status.containerStatuses[0].restartCount'              # 9
# 10: "Operating etcd clusters for Kubernetes" → /docs/tasks/administer-cluster/configure-upgrade-etcd/
```
</details>

## Done criteria
- [ ] Shell setup typed from memory in under 60s
- [ ] Quiz items under 1 min each, 9/10 or better
