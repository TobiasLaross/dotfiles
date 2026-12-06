---
name: pr-watcher
description: Rules for a background loop that waits on a pull request's checks to merge it, or to report when it can merge. Use before writing or arming any watcher or poll on a PR (gh pr view, statusCheckRollup, "merge on green", "wait for CI", "tell me when it's green"), including a stack of PRs, in any repo. It covers conflicts that never start CI, zsh word-splitting traps, superseded CANCELLED runs and stacked PRs left conflicted by a rebase.
---

# PR watcher

A background loop that waits to merge a PR has missed both a conflict and a green run, in two ways. Build it so it
can't:

- **Check the conflict first.** Each poll reads `gh pr view <n> --json mergeable,statusCheckRollup` and stops on
  `CONFLICTING` before looking at checks. A conflicted PR never starts CI, so "wait until the checks finish" waits
  forever. Stop too when no check has started 5 minutes after a push, and on any failed check. An empty check list is
  never "still pending".
- **Parse fields with `read`, never `set -- $out`.** The Bash tool's shell is zsh, which does not word-split an
  unquoted variable, so `$1` holds the whole line and every comparison silently fails. Use
  `IFS=$'\t' read -r mergeable pending failed total <<< "$out"`. The same trap hits any `for word in $var` loop.
- **Prove the loop before backgrounding it.** Run one iteration in the foreground and print the parsed fields. A
  watcher whose conditions can't match looks exactly like one that is waiting.
- **Main moves while CI runs.** Parallel agents merge often, so on a conflict rebase the branch onto `origin/main`,
  retest, push with `--force-with-lease` and re-arm the watcher, rather than reporting back and waiting.
- **A stack is watched whole.** Rebasing a lower PR's branch (onto `main` after the PR below it lands) rewrites the
  commits the next PR sits on, which leaves that PR `CONFLICTING` against its base. A watcher on the lower PR never sees
  it: on 2026-11-24 one watched terra-ios #1060 while #1061, stacked on it, sat conflicted until the user noticed.
  Right after any rebase of a branch another PR is based on, move that PR with
  `git rebase --onto origin/<lower branch> <old tip of the lower branch>`, push, and check its `mergeable`. Then poll
  every open PR in the stack, not just the next one to merge.
- **Judge the latest run of each check.** A force-push cancels the run in flight, and the rollup keeps that
  `CANCELLED` entry beside the new run's. Reduce it first (`.statusCheckRollup | group_by(.name) | map(last)`), or
  the watcher stops on a "failure" that was only superseded.

- **A run "cancelled by TobiasLaross" is usually queued, not failed.** See the CLAUDE.md note on ci-hub's job-priority
  hook: if the run id is in `~/actions-runner/.job-priority/<owner>_<repo>/`, keep waiting and never `gh run rerun`.
