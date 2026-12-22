# Challenge gate · 01: Architecture & core objects

> **Sealed.** Open this file only when you're ready to sit the gate. Don't open the key ([01-challenge-key.md](01-challenge-key.md)) until the time is up.

**Rules**
- Time limit: **30 min** for everything. Start a timer. When it rings, stop: unfinished items score 0.
- Allowed: kubernetes.io/docs, kubernetes.io/blog, helm.sh/docs and gateway-api.sigs.k8s.io. No notes, course files or flashcards.
- Pass: **18/20 (90%)**. An item counts only if its **Verify** command proves it.
- 4 of 20 points come from topic 00, tagged (00).
- Item 1 affects the whole cluster, so do it first. The rest can be done in any order; item 9 changes a node.

> ⚠️ **The gate's scripts haven't run on the lab yet** (tested offline against stubbed commands only, 2026-12-22). If setup fails, or a verify command can't pass, don't count that item: run the reset script and tell a writing session.

**Setup** (before the timer, from the repo root on your laptop; run the scripts, don't read them):

```bash
CP="$CP_IP"                                # CP_IP = the lab's cp address
scp -i ~/.ssh/linux101.pem cka/challenge/01-{faults,setup,reset}.sh "ubuntu@$CP:"
ssh -i ~/.ssh/linux101.pem "ubuntu@$CP"
bash 01-setup.sh --i-am-on-a-disposable-lab    # on cp; takes 1-4 min
```

Work on `cp` as `ubuntu`, except where a task names another host. Files go in `~/gate1/`.

---

**1.** (3 pt, 5 min) Deployment `idle` in namespace `gate1` was created a moment ago and shows `0/2`. New Deployments in every namespace have the same problem. Repair the cluster. Don't change or recreate `idle`.
Verify: `k get deploy idle -n gate1` → `2/2`

**2.** (4 pt, 6 min) **Stacked faults.** Nobody can reach `http://shop` in namespace `gate1`. The Deployment `shop` must run 3 replicas of `nginx:1.27`, reachable through the Service `shop` on port 80. There are 3 separate causes. Find and fix all of them; keep both object names.
Verify: `k run t1 --rm -it --restart=Never --image=busybox:1.36 -n gate1 -- wget -qO- -T 5 shop` → the nginx page, and `k get deploy shop -n gate1` → `READY 3/3`, `UP-TO-DATE 3`

**3.** (3 pt, 4 min) `~/gate1/report.yaml` can't be applied. Correct the file so it can. Its name, namespace, replicas, image and **selector** must stay as they are.
Verify: `k apply -f ~/gate1/report.yaml` succeeds, `k get deploy report -n gate1` → `2/2`, and `k get deploy report -n gate1 -o jsonpath='{.spec.selector.matchLabels}'` → `{"app":"report","track":"stable"}`

**4.** (2 pt, 2 min) One pod of Deployment `pay` in `gate1` must be kept for debugging. Take exactly one running pod out of the Deployment, without restarting it and without changing `pay`. `pay` must be back at 3 replicas. Write the pod's name to `~/gate1/quarantined.txt`.
Verify: `k get po "$(cat ~/gate1/quarantined.txt)" -n gate1 -o jsonpath='{.status.phase} {.metadata.ownerReferences}'` → `Running` and nothing after it, and `k get deploy pay -n gate1` → `3/3`

**5.** (1 pt, 2 min) Deployment `cart` should be in namespace `gate1`, but somebody created it somewhere else. Move it, with its labels, image and environment unchanged. Leave nothing behind.
Verify: `k get deploy -A | grep cart` → one line, in `gate1`, `1/1`, and `k exec deploy/cart -n gate1 -- printenv CURRENCY` → `INR`

**6.** (1 pt, 1 min) Write the names of all **cluster-scoped** resources in the API group `rbac.authorization.k8s.io` to `~/gate1/kinds.txt`, one per line.
Verify: `cat ~/gate1/kinds.txt` → 2 lines, and neither is namespaced

**7.** (2 pt, 3 min) (00) Write a table to `~/gate1/nodes.txt` with exactly two columns, `NODE` and `RUNTIME`: every node's name and its container runtime version. Include the header line.
Verify: `cat ~/gate1/nodes.txt` → a header and 3 lines, each with `containerd://…`

**8.** (2 pt, 2 min) (00) Write a manifest to `~/gate1/tidy.yaml` for a CronJob `tidy` in `gate1`: image `busybox:1.36`, running `sh -c "date; echo tidy"` every 30 minutes, and never more than one job at a time (`concurrencyPolicy: Forbid`). Don't create it in the cluster.
Verify: `k apply --dry-run=server -f ~/gate1/tidy.yaml` → no errors, `grep -c Forbid ~/gate1/tidy.yaml` → `1`, and `k get cj -n gate1` → `No resources found`

**9.** (2 pt, 5 min) (Changes a node.) Run a **static pod** `probe` on node `w1`, in namespace `default`, with the label `role=probe`, image `busybox:1.36` and **command** `sleep 1d`. You reach `w1` from your laptop, as you reached `cp`.
Verify, on `cp`: `k get po probe-w1 -n default --show-labels` → `Running`, `role=probe`, and `k get po probe-w1 -n default -o jsonpath='{.spec.containers[0].command}'` → `["sleep","1d"]`
Cleanup, on `w1`, after grading: `sudo rm /etc/kubernetes/manifests/probe.yaml`

---

**Stop.** Write down the time taken, then grade with the key.

**Cleanup** (on `cp`, after the item 9 cleanup):

```bash
bash 01-reset.sh
rm 01-faults.sh 01-setup.sh 01-reset.sh
```

**Score:** ___/20 in ___ min → log it in [progress.md](../progress.md) (challenge log). Below 18: work on the missed items, then ask for a variant (`-b`). Never retake these questions.
