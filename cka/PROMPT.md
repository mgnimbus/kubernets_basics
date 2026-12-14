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

FLASHCARDS: all cards go in cka/FLASHCARDS.md, one '## NN Title' section per topic; the
topic file links to its section. Cards are a topic recap I read daily, not a test: one
<details> card per concept section in lesson order, starting with 'NN at a glance'; the back
holds the key idea (1-2 lines), the minimal YAML or key commands from that section, the
gotcha (⚠️ if costly) and a link to the section. No new facts; scenarios go in the quiz.

CHALLENGE GATE: per topic, a sealed cka/challenge/NN-challenge.md + NN-setup.sh/NN-reset.sh
(fault injection, run without reading) + a separate NN-challenge-key.md. Harder than the quiz,
no new material: 90% pass, one total time limit at exam pace, exam-allowed docs only, ~20%
items from earlier topics, at least one stacked-fault task, answers count only when the
verify command proves them. Never show its content to me outside the gate.

PER TOPIC FILE (NN-topic.md), per the learning-curriculum skill: header (docs URLs,
Lab-verified line); Objectives; Flashcards link; Mental model; CONCEPT SECTIONS in the
style of k8s_basics.md, one '## <Object>' each: 3-5 bullets (what it is, how it behaves,
the rule that bites), one minimal valid block-style YAML manifest, then a progressive
kubectl block (imperative create, $do > file, edit, apply, inspect, scale/update, delete)
with short inline comments, no filler prose; Lab build (Verify line per step); Lab
break/fix (failure injection, each fix collapsed); Edge cases; Quiz at the end (10-15
scenario + timed hands-on items, one collapsed answer per item, fresh namespace first,
state-changing items last with cleanup, 80% pass); Done criteria incl. the challenge
gate. Fenced code with bash/yaml tags.

ALSO: 00-terminal-speed.md, progress.md (hours/status/score, killer.sh checkpoints tied to
completion), exam-playbook.md (pacing, triage, verification, killer.sh strategy),
taper.md (last 3–4 days, readiness criteria).

ORDER: dependency-first (core → workloads → scheduling → networking → storage → RBAC →
kubeadm/etcd → Helm/Kustomize/CRDs → troubleshooting).
```
