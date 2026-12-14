# 00 · Terminal Speed

The exam has 15–20 tasks in 120 min. Every 30s you save on typing is time you can spend verifying.

> The exam terminal is **bash** on a remote Linux desktop, not your zsh/WezTerm. Practise these habits in bash on the lab CP node so they're automatic.

**Your main in-exam reference:** the [kubectl Quick Reference](https://kubernetes.io/docs/reference/kubectl/quick-reference/), which is allowed during the exam (kubernetes.io/docs). It was last checked on 2026-12-14 and is labelled for v1.37. Most commands in this file come from it, so you'll recognise them when you open it in the exam.

## Objectives
- Set up the shell in under 60s at the start of the exam, copying from the Quick Reference if you need to.
- Know which Quick Reference section holds what, so you can jump to it in under 15s.
- Generate any common manifest imperatively rather than typing YAML.
- Pull any field with jsonpath or custom-columns without trial and error.
- Never run a task in the wrong context or namespace.

## Quick Reference: section map

Open the page and use **Ctrl+F** for the anchor text, or append the `#anchor` to the URL.

| Section (`#anchor`) | Grab it for |
|---|---|
| Kubectl autocomplete (`#bash`) | the alias and completion lines at exam start |
| Kubectl context and configuration (`#kubectl-context-and-configuration`) | `use-context`, `set-context --current --namespace`, kubeconfig jsonpath |
| Creating objects (`#creating-objects`) | heredoc `apply -f - <<EOF`, multi-object YAML |
| Viewing and finding resources (`#viewing-and-finding-resources`) | `--sort-by`, `--field-selector`, jsonpath, custom-columns, events |
| Updating resources (`#updating-resources`) | `set image`, `rollout history/undo/status/restart`, `label`/`annotate` |
| Patching resources (`#patching-resources`) | merge vs json patch, `--subresource=scale` |
| Editing resources (`#editing-resources`) | `KUBE_EDITOR` |
| Scaling resources (`#scaling-resources`) | `scale --current-replicas` |
| Deleting resources (`#deleting-resources`) | `--now`, delete by label, `--all` |
| Interacting with running Pods (`#interacting-with-running-pods`) | `logs --previous`, `-c`, `exec`, `debug`, `top`, `port-forward` |
| Copying files (`#copying-files-and-directories-to-and-from-containers`) | `kubectl cp` and the tar fallback |
| Deployments and Services (`#interacting-with-deployments-and-services`) | `logs deploy/x`, `exec deploy/x` |
| Nodes and cluster (`#interacting-with-nodes-and-cluster`) | `cordon`/`drain`/`uncordon`, `taint`, the taints custom-columns view, `debug node/` |
| Formatting output (`#formatting-output`) | the `-o` table: `name`, `wide`, `jsonpath`, `custom-columns`, `go-template` |
| Verbosity (`#kubectl-output-verbosity-and-debugging`) | `--v=6` shows the API calls, `--v=8` the request bodies |

## Flashcards

In [FLASHCARDS.md → 00 Terminal Speed](FLASHCARDS.md#00-terminal-speed) (20 cards). Do them before the lab, and again before the quiz.

## Docs navigation: pages to know cold

| Need | kubernetes.io path / search term |
|---|---|
| kubectl Quick Reference | `/docs/reference/kubectl/quick-reference/` |
| kubectl command reference (every flag) | `/docs/reference/kubectl/generated/` → pick the command |
| JSONPath syntax | search "jsonpath support" |
| PV/PVC YAML | search "persistent volumes" |
| NetworkPolicy YAML | search "network policies" |
| Ingress YAML | search "ingress" |
| etcd backup | search "operating etcd" |
| kubeadm upgrade | search "upgrading kubeadm clusters" |
| RBAC | search "using rbac authorization" |
| Taints/affinity | search "taint and toleration", "assign pods nodes" |
| Gateway API | gateway-api.sigs.k8s.io → Guides → HTTP routing |

## Lab
1. Bring the cluster up by saying "let's start" ([lab/README.md](lab/README.md)).
2. On the CP node, open a clean shell with `env -i HOME=$HOME TERM=$TERM PATH=$PATH bash --norc`. Set up the aliases, completion and `~/.vimrc` from memory and time yourself; the target is under 60s. Then do it again by copying from the Quick Reference `#bash` section.
3. **Section-map drill:** have someone call out a need (e.g. "taints on all nodes", "rollback to revision 2", "copy a file out of a pod"). Find the matching Quick Reference section and copy the command in under 15s each, 10 times over.
4. **Speed drill:** generate YAML for a pod, deployment, svc, job, cronjob, cm and secret with `$do`, all in under 5 min. Write them to `~/drill/`.
5. **Output drill:** for every row of the Formatting output table, run one command against the lab cluster.

## Quiz
Target: each item under 1 min. Run the items in order.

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
11. Show every node with its taint keys and effects in columns. Find the command on the Quick Reference instead of typing it.
12. Write the image of every pod in `kube-system` (pod name + image) to `/tmp/images.txt` using custom-columns.
13. Scale `d1` to 3 replicas **only if** it currently has 2, in one command.
14. Copy `/etc/hostname` from a `d1` pod to `/tmp/d1-hostname` locally. If `kubectl cp` fails, use the fallback.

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
k get nodes -o='custom-columns=NodeName:.metadata.name,TaintKey:.spec.taints[*].key,TaintValue:.spec.taints[*].value,TaintEffect:.spec.taints[*].effect'   # 11
k get po -n kube-system -o custom-columns='NAME:.metadata.name,IMAGE:.spec.containers[*].image' > /tmp/images.txt   # 12
k scale --current-replicas=2 --replicas=3 deploy/d1 -n q0                      # 13
k cp q0/$(k get po -n q0 -l app=d1 -o jsonpath='{.items[0].metadata.name}'):/etc/hostname /tmp/d1-hostname \
  || k exec -n q0 deploy/d1 -- cat /etc/hostname > /tmp/d1-hostname            # 14
```
</details>

## Done criteria
- [ ] Shell setup typed from memory in under 60s
- [ ] Any Quick Reference section found in under 15s
- [ ] Quiz 12/14 or better, each item under 1 min
- [ ] Score logged in [progress.md](progress.md)
