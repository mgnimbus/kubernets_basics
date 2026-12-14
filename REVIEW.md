# CKA course review: structure, pedagogy, format

Reviewed 2026-12-14 (Mon, IST), against the linux101 course as the reference design. Read-only: no course file was changed. This file is the only output.

**Scope.**

- **CKA**, read in full: `CLAUDE.md`, `cka/progress.md`, `cka/FLASHCARDS.md`, `cka/00-terminal-speed.md`, `cka/01-architecture-core-objects.md`, `cka/02-app-config.md`, `cka/vim-basics.md`, `cka/PROMPT.md`, `cka/lab/README.md`. Root notes `k8s_basics.md` and `docker_basics.md` were skimmed to classify them.
- **linux101** (`/home/nimbus/workdir/linux101`, written `linux101/` below):
  - Read in full: `PHASE-1-FOUNDATIONS-AND-CLI.md`, `QUIZ-PHASE-1.md`, `FLASHCARDS.md`, `linux101_plan.md`, `QUIZ-PHASE-5.md`.
  - Read in part: `PHASE-5-TROUBLESHOOTING-AND-CAPSTONE.md` (how-to-use, the troubleshooting method, Day 42), and the header comments of `capstone/*.sh`.
- **Effort guidance (§4)** is based on Anthropic's docs fetched today: [Effort](https://platform.claude.com/docs/en/build-with-claude/effort), [Prompting Claude Opus 5.5](https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-opus-5-5) and [What's new in Opus 5.5](https://platform.claude.com/docs/en/models/opus-5-5/whats-new-opus-5-5).

Citations are `file:line`.

## TL;DR

1. **Generator changes matter most.** Topics 03–15, the playbook and the taper don't exist yet. They will be generated from `cka/PROMPT.md` plus the conventions in `CLAUDE.md`, and those two sources already disagree on quiz hygiene. Fix the generator first and 13 future files inherit the fix. Fixing 00–02 by hand helps three files.
2. **The course breaks its own quiz rule** (`CLAUDE.md:31`). 00 works in `default`. 01 changes node state mid-quiz. Neither cleans up. The 02 quiz gets it right and is the model to copy.
3. **The answers are on screen while you work.** Break/fix tables show the Fix column next to the Inject column, and each quiz puts all its answers in one collapsed block. linux101 collapses every answer and solution separately.
4. **Troubleshooting is 30% of the exam, but the course has no method for it until topic 14.** Each topic has break/fix cases, but there is no k8s triage ladder, no injector or grader script, and no timed mixed set before killer.sh #1 (around 27 Dec).
5. **The structure is otherwise strong for a 3-week sprint.** The lab mirrors the exam hosts, there's a Quick Reference section map, every quiz item is timed, and there's a capacity check against the calendar. Don't import linux101's beginner scaffolding.

---

## 1. Structural and design comparison

| Dimension | linux101 (reference) | CKA course | Verdict |
|---|---|---|---|
| **Layout** | Plan + tracker (`linux101/linux101_plan.md:27`), one guide per phase (`PHASE-N-*.md`), a separate `QUIZ-PHASE-N.md`, one `FLASHCARDS.md` | One file per topic (`cka/NN-topic.md`) with the quiz inside it, one `cka/FLASHCARDS.md`, a `cka/progress.md` tracker, and a generator prompt (`cka/PROMPT.md`) | CKA's layout fits a topic-paced sprint. Keep it. |
| **Navigation** | `Back to:` line on every quiz (`linux101/QUIZ-PHASE-1.md:5`), a table of contents per guide | Each topic links to its flashcards section and to progress.md. No back-link line. 0 broken links or anchors (checked by script) | Fine. A one-line `Back to:` is optional. |
| **Lesson unit** | A day follows Goal → concept → commands → Hands-on lab → **Verification** → **Production scenario** (e.g. `linux101/PHASE-1-FOUNDATIONS-AND-CLI.md:324-356`) | A topic follows Objectives → Flashcards → Speed pointers → Lab build → Lab break/fix → Edge cases → Quiz → Done criteria (`CLAUDE.md:30`) | CKA is denser and exam-focused, which is right for this learner. **What's missing is a per-step Verification with expected output** (compare `cka/02-app-config.md:84-90` with `linux101/PHASE-1-FOUNDATIONS-AND-CLI.md:1449-1457`). |
| **Hands-on framing** | Disposable lab directory, "predict the output before running" (`linux101/PHASE-1-FOUNDATIONS-AND-CLI.md:38`), real outputs from both machines | Speed pointers, YAML skeletons, `$do`/`$now`, a per-host routine that matches the exam (`cka/00-terminal-speed.md:20-61`), `**Docs:**` pointers (`cka/01-architecture-core-objects.md:54`) | CKA is stronger here. The exam-host parity (`cka/lab/README.md:70`) is especially good. |
| **Troubleshooting method** | An explicit loop and rules (`linux101/PHASE-5-TROUBLESHOOTING-AND-CAPSTONE.md:45-84`), a 10-rung service ladder (`:236`), and break/check/reset scripts with a grader (`linux101/capstone/*.sh`) | Break/fix tables in each topic. The only rule is "diagnose using only get, describe, logs and events" (`cka/01-architecture-core-objects.md:76`). No ladder, no grader, and the injector is "someone (or Claude)" | **Gap.** See §2.3 and recommendations P1-5 and P1-6. |
| **Quiz format** | 20–25 questions in sections A–E, mostly "why" and "what would you check" questions, 🧪 lab-verify marks (`linux101/QUIZ-PHASE-1.md:3`), scenario-first in Phase 5 (`linux101/QUIZ-PHASE-5.md:3`), a scoring table with actions (`:202`) | 12–14 items, about half recall and half ⏱ timed tasks, 80% pass mark (`cka/01-architecture-core-objects.md:97`), score logged to progress.md | CKA's timed tasks match the exam. Borrow the "score → action" table. |
| **Quiz answers** | One collapsed `<details>` per question | One collapsed block for all answers (`cka/00-terminal-speed.md:178`, `cka/01-architecture-core-objects.md:112`, `cka/02-app-config.md:131`) | **Gap.** Checking item 3 also shows items 4–14. |
| **Quiz hygiene** | Not applicable: each lab has its own directory | Rule: fresh namespace, state-changing items last, each with a cleanup line (`CLAUDE.md:31`). 02 follows it (`cka/02-app-config.md:114`, `:129`). 00 and 01 don't (§2.2) | **Inconsistent.** The rule is missing from the generator prompt (`cka/PROMPT.md:31-35`). |
| **Flashcards** | Bold one-line front, short back, ⚠️ on 32 costly mistakes, a next-day / 3-day / 1-week cadence (`linux101/FLASHCARDS.md:3`) | Numbered fronts, answers often a code block, an index table with counts (23/22/23, verified against the `<details>` count), "note misses in progress.md" (`cka/FLASHCARDS.md:3`). **0 ⚠️ markers, no cadence** | Format is fine for command recall. Add the cadence and ⚠️ markers. Some cards hold several facts each. |
| **Progress tracking** | Per phase: labs done, quiz score, flashcards reviewed, completed-on. Git history is the log (`linux101/linux101_plan.md:31`) | Status, est. hours, quiz %, weak spots, a dated quiz log with time and missed→action (`cka/progress.md:80-82`), a capacity check (`:61`), an extra-hours priority list (`:72`), killer.sh checkpoints (`:30`, `:33`) | CKA is stronger here. It lacks a "flashcards reviewed / due" column, per-domain killer.sh scores and a readiness gate. |
| **Completion bar** | A 7-point "learning standard" for every day (`linux101/linux101_plan.md:146`), a mini-project checklist, review questions | Done criteria with time targets per topic (`cka/02-app-config.md:189`) | Equivalent. CKA's is more measurable. |
| **Reproducibility** | Not applicable | Generator prompt + `CLAUDE.md` conventions + verified exam facts (`cka/progress.md:3`) | Strong, but the two sources must agree (§2.2). |

**Deliberately not recommended.** These fit linux101's 45-day course for two learners, one a beginner, but not a 3-week CKA sprint:

- separate quiz files (`CLAUDE.md:30` already chose embedded quizzes)
- dual-machine example outputs
- mermaid diagrams
- a "Production scenario" per day (CKA's "Edge cases that cost points" does that job for the exam)
- the day-by-day schedule

---

## 2. Strengths and gaps for CKA prep

### 2.1 What already works

- **Exam-faithful environment.** The lab nodes are set up like the exam hosts: `k` and completion are preloaded, and `$do`/`$now`/vimrc are deliberately not (`cka/lab/README.md:70`). The per-host routine is drilled every session (`cka/00-terminal-speed.md:154`).
- **Docs navigation is trained.** There's a Quick Reference section map with anchors (`cka/00-terminal-speed.md:110-130`), a "pages to know cold" table (`:136`) and a 15-second lookup drill (`:156`).
- **Everything is timed.** ⏱ items have per-item targets (`cka/01-architecture-core-objects.md:97`, `cka/02-app-config.md:114`), done criteria include times, and the quiz log has a Time column (`cka/progress.md:82`).
- **Edge-case sections are aimed at lost marks**, not trivia (`cka/01-architecture-core-objects.md:87-93`, `cka/02-app-config.md:104-110`).
- **The plan is honest about time.** The capacity check against the IST calendar (`cka/progress.md:61-70`) and the extra-hours priority list, which puts troubleshooting first (`:72-78`), are something linux101 doesn't have.
- **The 02 quiz is the model to copy.** It runs in its own namespace, its items build on each other, and the state-changing item comes last with cleanup (`cka/02-app-config.md:114`, `:129`).
- **Hygiene.** Links and anchors are clean, code fences are balanced and language-tagged, and the flashcard counts match the index.

### 2.2 Gaps and inconsistencies

| # | Finding | Evidence | Impact |
|---|---|---|---|
| G1 | **00 quiz ignores the namespace rule.** `p1` (item 1) and `p2` (item 5) are created in `default`. Item 7 edits `p1` there. `q0` is never deleted, and there's no cleanup line. | `cka/00-terminal-speed.md:163`, `:167`, `:169`, `:178-196` | Low. "let's end" destroys the cluster. The real cost is the pattern being copied (G3). **You're on 00 now.** |
| G2 | **01 quiz changes cluster state mid-quiz and doesn't clean up.** Item 8 labels node `w2`. Item 9 writes a static-pod manifest on `cp`. Both come before items 10–12. The static pod lands in `default`, not `quiz1`, and `quiz1` is never deleted. | `cka/01-architecture-core-objects.md:106-107`, `:126-133` | `zone=b` and the `audit` static pod outlive the quiz. On a cluster kept up between topics, they leak into topic 04's nodeSelector and affinity work. The habit is wrong for etcd and upgrade quizzes. |
| G3 | **The generator prompt lacks the hygiene rule.** PROMPT.md's per-topic block says only "Quiz at the end … answers collapsed, 80% pass". The fresh-namespace, state-last and cleanup rule exists only in `CLAUDE.md`. | `cka/PROMPT.md:31-35` vs `CLAUDE.md:31` | Topics 07 (netpol), 04 (taints), 10–11 (upgrade, etcd) are where this matters most, and all of them are still to be generated. |
| G4 | **Answers are visible while you diagnose.** Break/fix tables show the Fix column next to Inject. Quiz answers sit in one block per quiz. | `cka/01-architecture-core-objects.md:78-85`, `cka/02-app-config.md:94-102`; `cka/0*-*.md` "Answers" blocks | Recall is spoiled. linux101 collapses each answer separately (`linux101/PHASE-5-TROUBLESHOOTING-AND-CAPSTONE.md:29`). |
| G5 | **Lab steps don't say what success looks like.** For example, "Confirm both containers are running" has no command and no expected output. | `cka/02-app-config.md:84-90`, `cka/01-architecture-core-objects.md:58-72` | Slower self-checking. In the exam, verifying is how you keep the marks. |
| G6 | **Flashcards have no review cadence and no ⚠️ markers.** Some cards hold several facts (00 #6 covers 7 generators, 01 #1 covers 5 components). | `cka/FLASHCARDS.md:3`, `:51-62` (00 #6), `:209-215` (01 #1) | Spaced repetition doesn't happen. Big cards hide which part you missed. |
| G7 | **Pass marks are inconsistent.** 00 needs 12/14 (86%). The convention is 80%. | `cka/00-terminal-speed.md:203` vs `CLAUDE.md:30` | Minor. Either make it 80% (11/14), or state that the speed topic is deliberately stricter. |
| G8 | **The hour totals disagree.** The tracker says ~83h and the capacity note says ~82h. | `cka/progress.md:35` vs `:70` | Cosmetic. |
| G9 | **Legacy notes sit at the repo root.** `k8s_basics.md` (913 lines) and `docker_basics.md` are 2025 notes, not part of the course. | Root of the repo | A future generator run or Claude session may read them as course material. |

### 2.3 CKA-specific needs that need more structure

- **Troubleshooting (30%).**
  - Domain hours are roughly in proportion: troubleshooting gets 16h of 70 domain-hours, about 23%, plus about 45 min of break/fix per topic.
  - The gap is **method and repetition**, not hours.
    - linux101 gives a loop and a ladder: symptom → evidence → one hypothesis → test → smallest fix → verify.
    - CKA needs its own ladder: pod status → `describe` events → `logs --previous` → owner (rs/deploy) events → node (`describe no`, `journalctl -u kubelet`) → control plane (`/etc/kubernetes/manifests`, `crictl ps -a`) → apiserver/etcd.
    - It also needs cumulative injected drills from topic 03 onwards, not first at 14.
- **Imperative vs YAML.** Speed pointers teach both, but no rule says when to switch from `k create … $do` to editing YAML. A one-row decision table in 00 would settle it, e.g. "if the field has no flag (probes, volumes, affinity), generate with `$do` and then edit".
- **Exam pacing and triage.**
  - The playbook is deliberately deferred to the end (`cka/progress.md:34`, `:37`; `cka/PROMPT.md:37`).
  - Without a triage rule, the first timed multi-task run is killer.sh #1. Triage means: skip at 2× the target time, flag it, come back, and weigh tasks by points.
  - Mixed timed sets are needed earlier.
- **killer.sh as a measurement.** The rows record a single % (`cka/progress.md:30`, `:33`). Per-domain scores would drive the weak-spot review the plan asks for after attempt #2.
- **Version drift.** The exam is on v1.37 (`cka/progress.md:3`), and the upgrade drill pins the repo per minor version (`cka/lab/README.md:53`). That's handled well. Keep the "re-verify version-sensitive commands" rule in the generator, where it already is: `CLAUDE.md:32`.

---

## 3. Recommendations (prioritized, not applied)

Tags:

- **[gen]**: change `cka/PROMPT.md` and/or the `CLAUDE.md` course conventions. Topics 03–15 inherit it.
- **[00]**, **[01]**, **[02]**: retrofit that topic.
- **[new]**: a new file.

Effort: S under 30 min · M 30–90 min · L over 90 min, including lab verification.

| P | Change | Files | Effort | Why it matters for the exam |
|---|---|---|---|---|
| **P0** | Copy the quiz-hygiene rule into the generator. Every quiz starts with `k create ns quizNN` and ends with `k delete ns quizNN`. State-changing items go last, each followed by a cleanup line. One collapsed `<details>` per item, holding both the command and the *why*. | [gen] `cka/PROMPT.md:31-35` (match `CLAUDE.md:31`) | S | 13 future topics, including the ones where cleanup matters most (04, 07, 10, 11) |
| **P0** | Fix the 00 quiz. Create `p1` and `p2` in `q0`, add `k delete ns q0` as the last line, collapse answers per item, and either set the pass mark to 80% or label it "strict". | [00] `cka/00-terminal-speed.md:160-204` | S | You're on 00 now, and it is the template the generator copies |
| **P0** | Collapse break/fix solutions. Keep Inject and Symptom in the table, and move the Fix for each B-number into its own `<details>`. Add this to the generator. | [gen] + [01] `:78-85`, [02] `:94-102` | S | You can't practise diagnosis while the fix is on screen |
| **P1** | Fix the 01 quiz. Move items 8 (node label) and 9 (static pod) to the end, and add cleanup: `k label no w2 zone-`, `sudo rm /etc/kubernetes/manifests/audit.yaml`, `k delete ns quiz1`. | [01] `:99-131` | S | Builds the state-last habit before topic 04's taints and topic 11's etcd restore |
| **P1** | Add a **k8s triage ladder** to 00, or as `cka/troubleshooting-method.md`, using the 8 rungs in §2.3. Each break/fix section then says "diagnose with the ladder, write symptom → hypothesis → evidence → fix". | [new] + [gen] | M | 30% domain. Turns break/fix from recognising cases into applying a method |
| **P1** | Build a **break/check/reset drill harness** on the linux101 capstone pattern. `inject.sh --topics 01-03 --random 3` injects faults and records an answer key; `check.sh` grades them; `reset.sh` undoes them. Use it as a 10-minute warm-up from topic 03 onwards, cumulative. Verify it on the lab before relying on it. | [new] `cka/lab/drills/` | L | Removes the need for "someone (or Claude)" (`cka/01-architecture-core-objects.md:76`), and gives graded troubleshooting reps every session |
| **P1** | Pull the **triage rules forward**. Write a 1-page `cka/exam-playbook.md` stub before about 24 Dec: skip at 2× target time, flag it, do the highest-weight tasks first, run `use-context` on every task, and do a final verify pass. Run a **mixed timed set** after 05 and 09 (6 tasks in 45 min, drawn from earlier quizzes). | [new] + `cka/progress.md` rows | M | Pacing is practised before killer.sh #1 instead of discovered there |
| **P1** | Add a **flashcard cadence**: misses get reviewed after 1, 3 and 7 days (the linux101 rule, `linux101/FLASHCARDS.md:3`). Add a "Cards due" note per topic row or a small review log in progress.md, and mark exam-costly cards with ⚠️ (wrong namespace, immutable selector, `subPath` doesn't update, `128m` memory). | `cka/FLASHCARDS.md:3`, `cka/progress.md`, [gen] | S | Retention across a 3-week sprint, and the costly traps stand out |
| **P1** | Add a **Verify line with expected output** to every lab-build step, e.g. `k get po full -o jsonpath='{.status.containerStatuses[*].ready}'` → `true true`. | [gen] + [01], [02] gradually | M | Verifying is how you keep marks in the exam, and it makes self-checking fast |
| **P2** | Score killer.sh **per domain**. Add a small table under the tracker (attempt × 5 domains), plus a readiness gate for booking, e.g. #2 ≥ 75% and no domain < 60%. That gate is a judgment call; adjust it. | `cka/progress.md:30-33` | S | Points the extra-hours list (`:72`) at real weak spots |
| **P2** | Add a **"score → action"** table to each quiz (the linux101 pattern, `linux101/QUIZ-PHASE-1.md:202-208`): ≥ pass → next topic; one below → redo missed items timed; lower → redo the lab. | [gen] | S | Removes the decision at the end of each topic |
| **P2** | Split multi-fact flashcards (00 #6, 01 #1) into one card per fact, and keep the command-recall cards. | `cka/FLASHCARDS.md` | S | A miss tells you exactly what to review |
| **P2** | Add an imperative-vs-YAML decision row to 00 (§2.3). | [00] | S | Saves the "which way do I start" pause on every task |
| **P2** | Move or label the legacy root notes, e.g. `notes/legacy/`, or a one-line header saying they're not course material. Reconcile ~82h vs ~83h. | root, `cka/progress.md:70` | S | Stops the generator or a future session reading them as course material |

**Order of work:**

1. Do the three P0s before generating topic 03.
2. Do the 01 fix and the triage ladder before topic 04 (state-changing taints).
3. Do the drill harness and the playbook stub before about 24 Dec.
4. Do the P2s whenever there's slack.

---

## 4. Effort levels for Opus 5.5

### What the docs say (Anthropic's claims, measured on their evals)

- **Opus 5.5 defaults to `medium`.** Opus 5 defaulted to `high`.
  - Anthropic found that `medium` "matches or exceeds Claude Opus 5 at `high`" on coding and knowledge work, and that `low` comes close on several coding evals at much lower cost (Prompting Opus 5.5, "Calibrate effort").
- **At the same level, Opus 5.5 thinks more per turn than Opus 5**, especially at `xhigh` and `max`. Carrying over an Opus 5 setting means longer turns.
- **`xhigh` is for long-running agentic and coding work** (over 30 min, token budgets in the millions). Use `xhigh` and `max` only where you've measured a gain (Effort, "Effort levels" table and the Opus 5.5 recommendations).
- **To get less thinking, lower effort.** That works more reliably than prompt instructions.
- **Effort shapes tool use too.** Lower effort means fewer, terser tool calls. Higher effort means more calls and fuller summaries (Effort, "Effort with tool use").

### What that means in Claude Code

- `/effort <level>` sets the level, and it is **saved as your default for new sessions**. You set `high` today.
- Effort applies to the whole session, so choose it **per session type**, not per question.

### Recommendations (my judgment, applying the docs to this course)

| Session type | Effort | Why | Cost of getting it wrong |
|---|---|---|---|
| **Authoring**: generate topics 03–15, the playbook and the taper; edit `PROMPT.md` and `CLAUDE.md` | `high` | One wrong command or YAML field gets copied into every lab and quiz, and finding it costs lab time. High gives more verification and tool calls. | Too low: plausible but wrong commands, missed version drift. |
| **Audit or review**, like this one | `high` | Cross-file consistency checks and citations need thoroughness more than speed | Too low: missed inconsistencies, unchecked line numbers |
| **killer.sh debrief / weak-spot analysis** | `high` | Root-cause reasoning about *why* you missed a task | Too low: generic advice |
| **Batch flashcards or quizzes from an already-verified topic file** | `medium` | The facts are fixed. The work is reformatting and choosing what to ask. | Too high: slower, with little gain. Too low: answers drift from the source |
| **Study session**: "let's start", lab help, "explain this error", "check my answer" | `medium` (the Opus 5.5 default) | Reply speed matters during timed drills. Medium is roughly Opus 5 at high. | Too high: you wait for a reply mid-drill |
| **Mechanical edits**: progress-log rows, link fixes, formatting | `low` | Deterministic edits | Too low is rarely a problem here, but check diffs on progress.md |
| **`xhigh`** | Not routinely | My judgment: try it only if a `high` draft of topic 14 or 15 repeatedly fails lab verification | Slower and much costlier, with no measured gain for document authoring |
| **`max`** | No | For Opus 5.5 the docs say to keep `xhigh` and `max` for work where you've measured a quality gain. Document authoring has no such eval | Slowest and costliest level |

**Practical setup:**

- Your saved default is `high`. That suits authoring sessions like this one.
- Start study sessions with `/effort medium`.
- Because `/effort` saves the default, switch back with `/effort high` before the next authoring session.
- If a study answer looks shallow, ask again with more context before raising effort.

---

## Appendix: files reviewed

- **CKA:** `CLAUDE.md` · `cka/progress.md` · `cka/FLASHCARDS.md` · `cka/00-terminal-speed.md` · `cka/01-architecture-core-objects.md` · `cka/02-app-config.md` · `cka/vim-basics.md` · `cka/PROMPT.md` · `cka/lab/README.md` · `k8s_basics.md` and `docker_basics.md` (skimmed)
- **linux101:**
  - In full: `PHASE-1-FOUNDATIONS-AND-CLI.md` · `QUIZ-PHASE-1.md` · `FLASHCARDS.md` · `linux101_plan.md` · `QUIZ-PHASE-5.md`
  - In part: `PHASE-5-TROUBLESHOOTING-AND-CAPSTONE.md` (lines 25–84, 232–292) · `capstone/{break,check,reset}-server.sh` (header comments)
- **Checks run:**
  - A link and anchor resolver over all CKA markdown: 0 broken.
  - Code-fence balance: all balanced.
  - Flashcard counts per section against the index: match.
