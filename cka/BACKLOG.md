# CKA course backlog

Items from the structural review (14 Dec 2026, the deleted REVIEW.md, still in commit 263afdf) that are still open. Done items were removed; the P0s, the 01 quiz fix and the lab Verify lines are already in the lessons. Two items were dropped because the daily-recap flashcards replaced them: the 1/3/7-day card cadence and the one-fact-per-card split.

| Pri | Item | Where | When |
|---|---|---|---|
| P1 | **Lab test of the scripts and the `envFrom` fact.** The 01 and 02 gates, the drill harness, and an `app.conf` key through `envFrom` haven't run on the lab. For the scripts: check fails after inject, passes after the real fix, reset runs twice. | `cka/lab/drills/`, `cka/challenge/`, `cka/02-app-config.md` | first lab session |
| P2 | **killer.sh per-domain scores.** A table of attempts × the 5 domains, plus a readiness gate before booking (e.g. #2 ≥ 75% and no domain < 60%; adjust). | `cka/progress.md` | before killer.sh #1 |
| P2 | **When to switch to YAML.** One row in 00: "if the field has no flag (probes, volumes, affinity), generate with `$do`, then edit". | `cka/00-terminal-speed.md` | any time |
| P2 | **Legacy root notes.** Move them to `notes/legacy/`, or add a one-line header saying they aren't course material. | repo root | any time |
