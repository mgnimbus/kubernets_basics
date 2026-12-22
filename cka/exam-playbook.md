# Exam playbook

Back to: [Progress](progress.md) · [00 Terminal speed](00-terminal-speed.md) · [Troubleshooting method](troubleshooting-method.md)

How to spend the 120 minutes. Read it before killer.sh #1, use it there, and correct it after each attempt.

**Facts** (LF FAQ, checked 2026-12-22): the CKA runs Kubernetes **v1.37**. v1.38 was released on 2026-12-16, and the exam follows a release within about 4–8 weeks, so expect the switch between 13 January and 10 February 2027. Check again when you book. From the 2026-12-14 check: 2h, 15–20 tasks, killer.sh 2 × 36h.

## Pacing

| Tasks | Average per task | Reserve |
|---|---|---|
| 15 | 7 min | 15 min |
| 17 | 6 min | 18 min |
| 20 | 5 min | 20 min |

- **Set a target before you start a task:** 3–4 min for "create X", 6–8 min for a fix, 10 min for etcd restore or a kubeadm upgrade.
- ⚠️ **Skip at 2× the target.** Flag the task, write one line in the notepad (host, what's done, what's missing), and move on. Unfinished work can still earn part of the marks.
- Look at the clock after every fifth task. After 10 of 17 tasks you should have about 55 min left.

## Order

1. **First pass, all tasks.** If the tasks show weights, take the heaviest first. If not, go in order. Skip on sight anything you can't plan in 30 seconds.
2. **Second pass, flagged tasks,** heaviest or closest to done first.
3. **Last 10–15 min: verify pass.** No new work.

Tasks that restart the apiserver or drain a node take waiting time. Start them, then read the next task while they settle.

## Every task, the same way

| Step | Do |
|---|---|
| 1 | Read the whole task. Note the host, the namespace, the exact names, and any file you must write |
| 2 | `ssh` to the host from the task text; `hostname` to confirm |
| 3 | If the task names a context: `k config use-context …`, then `k config current-context` |
| 4 | [Per-host routine](00-terminal-speed.md#every-shell-the-per-host-routine): export `$do` and `$now` |
| 5 | Generate, edit, apply. For a fault, climb the [ladder](troubleshooting-method.md#the-ladder) |
| 6 | Run a verify command that shows the outcome the task asks for |
| 7 | `exit` back to `base` |

## Safety

- ⚠️ Wrong host or namespace is the most expensive mistake, because nothing tells you. Pass `-n` every time.
- Back up a file before you edit it, outside `/etc/kubernetes/manifests/`: `sudo cp <file> /root/`.
- Copy names from the task text. Don't retype them.
- After editing an apiserver manifest, wait until `k get no` answers before you leave the host.

## Final verify pass

Go through the tasks in order, about 30 seconds each:

| Task type | Check |
|---|---|
| object created | `k get <kind> <name> -n <ns>`: right namespace, name, image, labels |
| Deployment changed | `READY` and `UP-TO-DATE` both at the wanted number |
| Service, Ingress, Gateway | a request from a throwaway pod, or `curl` |
| NetworkPolicy, RBAC | one case that must work and one that must not (`k auth can-i … --as …`) |
| output written to a file | `cat` it: right path, right content, no extra header |
| node or control plane | `k get no` all `Ready`, `k get po -n kube-system` all `Running` |

## Mixed timed sets

Practice in switching topics, which single quizzes don't give. Both are in the [tracker](progress.md#topic-tracker): set A after topic 05, set B after topic 09.

- **6 tasks in 45 min**, one timer, docs allowed, no course files.
- Pick them from quizzes you've already passed: roll or shuffle, at most two from the same topic, at least two that you missed the first time. Include one break/fix case.
- Use this playbook: targets, skipping at 2×, a verify pass in the last 5 min.
- Score a task only if its verify command proves it. 5 of 6 or better is on track. Log it in the quiz log as "Mixed A" or "Mixed B".

## killer.sh

- You get two attempts, 36h of access each. It's harder than the exam, so a low first score is normal.
- **Attempt #1** (after topic 13): sit the full 2h with this playbook, without pausing. Then use the rest of the 36h to redo every task you missed.
- **Attempt #2** (after 15 and the weak-spot review): the same. This score is the one that counts for readiness.
- After each one, write down where the time went, which tasks you skipped, and which rule here you broke. Then change this file.

| Attempt | What cost time | Rule to change |
|---|---|---|
| #1 | | |
| #2 | | |

## Taper (the last days)

- No new topics. Skim all flashcards daily, redo missed quiz items, one upgrade and one etcd restore for speed.
- Last evening: per-host routine and vim drills only.
- Exam day: ID and room check early, run the system check on the machine you'll use, and close everything else.
