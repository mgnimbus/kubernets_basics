# Challenge gate · 00 Terminal Speed

> **Sealed.** Open this only when you're ready to sit the gate. Don't open the key ([00-challenge-key.md](00-challenge-key.md)) until the time is up.

**Rules**
- **20 min** for everything. When the timer rings, stop: unfinished items score 0.
- Allowed: kubernetes.io/docs (including the kubectl Quick Reference) only. No notes, no course files, no flashcards.
- Pass: **9/10**. 1 point per item, and an item counts only if its **Verify** command shows the result.
- Earlier-topic items: none, because 00 is the first topic (the usual ~20% share starts at 01).
- Work on the control-plane node `cp`, in namespace `c00`.

**Setup** (before the timer; run the scripts, don't read them):
```bash
scp -i ~/.ssh/linux101.pem cka/challenge/00-setup.sh cka/challenge/00-reset.sh ubuntu@<cp-ip>:   # from WSL
bash 00-setup.sh                      # on cp
bash --rcfile ~/.c00rc -i             # the challenge shell: do every item in it
```
Start the timer once the challenge shell is open.

---

**1.** The routine on this host is broken in **three separate ways**. Find and fix all three without leaving the challenge shell.
Verify: `k get no` lists 3 nodes, `k get po -n c00 i` + Tab completes to `imm`, and `k run t --image=nginx $do | head -1` prints `apiVersion: v1`.

**2.** Write every node's name and its InternalIP to `/tmp/c00/nodes.txt`, one node per line, as `<name> <ip>`.
Verify: `cat /tmp/c00/nodes.txt` shows 3 lines.

**3.** Across all namespaces, list only **Running** pods as two columns, `NAMESPACE` and `NAME`, sorted by restart count. Write the result to `/tmp/c00/running.txt`.
Verify: `head -3 /tmp/c00/running.txt` shows the two headers and no `Pending` or `Completed` pods.

**4.** Pod `duo` in `c00` has two containers. Find the second container's name without describing the pod, and save that container's logs to `/tmp/c00/second.log`.
Verify: `cat /tmp/c00/second.log` contains `hello-from-the-second-container`.

**5.** Find the API path kubectl requests when it lists ConfigMaps in `c00`, and write the path (no scheme or host) to `/tmp/c00/api.txt`.
Verify: `cat /tmp/c00/api.txt`.

**6.** Write the two allowed values of a Deployment's `spec.strategy.type` to `/tmp/c00/strategy.txt`, one per line, using only kubectl to find them.
Verify: `cat /tmp/c00/strategy.txt`.

**7.** Within **90 seconds**, write two lines to `/tmp/c00/docs.txt`:
- the kubernetes.io docs path of the page on backing up etcd;
- the kubectl Quick Reference `#anchor` of the section that shows taints per node as columns.

Verify: `cat /tmp/c00/docs.txt`.

**8.** Create CronJob `tick` in `c00` that runs `date` in `busybox:1.36` every 10 minutes. Generate it rather than typing it, and keep the file at `/tmp/c00/tick.yaml`.
Verify: `k get cj tick -n c00 -o jsonpath='{.spec.schedule}'` prints `*/10 * * * *`.

**9.** *(State-changing.)* Pod `imm` in `c00` must get the env var `MODE=gate` on its container. Keep its name, image and labels.
Verify: `k get po imm -n c00 -o jsonpath='{.spec.containers[0].env[0].name}={.spec.containers[0].env[0].value}'` prints `MODE=gate`, and `k get po imm -n c00 -L app` still shows `imm`.

**10.** *(State-changing.)* Deployment `web` in `c00` has 4 replicas. Set it to 2 with **`k patch`** through the scale subresource. `k scale` and `k edit` don't count.
Verify: `k get deploy web -n c00 -o jsonpath='{.spec.replicas}'` prints `2`.

---

**Stop.** Write down the time taken, then grade with the key.

**Cleanup** (on cp):
```bash
exit                 # leave the challenge shell
bash 00-reset.sh
```

**Score:** ___/10 in ___ min → log it in `cka/progress.md` (challenge log). Below 9: work on the missed items, then ask a writing session for `00-challenge-b.md`. Never retake these questions.
