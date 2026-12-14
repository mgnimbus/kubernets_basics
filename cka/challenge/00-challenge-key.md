# Challenge key · 00 Terminal Speed

> Open only after the time is up. Grade strictly: an item scores only if its verify output matches. Lines marked `# untested combo` join commands from topic 00 in a way that wasn't run on the lab. If one misbehaves, note it as a skill note in "let's end".

## 1. Three faults in the shell

| Fault | Evidence that reveals it | Fix |
|---|---|---|
| `k` is aliased with `--request-timeout=1ms`, so every call times out | `type k` shows `kubectl --request-timeout=1ms` | `alias k=kubectl` |
| Completion for `k` points at a function that doesn't exist | `complete -p k` shows `-F _c00_nothing` | `source <(kubectl completion bash); complete -o default -F __start_kubectl k` |
| `$do` asks for JSON | `echo $do` shows `-o json` | `export do="--dry-run=client -o yaml"` |

Why: this is per-host routine step 1 (verify before you trust anything). The aim is to fix only what's broken.

## 2. Node names and InternalIPs

```bash
k get no -o jsonpath='{range .items[*]}{.metadata.name}{" "}{.status.addresses[?(@.type=="InternalIP")].address}{"\n"}{end}' > /tmp/c00/nodes.txt   # untested combo
cat /tmp/c00/nodes.txt      # expected: cp 10.x.x.x / w1 … / w2 …
```
Common miss: printing all names, then all IPs, using `.items[*]` without `range`.

## 3. Running pods, sorted by restarts

```bash
k get po -A --field-selector=status.phase=Running --sort-by='.status.containerStatuses[0].restartCount' \
  -o custom-columns='NAMESPACE:.metadata.namespace,NAME:.metadata.name' > /tmp/c00/running.txt   # untested combo
```
Common miss: `-o name` drops the namespace.

## 4. Second container's logs

```bash
k get po duo -n c00 -o jsonpath='{.spec.containers[*].name}'      # main tail-q7
k logs duo -c tail-q7 -n c00 > /tmp/c00/second.log
```
Why: completion doesn't complete container names, so jsonpath is the fast way.

## 5. API path

```bash
k get cm -n c00 --v=6 2>&1 | grep -o '/api/v1/namespaces/c00/configmaps[^ ]*'   # untested combo
echo /api/v1/namespaces/c00/configmaps > /tmp/c00/api.txt
```
Expected: `/api/v1/namespaces/c00/configmaps`. A `?limit=500` query suffix is also accepted.

## 6. Strategy types

```bash
k explain deploy.spec.strategy.type
printf 'RollingUpdate\nRecreate\n' > /tmp/c00/strategy.txt
```
Expected: `RollingUpdate` and `Recreate`, in either order.

## 7. Docs lookups

```text
/docs/tasks/administer-cluster/configure-upgrade-etcd/
#interacting-with-nodes-and-cluster
```
Fail if either line is wrong or it took more than 90s.

## 8. CronJob from a generator

```bash
k create cronjob tick --image=busybox:1.36 --schedule='*/10 * * * *' -n c00 $do -- date > /tmp/c00/tick.yaml
k apply -f /tmp/c00/tick.yaml
```
Common miss: running it in `default` (no `-n`), or typing the YAML by hand.

## 9. Env var on a running pod

```bash
k edit po imm -n c00              # add env: [{name: MODE, value: gate}]; save fails, copy goes to /tmp/kubectl-edit-*.yaml
k replace -f /tmp/kubectl-edit-*.yaml --force
```
Why: a pod's `env` can't change in place; `replace --force` deletes and recreates it. Also accepted: `k get po imm -n c00 -o yaml > imm.yaml`, edit, then `k replace --force -f imm.yaml`.

## 10. Patch through the scale subresource

```bash
k patch deploy web -n c00 --subresource=scale --type=merge -p '{"spec":{"replicas":2}}'
```
