# kubernets_basics: CKA prep

The course lives in `cka/` (see `cka/progress.md`). The lab is a kubeadm cluster on EC2, deployed by the GitHub workflow `.github/workflows/cka-lab.yaml`. Terraform is in `cka/lab/`, and state is in S3 (`observability-tfstate-bucky-ind`, key `cka_lab/terraform.tfstate`).

Timezone: IST (Asia/Kolkata). Use `TZ=Asia/Kolkata date` for "today" and weekdays; the WSL clock is UTC.

AWS: profile `obsrv`, region `ap-south-2`. Show both before any AWS action. SSH key: `~/.ssh/linux101.pem` (existing key pair `linux101`).

## Session triggers

These two phrases count as the user's explicit confirmation to run the lab workflow (apply or destroy). Don't run `terraform apply` or `terraform destroy` locally; always go through the workflow.

### "let's start" (or "lets start", "start the lab")
1. Print `profile=obsrv region=ap-south-2` and run `aws sts get-caller-identity --profile obsrv`.
2. Check whether a lab is already running: `aws ec2 describe-instances --profile obsrv --region ap-south-2 --filters Name=tag:Project,Values=cka-lab Name=instance-state-name,Values=running --query 'Reservations[].Instances[].PublicIpAddress' --output text`. If one is, skip to step 6.
3. Refresh the SSH allow-list: `gh secret set ALLOWED_SSH_CIDR --body "$(curl -s https://checkip.amazonaws.com)/32"`.
4. `gh workflow run cka-lab.yaml -f action=apply`. Add `-f spot_mode=workers` or `-f spot_mode=all` when the user asks for spot, e.g. "let's start with spot" (default `none`). Add `-f k8s_minor=1.36` only when the next topic is the kubeadm upgrade drill (topic 10). For etcd restore and upgrade drills (topics 10–11), suggest `none` or `workers`, never `all`.
5. Get the run id (`gh run list --workflow=cka-lab.yaml -L1 --json databaseId -q '.[0].databaseId'`) and wait with `gh run watch <id> --exit-status`. On failure, show `gh run view <id> --log-failed`.
6. Run `cka/lab/scripts/cluster-up.sh`. Use `--prereqs` instead when the topic is the manual kubeadm install (topic 10).
7. Print the ssh command, the next ☐ topic from `cka/progress.md`, and its est. hours. Until 21 Dec 2026, also remind them of today's 15-min vim slot from the "Vim daily practice" table in `cka/progress.md`. Remind the user to start with the per-host routine in `cka/00-terminal-speed.md`: check `k` and completion (preloaded, as in the exam), then export `$do`/`$now` and write `~/.vimrc` (not preloaded, on purpose).

### "let's end" (or "lets end", "stop the lab", "end session")
1. Ask for the quiz score (and the challenge score, if they sat the gate) and weak spots if not given yet, and update the topic row, the quiz log and the challenge log in `cka/progress.md`. Mark a topic ☑ only after its challenge gate is passed.
2. Ask: "Any notes for the learning-curriculum skill?" Append each one to `~/.claude/skills/learning-curriculum/FEEDBACK.md` as `- YYYY-MM-DD · kubernets_basics/<topic> · <note> · open` (date from `TZ=Asia/Kolkata date +%F`). Don't edit the skill from here; a writing session applies the notes.
3. Print `profile=obsrv region=ap-south-2`, then `gh workflow run cka-lab.yaml -f action=destroy -f confirm=DESTROY`.
4. Wait with `gh run watch <id> --exit-status`. The run fails if any instance or EBS volume tagged `Project=cka-lab` is left over. Report the result either way.
5. Don't commit or push unless asked.

## Course conventions
- Flashcards live only in `cka/FLASHCARDS.md`, under a `## NN Title` section per topic (plus a row in its index table). The topic file's `## Flashcards` section holds just a link to that section.
- Flashcards are a **topic recap the user reads daily**, not a test: one card per concept section, in lesson order, starting with an "NN at a glance" card. The back has 1–2 bullets, the minimal YAML or key commands from that section, the ⚠️ gotcha, and a link to the section. No new facts. Scenarios and trick questions go in the quiz or the challenge.
- **Challenge gate:** every topic gets a sealed `cka/challenge/NN-challenge.md` (with `NN-setup.sh`/`NN-reset.sh` for fault injection, and a separate `NN-challenge-key.md`), written with the topic at `/effort high`. Rules: 90% pass, one total time limit at exam pace, exam-allowed docs only (kubernetes.io/docs, kubernetes.io/blog, helm.sh/docs, gateway-api.sigs.k8s.io), ~20% of items from earlier topics, at least one stacked-fault task, and an answer counts only when its verify command proves it. On a fail, write a `-b` variant; never reuse the same questions. **Outside the writing session that authors them, don't open, read or quote `cka/challenge/*` until the user says they're starting the gate, and open the key only after they say time is up.**
- **Drill faults are sealed too:** everything in `cka/lab/drills/` shows the user the test. Run the scripts, but don't open, read or quote them outside the writing session that authors them.
- **Keep both sealed folders out of every search and diff,** in every session:
  - recursive searches: `grep -r --exclude-dir=challenge --exclude-dir=drills …`
  - `git show`, `git diff` and `git log -p`: add `-- . ':(exclude,glob)**/challenge/**' ':(exclude,glob)**/drills/**'`
  - in a review, judge the gate from these rules, the file names and the challenge log, and say that the content wasn't reviewed.
- Topic files `cka/NN-topic.md`: header (with a `Lab-verified:` line) → Objectives → Flashcards (link) → Mental model → concept sections → Lab build (a `Verify:` line per step) → Lab break/fix (linked to the ladder in `cka/troubleshooting-method.md`; each fix in its own `<details>`, naming its rung) → Edge cases → Quiz (one collapsed answer per item, 80% pass, ending with a `### Score → action` table) → Done criteria (incl. the challenge gate).
- **Concept sections** (`## <Object or concept>`): someone who has forgotten the topic can do every task in the section without opening the docs. The depth benchmarks are `k8s_basics.md` (don't edit it) and `cka/00-terminal-speed.md`: match their most detailed sections. Length follows the concept, with no bullet or line cap. Parts, in this order:
  1. an opening of 1–3 sentences: what it is and the problem it solves;
  2. bullets: behaviour, defaults, limits, and the rule that bites (⚠️);
  3. one `### <way to use it>` per variant the user must be able to do: when to choose it, a complete valid block-style example, **Result:**, and **Fails when:** or **Doesn't do:**. A concept with one form gets one example and no `###`;
  4. `### Commands`, a progressive `kubectl` block (imperative create → `$do` > file → edit → apply → inspect → scale/update → delete) with short inline comments and expected results;
  5. a field table when three or more fields are easy to confuse.

  No padding: no history, no repeated points, no line-by-line retelling of a manifest.
- Draft topics, quizzes and cards with the `learning-curriculum` skill (`~/.claude/skills/learning-curriculum/`); this file's rules win where they differ.
- Each quiz must run top-to-bottom in a fresh namespace. State-changing items (quotas, default-deny netpol, taints, cordon, etcd restore, upgrades) go last, and each one gets a cleanup line.
- Exam facts verified 2026-12-14: k8s v1.37, 2h, 15–20 tasks, killer.sh 2 × 36h. Re-verify version-sensitive commands against kubernetes.io before writing them.
- Kustomize is in CKA scope; cover it despite the global no-Kustomize default.
