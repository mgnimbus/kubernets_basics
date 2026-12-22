# CKA Progress

Exam facts (verified 2026-12-14, LF/CNCF pages): **k8s v1.37 · 2h · 15–20 tasks (~6–8 min each) · killer.sh 2 × 36h**. The pass mark isn't listed on the current pages; check your exam handbook (historically 66%).

> **Book the exam now.** Early-January slots fill up over the holidays. Pick Jan 5–7 to leave room for the taper.

## Topic tracker

Flashcards for every topic: [FLASHCARDS.md](FLASHCARDS.md).

Status: ☐ not started · ◐ in progress · ☑ done (quiz ≥80%, done-criteria met **and** challenge gate passed: `cka/challenge/NN-challenge.md`, sealed until you sit it)

| # | Topic | Domain (weight) | Est. h | Status | Quiz % | Notes / weak spots |
|---|---|---|---|---|---|---|
| 00 | [Terminal speed](00-terminal-speed.md) + [lab up](lab/README.md) | — | 2 | ☐ | — | |
| 00v | [Vim basics](vim-basics.md) (vimtutor + drills) | — | 1 + 15 min/day | ◐ | — | vimtutor L1–2 done 14 Dec; daily practice below |
| 01 | [Architecture & core objects](01-architecture-core-objects.md) | Arch 25% | 5 | ☐ | | |
| 02 | [App config: ConfigMaps, Secrets, probes, resources, multi-container](02-app-config.md) | Workloads 15% | 6 | ☐ | | |
| 03 | Rollouts/rollbacks, HPA, metrics-server | Workloads | 3 | ☐ | | |
| 04 | Scheduling: nodeSelector, affinity, taints, priority, static pods | Workloads | 4 | ☐ | | |
| 05 | Services, EndpointSlices, CoreDNS | Networking 20% | 5 | ☐ | | |
| ⏱ | [Mixed timed set A](exam-playbook.md#mixed-timed-sets) (after 05: 6 tasks in 45 min from earlier quizzes, then review) | 00–05 | 1 | ☐ | | |
| 06 | Ingress & Gateway API | Networking | 4 | ☐ | | |
| 07 | NetworkPolicies | Networking | 4 | ☐ | | |
| 08 | Storage: PV/PVC/SC, access modes, reclaim, dynamic | Storage 10% | 5 | ☐ | | |
| 09 | RBAC, ServiceAccounts, kubeconfig/contexts | Arch | 5 | ☐ | | |
| ⏱ | [Mixed timed set B](exam-playbook.md#mixed-timed-sets) (after 09: same rules) | 00–09 | 1 | ☐ | | |
| 10 | kubeadm install, HA concepts, upgrade | Arch | 6 | ☐ | | |
| 11 | etcd backup/restore | Arch | 3 | ☐ | | |
| 12 | Helm & Kustomize | Arch | 4 | ☐ | | |
| 13 | CRDs/operators, CNI/CSI/CRI | Arch | 3 | ☐ | | |
| 🏁 | [Exam playbook](exam-playbook.md): read and rehearse (before killer.sh #1) | — | 0.5 | ☐ | | |
| 🧪 | **killer.sh attempt #1** (after 13) | all | 4 | ☐ | | |
| 14 | Troubleshooting: control plane, kubelet, nodes | Trouble 30% | 8 | ☐ | | |
| 15 | Troubleshooting: apps, services, DNS, network | Trouble | 8 | ☐ | | |
| 🧪 | **killer.sh attempt #2** (after 15 + weak-spot review) | all | 4 | ☐ | | |
| 🏁 | [Taper](exam-playbook.md#taper-the-last-days) (last days, nothing new) | — | 1.5 | ☐ | | |
| | **Total** | | **~88** | | | |

Files for topics 03–15 get generated in batches as you move through the earlier topics. For any break/fix work, use the [troubleshooting ladder](troubleshooting-method.md).

## Vim daily practice (15 min/day, Mon 14 – Mon 21 Dec, IST)

The goal is muscle memory before topics 01–02, where you'll edit a lot of YAML. This needs no lab: `vim` and `vimtutor` are on your WSL machine, and the practice file generates offline:

```bash
mkdir -p ~/vimprac && cd ~/vimprac
kubectl create deploy web --image=nginx:1.27 --replicas=2 --port=80 --dry-run=client -o yaml > web.yaml
```

| Day | Date | 15-min focus | Target | Done | Time / notes |
|---|---|---|---|---|---|
| 1 | Mon 14 Dec | `vimtutor` lessons 1–2 (move, `x`, `i`/`A`, `dw`/`dd`, counts, `u`) | finish both | ☑ | |
| 2 | Tue 15 Dec | `vimtutor` lessons 3–4 (`p`, `r`, `ce`/`c$`, `/` search, `%`, `:s` substitute) | finish both | ☐ | |
| 3 | Wed 16 Dec | `vimtutor` lessons 5–6 (`:w`, `o`/`O`, `a`, `R`, `y`/`p`, `:set`) | finish both | ☐ | |
| 4 | Thu 17 Dec | [vim-basics.md §3](vim-basics.md#3--vs-code--vim-translation-table): try every VS Code → vim row in `web.yaml` | all rows once | ☐ | |
| 5 | Fri 18 Dec | [Drills 1–9](vim-basics.md#10--drills-on-the-lab-cp-node), untimed; check against the key sequences | all 9 correct | ☐ | |
| 6 | Sat 19 Dec | Drills 1–9, timed, without peeking (regenerate `web.yaml` each round) | under 5 min | ☐ | |
| 7 | Sun 20 Dec | Drills timed, plus `Ctrl+v` block comment and `:set paste` with a pasted docs YAML | under 3 min | ☐ | |
| 8 | Mon 21 Dec | Exam-style on the lab: `k edit deploy`, fix a broken YAML, `replace --force` | under 3 min, no arrow keys | ☐ | |

**After 21 Dec:** start each lab session with one timed drill round (about 3 min) as part of the per-host routine. If any round goes over 3 min, do another day of practice.

## Capacity check (minimum hours)

| Window | Days | Min hours |
|---|---|---|
| Mon 14 Dec → Thu 31 Dec, weekdays (excl. Fri 25 Dec) | 13 × 3h | 39 |
| Weekends 19/20, 26/27 Dec + Fri 25 Dec | 5 × 6h | 30 |
| Fri 1 Jan + weekend 2/3 Jan | 3 × 6h | 18 |
| **Total by 3 Jan** | | **87** |

**Recount, 22 Dec 2026:** the plan is now ~88h (01 and 02 re-estimated, two mixed sets added), of which 86.5h come before the taper. From 22 Dec to 1 Jan there are 45h at the rates above, counting all of today, and the tracker shows no finished topic yet. So it doesn't fit: 41.5h are missing. The dates below are the original ones; what to change is still open.

Aim to finish topic 13 by about **27 Dec** (killer.sh #1) and topic 15 by about **1 Jan** (killer.sh #2). Use 2–4 Jan for the taper, then sit the exam 5–7 Jan.

## When you have extra hours

Use them in this order:
1. Re-do the **break/fix** labs of 14/15 against the clock (30% of the exam).
2. Redo any quiz item you missed, cold and timed, without looking at the answer first.
3. Re-run killer.sh questions you got wrong (each attempt is open for 36h after activation, so you can redo questions inside that window).
4. Repeat upgrade + etcd restore end-to-end (topics 10/11) until each takes under 10 min.

## Quiz log

| Date | Topic | Score | Time | Missed items → action |
|---|---|---|---|---|
| | | | | |

## Challenge log

Sit a topic's gate after passing its quiz, before starting the next topic. Pass mark 90%, timed. On a fail, a `-b` variant gets written; the same questions are never retaken.

| Date | Topic | Attempt | Score | Time | Missed items → action |
|---|---|---|---|---|---|
| | | | | | |
