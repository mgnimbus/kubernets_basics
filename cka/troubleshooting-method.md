# Troubleshooting method

Back to: [Progress](progress.md) · [01 Pod status and events](01-architecture-core-objects.md#pod-status-and-events) · [Exam playbook](exam-playbook.md)

Troubleshooting is 30% of the exam. Under time pressure it's easy to guess and edit. This ladder gives you a fixed order instead: start at the symptom and work outward, one layer at a time, reading before changing anything.

**Lab-verified:** not yet (offline checks: `bash -n`, links, 2026-12-22).

## The loop

1. **Symptom.** Say it in one sentence, with the namespace and the object.
2. **Evidence.** Climb the ladder with read-only commands. Stop at the first rung that shows something wrong.
3. **One hypothesis.** "X is wrong, because the evidence says Y."
4. **Test** it with one more read-only command, if you can.
5. **Smallest fix.** Change one thing. Don't delete and rebuild what you haven't understood.
6. **Verify the way a user would:** a request, a log line, `READY`. If the symptom is still there, go back to step 2. There may be a second fault.

## Where to start

| Symptom | Start at rung |
|---|---|
| a pod isn't `Running`, isn't `READY`, or restarts | 1 |
| a Deployment has too few pods, and no pod looks broken | 4 |
| a node is `NotReady`, or only the pods on one node fail | 5 |
| new pods stay `Pending` with no events; scaling does nothing | 6 |
| every `k` command fails | 7 |

## The ladder

Set the names once: `NS=app POD=web`.

| Rung | Command | Fails when | Go to |
|---|---|---|---|
| 1 · Pod status | `k get po -n "$NS" -o wide` | not `Running`, `READY` below the total, `RESTARTS` climbing | never started → 2; started and died → 3; no pod at all → 4 |
| 2 · Events | `k describe po "$POD" -n "$NS"` | a `Warning` under Events | fix what it names; no events at all → 6; node or network errors → 5 |
| 3 · Logs | `k logs "$POD" -n "$NS" --previous` | an error, or empty logs | the app's config, command or args; exit code 137 → limits or liveness probe |
| 4 · Owner | `k describe rs -n "$NS"` and `k describe deploy -n "$NS"` | `FailedCreate`, or no ReplicaSet | quota, LimitRange, ServiceAccount; no ReplicaSet or no new events → 6 |
| 5 · Node | `k describe no <node>`, then on it `systemctl status kubelet` and `sudo journalctl -u kubelet -n 50` | `NotReady`, pressure conditions, taints, kubelet not `active` | kubelet config, containerd, CNI; a healthy node → 6 |
| 6 · Control plane | `k get po -n kube-system`, then on cp `ls /etc/kubernetes/manifests/` and `sudo crictl ps -a` | a component missing, `Exited` or restarting | `sudo crictl logs <id>`, then its manifest; `k` doesn't work → 7 |
| 7 · apiserver and etcd | on cp: `k get --raw='/readyz?verbose'`, `sudo crictl ps -a --name 'kube-apiserver\|etcd'` | connection refused, a `[-]` line, an exited container | etcd first, then the apiserver: `sudo crictl logs <id>`, flags and paths in the manifest |

Rungs 1–4 need only kubectl. From rung 5 on you need a shell on the node.

Later topics add layers: Services and DNS (05), network policies (07), storage (08), RBAC (09), and the full node and control-plane cases (14, 15).

## What each rung usually shows

| Rung | Evidence | Usual cause | Learned in |
|---|---|---|---|
| 2 | `FailedScheduling … Insufficient cpu` | requests too high | [02 Resources](02-app-config.md#resources-and-qos) |
| 2 | `ErrImagePull`, `ImagePullBackOff` | tag, or registry login | [01 Pod](01-architecture-core-objects.md#pod), [02 Secret](02-app-config.md#secret) |
| 2 | `CreateContainerConfigError`, `FailedMount` | missing ConfigMap, Secret or key | [02 ConfigMap](02-app-config.md#configmap) |
| 2 | `Liveness probe failed`, `Readiness probe failed` | wrong port or path | [02 Probes](02-app-config.md#probes) |
| 3 | exit code 0 with restarts | no long-running command | [02 Command and args](02-app-config.md#command-and-args) |
| 3 | `OOMKilled`, 137 | memory limit too low | [02 Resources](02-app-config.md#resources-and-qos) |
| 4 | `exceeded quota`, `must specify …` | quota without defaults | [02 Quota](02-app-config.md#limitrange-and-resourcequota) |
| 6 | no scheduler or controller-manager pod | manifest moved or broken | [01 Static pods](01-architecture-core-objects.md#static-pods) |

## Practise with random faults

The drill scripts break the lab at random and grade your repair. Use them as a 10-minute warm-up from topic 03 on.

> ⚠️ **Not run on the lab yet** (tested offline against stubbed commands only, 2026-12-22). The first time, inject one fault, check that `check.sh` fails before your fix and passes after it, and run `reset.sh` twice.

Don't open the files in `cka/lab/drills/`: they contain the answers. Copy them to `cp` and run them there:

```bash
# from the repo root on your laptop; CP_IP = the lab's cp address
scp -i ~/.ssh/linux101.pem -r cka/lab/drills "ubuntu@$CP_IP:"
ssh -i ~/.ssh/linux101.pem "ubuntu@$CP_IP"
# on cp
drills/inject.sh --i-am-on-a-disposable-lab --topics 01,02 --random 3   # prints the healthy state, not the faults
drills/check.sh                                                         # PASS or FAIL per fault, by number
drills/reset.sh                                                         # undoes everything
```

The scripts refuse to run anywhere but this lab: host `cp`, set up by `cka/lab`, with exactly the nodes `cp`, `w1` and `w2`.

## Traps

- ⚠️ Fixing a pod that has an owner. The change is lost at the next rollout: fix the Deployment.
- ⚠️ Stopping at the first fault. Exam tasks can have two or three, so verify the outcome, not your edit.
- Reading logs of a container that never started. There are none; read the events.
- Changing several things at once. When it works, you don't know why, and you may have broken something else.
- Working on the wrong host or in the wrong namespace. Check both before rung 1.
