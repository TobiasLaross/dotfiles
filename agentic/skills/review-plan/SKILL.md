---
name: review-plan
description: >-
  Reviews an implementation plan against the real code before anything is built, with 3 reviewers in parallel:
  feasibility and performance, architecture and existing patterns, and failure cases (security, abuse, edge cases worth
  testing). Returns one merged list of findings, most severe first, and updates the plan. Use when asked to review,
  check or poke holes in a plan. For code that is already written, use /code-review.
argument-hint: "[plan file, or a description of the plan]"
allowed-tools: Read, Grep, Glob, Bash, Edit, Agent
---

# Plan review

Arguments: $ARGUMENTS

The findings that change a plan come from checking its claims against the code: a gate that lives in two repos, a
timestamp nobody stores, a written rule the plan reverses. General advice that would fit any plan is noise.

## 1. Write one brief

Find the plan: the file or text in the arguments, otherwise the latest plan in this conversation. If there is none, ask
and stop.

Look at the code just enough to point the reviewers at it, then write a brief to a file in the session scratchpad:

- **Plan:** the full text, unedited, or the path if it is a file. Number the steps if they aren't numbered.
- **Repos:** the absolute path of every repo the plan touches or depends on, each with its stack in one line. Include a
  sibling that shares data or rules with the changed one, even if the plan doesn't mention it.
- **Conventions:** paths to each repo's `CLAUDE.md`, its ADRs or design docs, and `~/.claude/repo-context/<repo>.md`,
  where they exist.
- **Starting points:** the files and symbols the plan depends on, marked "verify, don't trust".
- **Scale and constraints:** number of users, released clients that can't be updated, anything the user has ruled out.
  Reviewers need this to judge severity.

Leave out your own opinion of the plan and any problem you already suspect. Keep those to compare with the findings.

## 2. Start 3 reviewers in parallel

Start all three in a single message with the Agent tool, `subagent_type: "general-purpose"`. Give each the shared prompt
followed by its own focus.

Shared prompt:

> Read the brief at <absolute path>, then review its plan. Check the plan's claims and assumptions by reading the code,
> including every repo the brief lists. This is read-only work: do not edit files, build, run tests, create branches or
> start subagents.
>
> Report only what would change the plan. For each finding give: a severity, the plan step it concerns, what goes wrong,
> the `file:line` that shows it, and the change you would make to the plan. Say so when something is inferred rather than
> read. Judge severity at the scale in the brief:
>
> - CRITICAL: the plan fails its goal, or causes data loss, a security hole or an outage
> - HIGH: a real problem that is much cheaper to fix in the plan than in the code
> - LOW: worth knowing, fine to settle while building
>
> Most severe first, under 500 words. If there is little to find, say so instead of padding.
>
> Your focus:

Focus 1, **feasibility and performance**:

> Will this work as described? Look for wrong assumptions about the code, APIs or libraries, missing steps, data the plan
> needs that nothing stores, other places that read or compute the same thing, and rollout order across repos and
> already released clients. Then check cost at the brief's scale: repeated queries, missing indexes, work on the main
> thread.

Focus 2, **architecture and existing patterns**:

> Does this fit the codebase? Read the conventions in the brief, then find 2 to 4 existing features like this one and
> compare. Look for documented rules or decisions the plan reverses without saying so, existing mechanisms it should
> reuse, existing names or types it would overload with a second meaning, logic put in the wrong layer or repo, and
> abstractions it doesn't need.

Focus 3, **failure cases**:

> How does this break or get abused? Look for missing authorization, untrusted input, exposed data and ways around a
> limit or paywall. For every rule the plan adds, check where it is enforced: if only the client does it, say what the
> server still accepts from an old or modified client, even if the plan calls that gap acceptable. Then walk through the
> states the plan doesn't mention: unknown or not yet loaded, offline, a second device, reinstall, an old client,
> repeated or reversed transitions, boundary times, partial failure. Report the ones the plan gets wrong. End with up to
> 8 tests that matter most, one line each: the setup and the expected result.

Wait for all three. If one fails, retry it once. If it fails again, say which focus is missing from the review.

## 3. Merge

- Combine findings with the same cause into one, and keep the clearest `file:line`.
- Check the code yourself for every CRITICAL, and wherever two reviewers disagree. Drop what doesn't hold up.
- Correct severities that don't fit the scale in the brief.

## 4. Update the plan

Work each finding into the plan unless it is wrong, not worth its cost, or needs a decision from the user. Add the tests
that matter to the plan too.

If the plan is a file, edit it. If it only exists in the conversation, show the updated plan after the report. A change
to what the product does, or to something the user has already decided, is theirs to make: ask, don't edit it in.

## 5. Report

1. **Verdict:** ready to build, ready with the changes made, or needs a rethink, and why in a sentence or two.
2. **Findings:** one list, most severe first. One or two lines each: severity, the problem, `file:line`, and what changed
   in the plan. Group the LOW ones into a single line.
3. **Rejected:** only findings you left out of the plan on purpose, with the reason. A rejected CRITICAL goes first, in
   bold, since the user is accepting that risk.
4. **Your call:** the decisions the user has to make, each with your recommendation.

Leave out empty parts. Do not start building: the user gives the go-ahead.
