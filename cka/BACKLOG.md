# CKA course backlog

Items from the structural review (14 Dec 2026, the deleted REVIEW.md, still in commit 263afdf) that are still open. Done items were removed; the P0s, the 01 quiz fix and the lab Verify lines are already in the lessons. Two items were dropped because the daily-recap flashcards replaced them: the 1/3/7-day card cadence and the one-fact-per-card split.

| Pri | Item | Where | When |
|---|---|---|---|
| P1 | **Troubleshooting ladder.** The order to check: pod status → `describe` events → `logs --previous` → owner (rs/deploy) events → node (`describe no`, `journalctl -u kubelet`) → control plane (`/etc/kubernetes/manifests`, `crictl ps -a`) → apiserver/etcd. Each break/fix section then says "diagnose with the ladder: symptom → hypothesis → evidence → fix". | new `cka/troubleshooting-method.md` + `PROMPT.md` | before topic 04 |
| P1 | **Drill scripts** (inject/check/reset, the pattern from the linux101 capstone). `inject.sh --topics 01-03 --random 3` injects faults and records an answer key, `check.sh` grades, and `reset.sh` undoes. Use them as a 10-minute warm-up from topic 03 on. Verify them on the lab first. | new `cka/lab/drills/` | from topic 03 |
| P1 | **Exam playbook stub.** Skip a task at 2× its target time and flag it, do high-weight tasks first, run `use-context` on every task, finish with a verify pass. Plus a mixed timed set after 05 and 09 (6 tasks in 45 min, taken from earlier quizzes). | new `cka/exam-playbook.md` + `progress.md` rows | before ~24 Dec |
| P2 | **killer.sh per-domain scores.** A table of attempts × the 5 domains, plus a readiness gate before booking (e.g. #2 ≥ 75% and no domain < 60%; adjust). | `cka/progress.md` | before killer.sh #1 |
| P2 | **Score → action table** in each quiz: pass → challenge gate; one below → redo the missed items, timed; lower → redo the lab. | `PROMPT.md` + topic quizzes | with topic 03 |
| P2 | **When to switch to YAML.** One row in 00: "if the field has no flag (probes, volumes, affinity), generate with `$do`, then edit". | `cka/00-terminal-speed.md` | any time |
| P2 | **Legacy root notes.** Move them to `notes/legacy/`, or add a one-line header saying they aren't course material. Reconcile the ~82h vs ~83h totals. | repo root, `cka/progress.md` | any time |
