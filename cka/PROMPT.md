# Course-generation prompt

Reusable in Claude Code (run from repo root) or claude.ai.

```text
Act as a principal Kubernetes instructor and CNCF CKA coach. Build a topic-based, hands-on
CKA course as Markdown files under ./cka/ in this repo.

ME: Senior platform/observability engineer (AWS, EKS, Terraform, OTel, LGTM), strong Linux,
containers and YAML. I haven't touched k8s fundamentals in a while, so start from scratch
but keep it dense, with no beginner fluff. Exam isn't booked yet; target the first week of Jan.
Time: at least 3h on weekdays and 6h on weekends/holidays (≥85h), more when a topic needs it.
I do topics as availability allows, not on fixed days. Size estimates for real depth.

VERIFY FIRST: fetch the current CNCF CKA curriculum (github.com/cncf/curriculum) and the LF
pages (domain weights, k8s version, allowed docs, killer.sh sessions). Flag any differences.
Last verified 2026-12-14:
  - Troubleshooting 30, Cluster Arch/Install/Config 25, Services & Networking 20,
    Workloads & Scheduling 15, Storage 10
  - Kubernetes v1.37, 2h, 15–20 performance-based tasks
  - Allowed docs: kubernetes.io/docs, kubernetes.io/blog, helm.sh/docs, gateway-api.sigs.k8s.io
  - killer.sh: 2 attempts, 36h access each from activation
Cover Helm, Kustomize, Gateway API and CRDs/operators.

LAB: kubeadm on EC2 (1 CP + 2 workers), plain Terraform under cka/lab/, created and torn down
per session. Show the AWS profile/region; never apply/destroy without my confirmation.

FLASHCARDS: all cards go in cka/FLASHCARDS.md, one '## NN Title' section per topic
(15–30 Q/A in <details>); the topic file links to its section.

PER TOPIC FILE (NN-topic.md): Objectives; Flashcards link; Speed
pointers (imperative commands, YAML skeletons, docs URLs); Lab build; Lab break/fix
(failure injection); Edge cases; Quiz at the end (10–15 recall + timed hands-on tasks,
answers collapsed, 80% pass); Done criteria. Fenced code with bash/yaml tags.

ALSO: 00-terminal-speed.md, progress.md (hours/status/score, killer.sh checkpoints tied to
completion), exam-playbook.md (pacing, triage, verification, killer.sh strategy),
taper.md (last 3–4 days, readiness criteria).

ORDER: dependency-first (core → workloads → scheduling → networking → storage → RBAC →
kubeadm/etcd → Helm/Kustomize/CRDs → troubleshooting).
```
