# Course-generation prompt

Reusable in Claude Code (run from repo root) or claude.ai.

```text
Act as a principal Kubernetes instructor and CNCF CKA coach. Build a topic-based, hands-on
CKA course as Markdown files under ./cka/ in this repo.

ME: Senior platform/observability engineer (AWS, EKS, Terraform, OTel, LGTM), strong Linux,
containers and YAML. I haven't touched k8s fundamentals in a while, so start from scratch:
less background than for a beginner, but no fewer examples or results. Exam isn't booked yet; target the first week of Jan.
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
verify command proves them. Never show its content to me outside the gate. The same goes for
the drill faults in cka/lab/drills/. Leave both folders out of recursive searches and of
git show, git diff and git log -p; CLAUDE.md has the exclusions.

PER TOPIC FILE (NN-topic.md), per the learning-curriculum skill: header (docs URLs,
Lab-verified line); Objectives; Flashcards link; Mental model; CONCEPT SECTIONS (below);
Lab build (Verify line per step); Lab break/fix (failure injection, linked to the ladder in
troubleshooting-method.md, each fix collapsed and naming its rung);
Edge cases; Quiz at the end (10-15 scenario + timed hands-on items, one collapsed answer per
item, fresh namespace first, state-changing items last with cleanup, 80% pass, then a
'### Score → action' table: pass mark or better → log it and sit the gate; 1-2 below → reread
the linked sections and redo the missed items cold and timed; lower → redo the labs, then the
whole quiz); Done criteria incl. the challenge gate. Fenced code with bash/yaml tags.

CONCEPT SECTIONS, one '## <Object or concept>' each. Depth: someone who has forgotten the
topic can do every task in the section without opening the docs. The benchmarks are
k8s_basics.md (don't edit it) and cka/00-terminal-speed.md: match their most detailed
sections, e.g. ConfigMaps and Service in the first, the per-host routine and completion in
the second. Length follows the concept, with no bullet or line cap. Parts, in this order:
  1. Opening, 1-3 sentences: what it is and the problem it solves.
  2. Bullets: behaviour, defaults, limits, and the rule that bites (⚠️).
  3. One '### <way to use it>' per variant I must be able to do: when to choose it; a complete,
     valid, block-style example with comments on the non-obvious fields; **Result:** the
     expected output or state; **Fails when:** or **Doesn't do:** what failure looks like.
     A concept with one form gets one example and no '###'.
  4. '### Commands', a progressive kubectl block: imperative create, $do > file, edit, apply,
     inspect, scale/update, delete. Skip steps that don't exist. Inline comments on anything
     not obvious, and the expected result where the output matters.
  5. A field table (field | where | notes) when three or more fields are easy to confuse.
No padding: no history, no repeated points, no line-by-line retelling of a manifest.

ALSO: 00-terminal-speed.md, troubleshooting-method.md (the ladder; extend it when a topic adds a
layer), progress.md (hours/status/score, killer.sh checkpoints tied to
completion), exam-playbook.md (pacing, triage, verification, killer.sh strategy),
taper.md (last 3–4 days, readiness criteria).

ORDER: dependency-first (core → workloads → scheduling → networking → storage → RBAC →
kubeadm/etcd → Helm/Kustomize/CRDs → troubleshooting).
```
