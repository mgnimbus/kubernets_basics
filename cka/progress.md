# CKA Progress

Exam facts (verified 2026-12-14, LF/CNCF pages): **k8s v1.37 · 2h · 15–20 tasks (~6–8 min each) · killer.sh 2 × 36h**. The pass mark isn't listed on the current pages; check your exam handbook (historically 66%).

> **Book the exam now.** Early-January slots fill up over the holidays. Pick Jan 5–7 to leave room for the taper.

## Topic tracker

Flashcards for every topic: [FLASHCARDS.md](FLASHCARDS.md).

Status: ☐ not started · ◐ in progress · ☑ done (quiz ≥80% **and** done-criteria met)

| # | Topic | Domain (weight) | Est. h | Status | Quiz % | Notes / weak spots |
|---|---|---|---|---|---|---|
| 00 | [Terminal speed](00-terminal-speed.md) + [lab up](lab/README.md) | — | 2 | ☐ | — | |
| 00v | [Vim basics](vim-basics.md) (vimtutor + drills) | — | 1 | ☐ | — | |
| 01 | [Architecture & core objects](01-architecture-core-objects.md) | Arch 25% | 4 | ☐ | | |
| 02 | [App config: ConfigMaps, Secrets, probes, resources, multi-container](02-app-config.md) | Workloads 15% | 4 | ☐ | | |
| 03 | Rollouts/rollbacks, HPA, metrics-server | Workloads | 3 | ☐ | | |
| 04 | Scheduling: nodeSelector, affinity, taints, priority, static pods | Workloads | 4 | ☐ | | |
| 05 | Services, EndpointSlices, CoreDNS | Networking 20% | 5 | ☐ | | |
| 06 | Ingress & Gateway API | Networking | 4 | ☐ | | |
| 07 | NetworkPolicies | Networking | 4 | ☐ | | |
| 08 | Storage: PV/PVC/SC, access modes, reclaim, dynamic | Storage 10% | 5 | ☐ | | |
| 09 | RBAC, ServiceAccounts, kubeconfig/contexts | Arch | 5 | ☐ | | |
| 10 | kubeadm install, HA concepts, upgrade | Arch | 6 | ☐ | | |
| 11 | etcd backup/restore | Arch | 3 | ☐ | | |
| 12 | Helm & Kustomize | Arch | 4 | ☐ | | |
| 13 | CRDs/operators, CNI/CSI/CRI | Arch | 3 | ☐ | | |
| 🧪 | **killer.sh attempt #1** (after 13) | all | 4 | ☐ | | |
| 14 | Troubleshooting: control plane, kubelet, nodes | Trouble 30% | 8 | ☐ | | |
| 15 | Troubleshooting: apps, services, DNS, network | Trouble | 8 | ☐ | | |
| 🧪 | **killer.sh attempt #2** (after 15 + weak-spot review) | all | 4 | ☐ | | |
| 🏁 | Exam playbook + taper | — | 2 | ☐ | | |
| | **Total** | | **~83** | | | |

Files for topics 03–15, the exam playbook and the taper get generated in batches as you move through the earlier topics.

## Capacity check (minimum hours)

| Window | Days | Min hours |
|---|---|---|
| Mon 14 Dec → Thu 31 Dec, weekdays (excl. Fri 25 Dec) | 13 × 3h | 39 |
| Weekends 19/20, 26/27 Dec + Fri 25 Dec | 5 × 6h | 30 |
| Fri 1 Jan + weekend 2/3 Jan | 3 × 6h | 18 |
| **Total by 3 Jan** | | **87** |

The ~82h plan fits, but only just. Aim to finish topic 13 by about **27 Dec** (killer.sh #1) and topic 15 by about **1 Jan** (killer.sh #2). Use 2–4 Jan for the taper, then sit the exam 5–7 Jan.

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
