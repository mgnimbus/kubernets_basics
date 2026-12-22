# Challenge gate · 02: App config

> **Sealed.** Open this file only when you're ready to sit the gate. Don't open the key ([02-challenge-key.md](02-challenge-key.md)) until the time is up.

**Rules**
- Time limit: **35 min** for everything. Start a timer. When it rings, stop: unfinished items score 0.
- Allowed: kubernetes.io/docs, kubernetes.io/blog, helm.sh/docs and gateway-api.sigs.k8s.io. No notes, course files or flashcards.
- Pass: **18/20 (90%)**. An item counts only if its **Verify** command proves it.
- 4 of 20 points come from topics 00 and 01, tagged.
- Any order works. Everything happens in namespaces `gate2` and `gate2-q`.

> ⚠️ **The gate's scripts haven't run on the lab yet** (tested offline against stubbed commands only, 2026-12-22). If setup fails, or a verify command can't pass, don't count that item: run the reset script and tell a writing session.

**Setup** (before the timer, from the repo root on your laptop; run the scripts, don't read them):

```bash
CP="$CP_IP"                                # CP_IP = the lab's cp address
scp -i ~/.ssh/linux101.pem cka/challenge/02-{faults,setup,reset}.sh "ubuntu@$CP:"
ssh -i ~/.ssh/linux101.pem "ubuntu@$CP"
bash 02-setup.sh --i-am-on-a-disposable-lab    # on cp; takes 1-4 min
```

Work on `cp` as `ubuntu`. Files go in `~/gate2/`.

---

**1.** (4 pt, 7 min) **Stacked faults.** Deployment `api` in `gate2` doesn't work. It must run 2 stable replicas, take `LOG_LEVEL` from ConfigMap `api-cfg`, mount Secret `api-cred` at `/etc/cred`, and keep a liveness probe on the port nginx listens on. There are 3 separate causes. Change only the Deployment.
Verify: `k get po -n gate2 -l app=api` → 2 pods `1/1` with 0 restarts **after at least one minute**, `k exec deploy/api -n gate2 -- sh -c 'echo $LOG_LEVEL; cat /etc/cred/token'` → `warn` and `7c1f`, and `k get deploy api -n gate2 -o jsonpath='{.spec.template.spec.containers[0].livenessProbe.tcpSocket.port}{.spec.template.spec.containers[0].livenessProbe.httpGet.port}'` → `80`

**2.** (3 pt, 5 min) Deployment `batch` in `gate2-q` wants 4 replicas and has none. Make all 4 run. Don't change the quota, and don't add resources to the Deployment. Every container in this namespace that says nothing about memory must get a request of `64Mi` and a limit of `128Mi`.
Verify: `k get deploy batch -n gate2-q` → `4/4`, and `k get po -n gate2-q -l app=batch -o jsonpath='{.items[0].spec.containers[0].resources}'` → request `64Mi`, limit `128Mi`

**3.** (2 pt, 5 min) Create Secret `pg` in `gate2` with the key `PASS` = `s3cret!42` and the key `ca.crt` from the file `~/gate2/ca.crt`. Create pod `pg-client` (image `busybox:1.36`, stays running) that gets the password as the variable `PGPASSWORD`. Mount **only** `ca.crt`, at `/etc/pg`, readable by its owner only.
Verify: `k exec pg-client -n gate2 -- sh -c 'echo $PGPASSWORD; ls /etc/pg; ls -lL /etc/pg'` → `s3cret!42`, only `ca.crt`, mode `-r--------`

**4.** (3 pt, 6 min) Create pod `intake` in `gate2`, all containers from `busybox:1.36`, sharing one volume at `/data`:
- `prep` runs once and first, and writes the word `ready` to `/data/state`;
- `tailer` starts before the main container, keeps running beside it, and prints `/data/app.log` to its own output;
- `app`, the main container, appends the content of `/data/state` to `/data/app.log` every 5 seconds.

Verify: `k get po intake -n gate2` → `2/2 Running`, `k logs intake -c tailer -n gate2 --tail=2` → `ready` twice, and `k get po intake -n gate2 -o jsonpath='{.spec.containers[*].name}'` → `app` only

**5.** (2 pt, 4 min) Deployment `site` in `gate2` serves pages from ConfigMap `banner`. Change the content of `index.html` from `v1` to `v2`, and make every pod serve it. The ConfigMap's name and its other key must stay the same, and so must the way `site` mounts it.
Verify: `for p in $(k get po -n gate2 -l app=site -o name); do k exec -n gate2 $p -- curl -s localhost localhost/footer.html; done` → `v2` and `internal use only`, for both pods

**6.** (2 pt, 3 min) The pod of Deployment `calc` in `gate2` must be the last to be evicted when its node runs short of memory. Give each of its containers `100m` CPU and `64Mi` memory.
Verify: `k get po -n gate2 -l app=calc -o jsonpath='{.items[*].status.qosClass}'` → `Guaranteed`

**7.** (2 pt, 3 min) (01) An update of Deployment `old-web` in `gate2` never finished, although it shows `READY 2/2`. Write the image it was trying to run to `~/gate2/bad-image.txt`, then return the Deployment to the version that's serving.
Verify: `cat ~/gate2/bad-image.txt` → an image name that isn't `nginx:1.27`, `k get deploy old-web -n gate2` → `READY 2/2`, `UP-TO-DATE 2`, and `k get po -n gate2 -l app=old-web` → exactly 2 pods

**8.** (2 pt, 2 min) (00) Write a table to `~/gate2/limits.txt` with the columns `POD` and `MEM`: every pod in `gate2` and the memory limits of its containers.
Verify: `head -1 ~/gate2/limits.txt` → `POD` and `MEM`, and the file has one line per pod plus the header

---

**Stop.** Write down the time taken, then grade with the key.

**Cleanup** (on `cp`):

```bash
bash 02-reset.sh
rm 02-faults.sh 02-setup.sh 02-reset.sh
```

**Score:** ___/20 in ___ min → log it in [progress.md](../progress.md) (challenge log). Below 18: work on the missed items, then ask for a variant (`-b`). Never retake these questions.
