---
name: label-burndown
description: >-
  Works through every open GitHub issue with a given label in the current repo: groups the issues, builds each group in
  its own worktree with a background agent, merges the PRs on green CI, closes the issues and cleans up. Run only when
  the user types /label-burndown, because it starts many agents and merges to main.
argument-hint: "<label> [owner/repo]"
disable-model-invocation: true
---

# Label burndown

Arguments: $ARGUMENTS

You coordinate: plan the groups, brief the builders, merge, and clean up. Builders write all the code. Each repo's
`CLAUDE.md` is the authority on claiming, worktrees, checks, review skills, screenshots and merging, so follow it and
don't repeat its rules here or in the briefs.

## 1. Plan, then ask once

The repo is the one in the arguments, otherwise the current one. Read its `CLAUDE.md`. If it says issues are tracked in
another repo, list them there.

```sh
gh issue list -R <owner/repo> --label <label> --state open --limit 200 --json number,title,labels,assignees,body,comments
```

With no label given, show the repo's labels and ask. Refuse `in-progress`, `duplicate`, `invalid` and `wontfix`.

Sort the issues:

- **Taken:** labeled `in-progress`, assigned, or already being built. Check open PRs that mention the issue, remote
  branches and local worktrees, in every repo it touches. Leave these alone.
- **Partly done:** a merged PR that mentions the issue already built some of it. Only the rest is left to build.
- **Needs a decision:** the outcome depends on a product call the issue doesn't record. Ask it as a question with a
  recommended answer, and plan the group as if the answer is yes.
- **Needs the user's hands:** can't be finished or checked here, because it takes a real device (camera, sensors, haptics, a
  real purchase), a signing step or a simulator that isn't installed. Build it, but don't merge it.
- **Too big:** more than one PR's worth of work in a repo. Propose how to split it, or leave it out.
- **Ready:** everything else.

Group the ones to build. Issues that change the same files go in one group, with one builder and one PR per repo. Don't
put unrelated issues together just to have fewer PRs. Then order the groups: those that share a file run one after the
other, and a backend change ships before the app change that needs it. String catalogs and a checked-in `project.pbxproj`
are shared by almost everything in an app, so small overlaps there are fine and get fixed with a rebase.

Show the user the groups, the order, what you are leaving out and why, and the questions. Ask for one go-ahead that covers
your recommended answers, building, and merging to `main` on green CI. Name each repo where merging deploys. Then wait. An
issue whose question the user leaves open is left out.

The go-ahead replaces the per-PR merge question in the repo's `CLAUDE.md`. The plain-English summary that goes with that
question moves to the final report. It does not replace a visual approval: see section 3.

## 2. Build

Claim a group's issues just before starting it, as `CLAUDE.md` says, and check again that no PR or branch has appeared.

Start one background general-purpose agent per group. Run at most 3 at a time, and at most 2 that build Swift or Rust,
since more than that starves the Mac of memory. Track the groups in a task list if you have one. The brief:

> Build one change and open a PR. You are working for a coordinator, not directly for the user.
>
> **Issues:** `<owner/repo#a, #b>`. Read each in full, including comments. **Decided already:** `<decisions>`.
> **Repos:** `<absolute paths>`.
>
> 1. Read the repo's `CLAUDE.md` and follow it: worktree off fresh `origin/main`, tests, checks, review skills,
>    screenshots, copy rules. The issues are already claimed.
> 2. If a PR or branch for these issues already exists, stop and return `TAKEN` with the link. If the work needs a
>    product decision the issues don't answer, stop and return `BLOCKED` with the question and your recommendation.
> 3. Build everything the issues ask for, with tests, including work they call for in other repos, such as a backend
>    route or a test scenario. Each repo gets its own worktree and PR. If a change would go live as soon as it is pushed,
>    such as a user guide, commit it on a branch, don't push it, and return the branch.
> 4. Check the finished diff against every issue, one requirement at a time. Then run `/code-review medium` on it, as well
>    as the review skills `CLAUDE.md` lists, and fix what they find.
> 5. Open the PRs. Only the last one to merge says `Fixes #a` (`Fixes <owner/repo>#a` when the issue lives in another
>    repo). Earlier ones say `Part of`, so the issue doesn't close half done.
> 6. Do not merge, and do not wait for CI. If you find other work that is needed, report it instead of building it.
>
> Return: status (`READY`, `NEEDS USER`, `TAKEN` or `BLOCKED`), PR links and their merge order, the worktree paths, the
> paths of any screenshots, one plain sentence on what changes for the app's users, what you verified and how, and
> anything not done.

## 3. Merge

You do all the merging, one PR at a time. Load the `pr-watcher` skill before waiting on checks.

When a builder returns, look at the PR itself rather than trusting the summary: it exists, it covers each issue, and it
has the evidence `CLAUDE.md` asks for. If it changes what is on screen and `CLAUDE.md` wants the user to approve that, send
them the screenshots and carry on with other groups until they answer. Then:

- **Checks pass:** squash-merge without `--auto`. Confirm the PR is `MERGED` and its issues are closed, close any that
  didn't close themselves, remove `in-progress`, and delete the worktree and branch as `CLAUDE.md` says.
- **A check fails, the branch conflicts or something is missing:** send it back to the same builder with `SendMessage`, so
  it keeps its context. After two failed attempts, leave the PR open and the issues claimed, and report it.
- **The builder stopped without a PR:** message it to continue. If it can't, start a new one on the same worktree and tell
  it to finish what is there, not start over.
- **Needs the user:** leave the PR open and the issues claimed.
- **An unpushed change that goes live on push:** push it when the feature reaches users. For an app, that is the release,
  so list it in the report instead.
- **Blocked or taken:** remove `in-progress` if you added it, and keep the question for the report.

Start the next group as soon as a slot is free and the groups it depends on have merged. When a builder reports needed
follow-up work, file it as an issue. Add it to this run only if an issue in the run can't be finished without it.

## 4. Finish

List the label's open issues again: only the ones you left out, parked or blocked should remain. Remove any claim,
worktree or branch this run left behind, except those of a PR that is still open or a change still waiting to be pushed.
Check that each main checkout you used is clean and on its default branch.
Never touch other sessions' issues, branches or worktrees.

Report briefly: one plain sentence per merged change, what is still open and why, and one question covering the PRs that
need the user and any decisions left.
