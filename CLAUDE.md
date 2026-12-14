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
- Topic files `cka/NN-topic.md`: header (with a `Lab-verified:` line) → Objectives → Flashcards (link) → Mental model → concept sections → Lab build (a `Verify:` line per step) → Lab break/fix (each fix in its own `<details>`) → Edge cases → Quiz (one collapsed answer per item, 80% pass) → Done criteria (incl. the challenge gate).
- **Concept sections** match `k8s_basics.md` (the style benchmark; don't edit it): `## <Object>` → 3–5 bullets (what it is, how it behaves, the rule that bites) → one minimal, valid, block-style YAML manifest → a progressive `kubectl` block (imperative create → `$do` > file → edit → apply → inspect → scale/update → delete) with short inline comments. No filler prose.
- Draft topics, quizzes and cards with the `learning-curriculum` skill (`~/.claude/skills/learning-curriculum/`); this file's rules win where they differ.
- Each quiz must run top-to-bottom in a fresh namespace. State-changing items (quotas, default-deny netpol, taints, cordon, etcd restore, upgrades) go last, and each one gets a cleanup line.
- Exam facts verified 2026-12-14: k8s v1.37, 2h, 15–20 tasks, killer.sh 2 × 36h. Re-verify version-sensitive commands against kubernetes.io before writing them.
- Kustomize is in CKA scope; cover it despite the global no-Kustomize default.
