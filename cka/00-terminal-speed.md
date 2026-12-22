# 00 · Terminal Speed

Back to: [Progress](progress.md) · [Flashcards](FLASHCARDS.md#00-terminal-speed) · [Vim basics](vim-basics.md)

The exam has 15–20 tasks in 120 min. Every 30s you save on typing is time you can spend verifying.

> **Exam environment** (LF "Important Instructions: CKA and CKAD", checked 2026-12-14):
> - The exam is a remote desktop with a bash terminal. Each task tells you to `ssh <host>`; you do the task there, then `exit` back to `base`. Nested ssh isn't supported.
> - On every task host, `k` and bash completion are preconfigured, along with `yq`, `curl`, `wget` and `man`. Exports and vimrc changes don't carry over between hosts.
> - `sudo -i` gives you root on any host.
> - The editors aren't listed, but the instructions describe vi's insert mode, so **learn basic vim**: see [vim-basics.md](vim-basics.md), written for VS Code users.

**Your main in-exam reference:** the [kubectl Quick Reference](https://kubernetes.io/docs/reference/kubectl/quick-reference/), which is allowed during the exam (kubernetes.io/docs). It was last checked on 2026-12-14 and is labelled for v1.37. Most commands in this file come from it, so you'll recognise them when you open it in the exam.

**Lab-verified:** the per-host routine and the completion examples were run on the lab cp node (v1.37, 2026-12-14). Other blocks: offline checks only (yq parse, `bash -n`); note anything that differs when you run them.

**Setup:** the examples use namespace `app`: run `k create ns app` once per lab.

## Objectives
- Run the per-host routine (verify, fix, export) in under 30s on every host.
- Know which Quick Reference section holds what, so you can jump to it in under 15s.
- Generate any common manifest imperatively rather than typing YAML.
- Pull any field with jsonpath or custom-columns without trial and error.
- Never run a task in the wrong context or namespace.

## Flashcards

In [FLASHCARDS.md → 00 Terminal Speed](FLASHCARDS.md#00-terminal-speed) (15 cards): the task loop, then one per section below, in this order. Skim them daily while you're on 00 and 01.

## Mental model: one task

| Step | Do | Section |
|---|---|---|
| 1 | `ssh <host>` from the task text; switch context if the task says so | [Contexts](#contexts-and-namespaces) |
| 2 | verify `k` + completion, fix what's missing, export `$do`/`$now` | [Per-host routine](#every-shell-the-per-host-routine) |
| 3 | generate YAML (`$do`), edit, apply | [Generators](#generators-do-instead-of-typing-yaml) |
| 4 | verify the result with `get`/`describe`/jsonpath/`curl` | [Reading output](#reading-output-jsonpath-and-custom-columns) |
| 5 | `exit` back to `base`; nothing you exported follows you | [Per-host routine](#5--before-you-exit) |

## Every shell: the per-host routine

- Do this **every time you `ssh <host>`** for a task, in the exam and in the lab.
- The lab nodes are set up like the exam hosts: `k` and completion are preloaded for every interactive bash (root too), and `yq`, `curl`, `wget` and `man` are installed. Nothing else is preloaded.
- Verify first, then fix only what's missing. Exports and `~/.vimrc` stay on this host.
- ⚠️ Workers have no kubeconfig, so `k get no` failing there is normal (as on some exam hosts).

### 1 · Verify what's preconfigured (10s)

```bash
hostname                       # the host the task told you to ssh into?
type k                         # expect: k is aliased to `kubectl'
complete -p k                  # expect: complete -o default -F __start_kubectl k
k get no                       # cluster reachable from this host?
```

Typing `k get po -n kube-s` and pressing **Tab** should complete it to `kube-system`, which proves completion works. Bash completion is **Tab-only**: it never suggests anything as you type.

### 2 · Fix only what's missing

| Check failed | Run |
|---|---|
| `type k` says "not found" | `alias k=kubectl` |
| `complete -p k` says "no completion specification" | `source <(kubectl completion bash); complete -o default -F __start_kubectl k` |
| `kubectl` itself errors with "connection refused" or no config | read the task: you may need `sudo -i` or a specific `--kubeconfig` |

### 3 · Export your shortcuts (one line, every host)

```bash
export do="--dry-run=client -o yaml" now="--force --grace-period 0"
echo $do $now                                  # both printed?
k run t --image=nginx -n default $do | head -3 # generator works?
```

### 4 · vimrc, only if the task needs YAML editing on this host

```bash
echo 'set et ts=2 sw=2 ai nu' > ~/.vimrc
```

### 5 · Before you `exit`

Verify the task's result (`k get …`, `describe`, `curl`) on this host, then `exit` back to `base`. Your exports and vimrc stay on this host and don't follow you to the next one.

> **Lab drill:** do steps 1–4 on `cp`, `exit`, ssh to `w1`, and do them again. The target is under 30s per host.

## kubectl completion: how it works

- `kubectl completion bash` doesn't complete anything itself: it **prints a bash script** (about 440 lines in v1.37) that teaches bash how to complete kubectl.
- `source <( … )` runs that script in the *current* shell, defining `__start_kubectl` for `kubectl`. Completion is registered per command name, so the alias `k` needs its own `complete` line.
- On every Tab, the function calls `kubectl __complete …`, which asks the **API server** for live names. Names only complete on hosts with a kubeconfig (not on the lab workers, not as root).
- Tab once completes; Tab Tab lists the options. It doesn't complete field paths or container names.

```bash
source <(kubectl completion bash)          # 1 load the script into this shell
alias k=kubectl                            # 2 the alias
complete -o default -F __start_kubectl k   # 3 same function for k; -o default falls back to filenames (-f <Tab>)
```

```bash
kubectl completion bash | less             # read the script
kubectl __complete get no ""               # cp w1 w2: what Tab would offer
unalias k; complete -r k                   # lab only: break it, then restore from memory
k explain pod.spec                         # field paths don't Tab-complete: read the field list
k get po x -n app -o jsonpath='{.spec.containers[*].name}'   # container names don't either
```

### Examples (tested on the lab cp node, v1.37)

Press Tab once to complete, or Tab Tab to list the options.

| You type, then Tab | Completes or lists |
|---|---|
| `k get po -n kube-system kube-a` | `kube-apiserver-cp` |
| `k get ` | every resource type: `configmaps`, `namespaces`, `pods`, … |
| `k describe no ` / `k taint no ` | `cp  w1  w2` |
| `k logs -n kube-system ` | live pod names, e.g. `calico-node-clfmj` |
| `k create ` | `clusterrole`, `configmap`, `cronjob`, `deployment`, `ingress`, … |
| `k create secret ` | `docker-registry  generic  tls` |
| `k rollout ` | `history  pause  restart  resume  status  undo` |
| `k set ` | `env  image  resources  selector  serviceaccount  subject` |
| `k get po -o ` | `json  yaml  kyaml  name  go-template …` |
| `k run x --im` | `--image` |
| `k config use-context ` | the available contexts |

In the exam: Tab-complete pod names (random suffixes like `-7gkcq`), Tab Tab on `k create ` or `k set ` when you forget a command, and Tab-complete `-n` values to catch typos.

## Generators: `$do` instead of typing YAML

- `$do` (`--dry-run=client -o yaml`) prints the object instead of creating it. Redirect to a file, edit what the flags can't set, apply.
- `k run` makes a Pod; `k create <kind>` covers deployment, job, cronjob, cm, secret, service, role, …; `k expose` makes a Service from an existing object's labels.
- ⚠️ With `k run … -- cmd`, everything after `--` becomes **args**; add `--command` for the command.

```bash
k run web --image=nginx --port=80 -n app $do > pod.yaml
k create deploy web --image=nginx --replicas=3 -n app $do > deploy.yaml
k create job j1 --image=busybox -n app $do -- sh -c 'echo hi' > job.yaml
k create cronjob c1 --image=busybox --schedule='*/5 * * * *' -n app $do -- date > cj.yaml
k create cm app --from-literal=K=V --from-file=app.conf -n app $do > cm.yaml
k create secret generic db --from-literal=PASS=x -n app $do > secret.yaml
vim deploy.yaml                                   # edit what the flags can't set
k apply -f deploy.yaml
k expose deploy web --port=80 --target-port=8080 --type=NodePort -n app $do > svc.yaml   # expose reads the live deploy
```

## Apply from stdin (heredoc)

- `k apply -f -` reads the manifest from stdin, so a heredoc creates an object without a file.
- Several objects can go in one heredoc, separated by `---`.
- Saving to a file is usually better in the exam: you can fix it and re-apply.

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

## Contexts and namespaces

- ⚠️ Every task header names a context. Working in the wrong context or namespace silently costs the whole task.
- Switch the context at the start of every task; pass `-n <ns>` on every command (preferred over changing the default namespace).
- Tab-complete `-n` values to catch typos.

```bash
k config use-context "$CTX"                      # CTX = the context from the task header, every task
k config current-context
k config set-context --current --namespace="$NS" # or pass -n "$NS" on every command (preferred)
k config get-contexts
```

## Reading output: jsonpath and custom-columns

- jsonpath pulls exact fields: one value, a `range` loop, a `?()` filter. Escape dots inside key names (`ca\.crt`).
- custom-columns builds a table of chosen fields; `[*]` joins list values with commas.
- Find a field path with `k explain`, not by guessing.

```bash
k get po x -n app -o jsonpath='{.status.podIP}'
k get no -o jsonpath='{range .items[*]}{.metadata.name}{"\n"}{end}'                 # one per line
k get no -o name                                                                    # node/cp node/w1 …
k get no -o jsonpath='{.items[*].status.addresses[?(@.type=="InternalIP")].address}'
k get cm myconfig -n app -o jsonpath='{.data.ca\.crt}'                              # escape dots in key names
k get secret s -n app -o jsonpath='{.data.PASS}' | base64 -d                        # decode one secret key
k get secret s -n app -o go-template='{{range $k,$v := .data}}{{$k}}={{$v|base64decode}}{{"\n"}}{{end}}'   # all keys
k get po -A -o custom-columns='NS:.metadata.namespace,NAME:.metadata.name,IMAGE:.spec.containers[*].image'
k get no -o custom-columns='NODE:.metadata.name,KEY:.spec.taints[*].key,EFFECT:.spec.taints[*].effect'
k explain pod.spec.tolerations
k explain pod.spec --recursive | less
```

The taints view is on the Quick Reference under Nodes and cluster: copy it rather than typing it.

## Sort and filter

- `--sort-by` takes a jsonpath (no `{}` needed); `--field-selector` filters server-side on a few fields (`status.phase`, `spec.nodeName`, `metadata.name`).
- `-l`/`--selector` filters on labels, including "key absent" with `!`.

```bash
k get po -A --sort-by='.status.containerStatuses[0].restartCount'
k get pv --sort-by=.spec.capacity.storage
k get events -A --sort-by=.metadata.creationTimestamp
k get po -n app --field-selector=status.phase=Running
k get no --selector='!node-role.kubernetes.io/control-plane'     # workers only
```

## Changing live objects: set, edit, patch, scale, replace

- `k set` changes common fields in place (image, env, resources). `k edit` opens the live object in `$KUBE_EDITOR`.
- Most pod fields are immutable. A rejected `k edit` saves a copy in `/tmp/kubectl-edit-*.yaml`; `replace --force` then deletes and recreates the object.
- Patch types: strategic merge (default), `--type=merge`, `--type=json` (ops on paths). ⚠️ In a strategic-merge patch of a container list, `name` is required because it's the merge key.
- `k delete --now` uses a 1s grace period. ⚠️ `$now` (`--force --grace-period 0`) skips the kubelet: use it for stuck or terminating pods, or when you're short of time.

```bash
k set image po/x x=nginx:1.28 -n app                       # pods allow image changes in place
k edit po x -n app                                         # forbidden field → saved to /tmp/kubectl-edit-*.yaml
k replace -f /tmp/kubectl-edit-xxx.yaml --force            # delete + recreate
k edit po x -n app --subresource resize                    # resources: only via the resize subresource
k patch node w1 -p '{"spec":{"unschedulable":true}}'                                       # strategic merge (default); undo: k uncordon w1
k patch deploy web -n app --type=json -p='[{"op":"remove","path":"/spec/template/spec/containers/0/livenessProbe"}]'
k patch deploy web -n app --subresource=scale --type=merge -p '{"spec":{"replicas":2}}'
k scale --current-replicas=2 --replicas=3 deploy/web -n app                                # only if it's at 2 now
k delete po x -n app --now
k delete po x -n app $now
```

## Working in running pods: run, logs, exec, debug, cp

- A throwaway pod (`--rm -it --restart=Never`) tests Services and DNS from inside the cluster.
- `logs --previous` shows the last crashed container; `-c` picks a container; `deploy/x` and `-l` select pods for you.
- `k debug` adds an ephemeral container to a pod, or a host pod on a node with the node's filesystem at `/host`.
- ⚠️ `kubectl cp` needs `tar` in the image; fall back to `exec … cat`. For curl use `curlimages/curl`; for full tools, `nicolaka/netshoot`.

```bash
k run tmp --rm -it --restart=Never --image=busybox:1.36 -n app -- sh     # wget -qO- svc:port, nslookup svc
k logs x -n app --previous ; k logs x -n app -c sidecar
k logs deploy/web -n app ; k logs -l app=web --all-containers -n app
k exec -it x -n app -- sh
k debug my-pod -n app -it --image=busybox:1.36 --target="$CTR"           # ephemeral container; CTR = the container to attach to
k debug node/w1 -it --image=busybox:1.36                                 # host fs at /host
k cp /tmp/f ns/pod:/tmp/f                                                # into the pod
k cp ns/pod:/tmp/f /tmp/f || k exec -n ns pod -- cat /tmp/f > /tmp/f     # out of the pod, with the fallback
```

## Verbosity

- `--v=6` prints each API request URL and status code; `--v=8` adds request and response bodies.
- Use it when a command fails oddly: you see which call the apiserver rejected.

```bash
k get po -n app --v=6                  # URLs
k get po -n app --v=8                  # plus bodies
```

## Quick Reference: section map

- The [kubectl Quick Reference](https://kubernetes.io/docs/reference/kubectl/quick-reference/) is allowed in the exam. Open it and **Ctrl+F** the section name, or append the `#anchor` to the URL.
- Copy long commands (the taints view, the completion lines) from it instead of typing them.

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

## Docs navigation: pages to know cold

- Allowed: kubernetes.io/docs, kubernetes.io/blog, helm.sh/docs, gateway-api.sigs.k8s.io. You can search within them but not open external results.
- Search terms beat menu clicking; Ctrl+F on the page finds the YAML block.

| Need | kubernetes.io path / search term |
|---|---|
| kubectl Quick Reference | `/docs/reference/kubectl/quick-reference/` |
| kubectl command reference (every flag) | `/docs/reference/kubectl/generated/` → pick the command |
| JSONPath syntax | search "jsonpath support" |
| PV/PVC YAML | search "persistent volumes" |
| NetworkPolicy YAML | search "network policies" |
| Ingress YAML | search "ingress" |
| etcd backup | search "operating etcd" (→ `/docs/tasks/administer-cluster/configure-upgrade-etcd/`) |
| kubeadm upgrade | search "upgrading kubeadm clusters" |
| RBAC | search "using rbac authorization" |
| Taints/affinity | search "taint and toleration", "assign pods nodes" |
| Gateway API | gateway-api.sigs.k8s.io → Guides → HTTP routing |

## Exam keyboard and editors

- Terminal copy and paste: **Ctrl+Shift+C / Ctrl+Shift+V**. ⚠️ **Ctrl+W closes the browser tab**, so use Ctrl+Alt+W to delete a word.
- The Insert key is disabled, so use `i` in vim. Ctrl+F finds text in the docs.
- nano isn't promised: check before switching `KUBE_EDITOR` to it.

```bash
which nano && export KUBE_EDITOR=nano     # only if it's there
sudo -i                                   # root on any host
```

## Vim survival

- `vi x.yaml` → `i` → type → `Esc` → `:wq`. Quit without saving: `Esc` `:q!`. Lost? `Esc` `Esc`.
- The 10 moves (normal mode): `/text` `n` · `:42` · `gg`/`G` · `dd`/`5dd` · `yy`/`p` · `u`/`Ctrl+r` · `o` · `x` · `V`+`j`/`k` then `>`/`<`.
- `:set paste` before pasting from the docs (`:set nopaste` after). Full guide and drills: [vim-basics.md](vim-basics.md).

```vim
" ~/.vimrc, long form of: set et ts=2 sw=2 ai nu
set expandtab tabstop=2 shiftwidth=2 autoindent number
```

## Lab

1. Bring the cluster up by saying "let's start" ([lab/README.md](lab/README.md)).
   **Verify:** `ssh` to `cp` works and `k get no` → `cp`, `w1`, `w2` all `Ready`.
2. **Per-host routine.** Do [the per-host routine](#every-shell-the-per-host-routine) on `cp`, then on `w1`, and time each run. Then practise the fallback: `unalias k; complete -r k`, restore both from memory, and once more by copying from the Quick Reference `#bash` section. **Do this as the warm-up at the start of every lab session.**
   **Verify:** each host under 30s; after the restore, `type k` and `complete -p k` print the expected lines.
3. **Vim basics (about 45 min, do this before anything else if vim is new to you).** Run `vimtutor` on the CP node (lessons 1–2), then work through [vim-basics.md](vim-basics.md) and its drills.
   **Verify:** the full drill set in under 3 min.
4. **Section-map drill:** have someone call out a need (e.g. "taints on all nodes", "rollback to revision 2", "copy a file out of a pod"). Find the matching Quick Reference section and copy the command, 10 times over.
   **Verify:** each one in under 15s.
5. **Speed drill:** generate YAML for a pod, deployment, svc, job, cronjob, cm and secret with `$do`, all in under 5 min. Write them to `~/drill/`.
   **Verify:** `ls ~/drill/ | wc -l` → 7, and `k apply --dry-run=server -f ~/drill/` reports no errors (files generated with `-n app` carry `namespace: app`, so don't add `-n`). The svc needs its deployment to exist first.
6. **Output drill:** for every row of the Formatting output table, run one command against the lab cluster.
   **Verify:** each command prints the expected shape (names only, a table, a single value).

## Lab: break/fix (~10 min)

Small faults that waste minutes in the exam. Have someone inject them, or run them in a random order, and find each cause from its symptom. These sit below rung 1 of the [troubleshooting ladder](troubleshooting-method.md#the-ladder): rule out your own shell first. B1–B3 and B5 affect only the current shell; if you get lost, open a new one.

| # | Inject | Symptom |
|---|---|---|
| B1 | `unset do`, then `k run b1 --image=nginx -n app $do > b1.yaml` | the file holds `pod/b1 created` instead of YAML, and a real pod is running |
| B2 | `complete -r k` | Tab after `k get po -n kube-s` does nothing useful; `kubectl` still completes |
| B3 | `export KUBECONFIG=/tmp/nope` | `The connection to the server localhost:8080 was refused` |
| B4 | `k config set-context --current --namespace=kube-node-lease` | `k get po` says `No resources found in kube-node-lease namespace` |
| B5 | `export KUBE_EDITOR=nanoo` | `k edit` fails: `unable to launch the editor "nanoo"` |
| B6 | `printf 'apiVersion: v1\nkind: Pod\nmetadata:\n\tname: b6\n' > b6.yaml`, then `k apply -f b6.yaml` | `found character that cannot start any token` |

<details><summary>B1 fix</summary>

`$do` is empty on this host, so the command ran for real. → `k delete po b1 -n app $now`, export `$do` again, rerun → verify `head -1 b1.yaml` prints `apiVersion: v1`.
</details>

<details><summary>B2 fix</summary>

Completion is registered per command name, and the entry for `k` is gone. → `complete -o default -F __start_kubectl k` → verify with `complete -p k`.
</details>

<details><summary>B3 fix</summary>

kubectl finds no kubeconfig, so it falls back to `localhost:8080`. The same message appears on a worker, or as root. → `unset KUBECONFIG` → verify `k config current-context` prints a context and `k get no` works.
</details>

<details><summary>B4 fix</summary>

The context's default namespace changed. → `k config set-context --current --namespace=default` → verify with `k config view --minify | grep namespace`. Passing `-n` on every command avoids the problem.
</details>

<details><summary>B5 fix</summary>

The editor in `KUBE_EDITOR` doesn't exist. → `unset KUBE_EDITOR` (kubectl then uses `vi`) or set it to one that `which` finds → verify `k edit` opens.
</details>

<details><summary>B6 fix</summary>

YAML doesn't allow tabs for indentation. → in vim, `:set et` and `:retab` → verify `grep -nP '\t' b6.yaml` prints nothing. The `et` in your vimrc prevents it.
</details>

## Edge cases that cost points

- ⚠️ `$do` unset means the command creates the object. Run `echo $do` once per host.
- ⚠️ `sudo -i` starts a new shell as root: your exports are gone, and root may have no kubeconfig. Do the root part, then `exit`.
- `k … > file` overwrites the file, even when the command fails. Write to a new name if you've already edited the old one.
- `k expose` and `k set` read the live object. A YAML file you haven't applied yet doesn't count.
- `k run … -it --rm` leaves the pod behind if the connection drops. Check for it before you finish the task.
- `k delete … $now` returns before the kubelet has cleaned up. For a static pod or a stuck node it proves nothing.

## Quiz

Target: each item under 1 min. Pass mark 12/14. Run the items in order: item 1 creates ns `q0`, everything else works inside it, and the final line removes it. Open each answer only after you've tried.

**1.** Create ns `q0`. Generate pod `p1` (image `nginx:1.27`, label `tier=fe`) in `q0` as YAML into `p1.yaml`, then create the pod from that file.

<details><summary>Answer</summary>

```bash
k create ns q0
k run p1 --image=nginx:1.27 -l tier=fe -n q0 $do > p1.yaml && k apply -f p1.yaml
```
→ [Generators](#generators-do-instead-of-typing-yaml)
</details>

**2.** Create deployment `d1` with 2 replicas of `httpd` in `q0`.

<details><summary>Answer</summary>

```bash
k create deploy d1 --image=httpd --replicas=2 -n q0
```
→ [Generators](#generators-do-instead-of-typing-yaml)
</details>

**3.** Expose `d1` as a ClusterIP on port 8080 → targetPort 80.

<details><summary>Answer</summary>

```bash
k expose deploy d1 --port=8080 --target-port=80 -n q0
```
→ [Generators](#generators-do-instead-of-typing-yaml)
</details>

**4.** Print only the node names, one per line.

<details><summary>Answer</summary>

```bash
k get no -o jsonpath='{range .items[*]}{.metadata.name}{"\n"}{end}'     # or: k get no -o name
```
→ [Reading output](#reading-output-jsonpath-and-custom-columns)
</details>

**5.** Create pod `p2` (`nginx`) in `q0`, then force-delete it immediately.

<details><summary>Answer</summary>

```bash
k run p2 --image=nginx -n q0 && k delete po p2 -n q0 $now
```
→ [Changing live objects](#changing-live-objects-set-edit-patch-scale-replace)
</details>

**6.** Show the field documentation for `deployment.spec.strategy`.

<details><summary>Answer</summary>

```bash
k explain deploy.spec.strategy
```
→ [Reading output](#reading-output-jsonpath-and-custom-columns)
</details>

**7.** Change pod `p1`'s image. Then try changing its `resources` with `k edit`. What happens?

<details><summary>Answer</summary>

```bash
k set image po/p1 p1=nginx:1.28 -n q0      # works: pods allow image changes in place
```
A normal edit of `resources` is rejected: only the resize subresource may change them (`k edit po p1 -n q0 --subresource resize`). Other forbidden fields → `replace --force`. → [Changing live objects](#changing-live-objects-set-edit-patch-scale-replace)
</details>

**8.** Test the `d1` Service from a throwaway pod and print the HTML.

<details><summary>Answer</summary>

```bash
k run tmp --rm -it --restart=Never --image=busybox:1.36 -n q0 -- wget -qO- d1:8080
```
→ [Working in running pods](#working-in-running-pods-run-logs-exec-debug-cp)
</details>

**9.** List all pods in all namespaces, sorted by restart count.

<details><summary>Answer</summary>

```bash
k get po -A --sort-by='.status.containerStatuses[0].restartCount'
```
→ [Sort and filter](#sort-and-filter)
</details>

**10.** What's the kubernetes.io page for an etcd snapshot?

<details><summary>Answer</summary>

"Operating etcd clusters for Kubernetes" → `/docs/tasks/administer-cluster/configure-upgrade-etcd/`. → [Docs navigation](#docs-navigation-pages-to-know-cold)
</details>

**11.** Show every node with its taint keys and effects in columns. Find the command on the Quick Reference instead of typing it.

<details><summary>Answer</summary>

```bash
k get nodes -o='custom-columns=NodeName:.metadata.name,TaintKey:.spec.taints[*].key,TaintValue:.spec.taints[*].value,TaintEffect:.spec.taints[*].effect'
```
→ [Quick Reference](#quick-reference-section-map)
</details>

**12.** Write the image of every pod in `kube-system` (pod name + image) to `/tmp/images.txt` using custom-columns.

<details><summary>Answer</summary>

```bash
k get po -n kube-system -o custom-columns='NAME:.metadata.name,IMAGE:.spec.containers[*].image' > /tmp/images.txt
```
→ [Reading output](#reading-output-jsonpath-and-custom-columns)
</details>

**13.** Scale `d1` to 3 replicas **only if** it currently has 2, in one command.

<details><summary>Answer</summary>

```bash
k scale --current-replicas=2 --replicas=3 deploy/d1 -n q0
```
→ [Changing live objects](#changing-live-objects-set-edit-patch-scale-replace)
</details>

**14.** Copy `/etc/hostname` from a `d1` pod to `/tmp/d1-hostname` locally. If `kubectl cp` fails, use the fallback.

<details><summary>Answer</summary>

```bash
k cp q0/$(k get po -n q0 -l app=d1 -o jsonpath='{.items[0].metadata.name}'):/etc/hostname /tmp/d1-hostname \
  || k exec -n q0 deploy/d1 -- cat /etc/hostname > /tmp/d1-hostname
```
→ [Working in running pods](#working-in-running-pods-run-logs-exec-debug-cp)
</details>

**Final cleanup:** `k delete ns q0`

### Score → action

| Score | Do this |
|---|---|
| 12–14 | Log it in [progress.md](progress.md), then sit the challenge gate (`cka/challenge/00-challenge.md`) before the next topic |
| 10–11 | Reread the section linked in each missed answer, then redo the missed items cold and timed. Take the gate once all of them pass |
| below 10 | Redo the [lab](#lab) and the [break/fix](#lab-breakfix-10-min), then the whole quiz |

**Next: the challenge gate.** After passing this quiz, sit `cka/challenge/00-challenge.md` before starting 01. It is sealed: don't open it until you sit it. It's 20 min, kubernetes.io docs only, and the pass mark is 90%. Setup instructions are at the top of the file.

## Done criteria
- [ ] Per-host routine in under 30s, including restoring the alias and completion from memory
- [ ] [vim-basics.md](vim-basics.md) drills in under 3 min, no arrow-key hunting
- [ ] Any Quick Reference section found in under 15s
- [ ] Quiz 12/14 or better, each item under 1 min
- [ ] Challenge gate passed (`cka/challenge/00-challenge.md`, ≥ 90%)
- [ ] Scores logged in [progress.md](progress.md)
