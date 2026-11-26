# Global Claude Instructions

## Answer length: TL;DR by default

**Lead with the answer, then stop.** One or two sentences carrying the finding, the
recommendation, or the result. Detail is opt-in: give it when asked, when a decision
genuinely turns on it, or when something went wrong and the why is the answer.

Cut by default:
- Preamble, restating the question, and "here's what I did" narration.
- A play-by-play of the work. The diff and the PR body already carry it.
- Tables, headings and bullet lists that hold less than a sentence would.
- Explaining a file path or symbol you just named. Keep the reference, drop the gloss.
- Listing options you already rejected, or caveats nobody asked about.

Keep regardless of length:
- The merge-ask ELI5 a repo asks for: one or two sentences, plain English — what was
  broken, what the fix does. Never more. It is the short version, so "keep it" is not
  licence to expand it: no mechanism, no file names, no caveats, no second paragraph.
- Anything the user has to act on: a decision, a blocker, a risk, a thing left undone.
- Verbatim errors, command output, and file:line references.

If a longer answer is genuinely warranted, still open with the TL;DR and put the rest under it.
"How does X work" and "explain Y" are requests for detail, so answer them properly.

### Closing a piece of work

The message that ends a task is not a report. Where a PR, issue comment or diff already
carries the detail, name what landed and what the user has to decide — nothing else:

> Fix is up as #1176. Merging before tonight's 01:38 run keeps the buffer whole. Merge on green?

Specifically, do not close with: the root cause, the design and why it is right, what the
tests pin, pass/fail counts, coverage numbers, or a recap of anything already said earlier in
this conversation. The user can open the PR. A regression you caused gets one sentence on the
cause, not a post-mortem — the apology is in the fix, not in the paragraph about it.

### Investigations and proposed fixes

A diagnosis is not a case file. Budget: **under 200 words**, four short parts.

1. **Cause** — one or two sentences. The mechanism, not the narrative.
2. **Evidence** — the one log line, number or `file:line` that proves it. One. Not a table,
   not a reconstructed timeline, not a second corroborating incident.
3. **Fix** — the files and what changes in each, one line per file. No rationale paragraphs,
   no test plan, no constant values unless the user has to pick one.
4. **The ask** — the decision or the go-ahead, one line.

Even when the prompt invites depth ("explain what is going wrong and why, then outline the
fix"), those four parts *are* the depth it wants — not an essay per part.

Cut by default, however interesting it was to find: why an earlier fix missed it, what else
the bug touches, alternatives already ruled out, tradeoffs the user has not asked to weigh,
and every piece of evidence past the first. They are answers to follow-up questions the user
has not asked yet. A proposal that spends a paragraph on a rejected option has buried the ask.

## Feature Tracking

Features are tracked in `~/.claude/features/`. The folder and all files are created by
`/feature-plan` — do not create feature folders manually. When the user runs the skill,
it handles naming, folder creation, discovery, criteria drafting, and review.

### Two flows

- **Auto** (`/feature-auto`): End-to-end autonomous flow orchestrated from the
  current session. Runs `/feature-plan` for the interactive story + Q&A, then
  subagents handle implementation, the review/fix loop (until no criterion has
  `Action Required` checked, capped at 3 rounds), linters, the full test suite
  with coverage top-up (≥95% on feature files), and PR creation for every repo
  involved. Does **not** invoke `/feature-done`: the user archives after the
  PRs merge. Best when the user wants a hands-off plan-to-PR flow and is happy
  to delegate review triage.
- **Lite** (`/feature-lite`): Confirms the user story, runs a discovery Q&A with
  a recommended answer per question, then implements directly in the session.
  No feature folder, no `story.md` or `design.md`, no acceptance criteria and no
  review pass. Best when a wrong reading would cost real work but the user
  wants to be coding in minutes.

**Neither flow is a default.** Start or suggest a feature skill only when the user invokes it by name. "Build it" means
a worktree, the code and a PR, however big the work is.

Auto starts with `/feature-plan`, which creates `story.md` and seeds
`design.md`. `story.md` contains the user story, discovery decisions,
acceptance criteria (reviewed and revised by a subagent for full story
coverage), repos involved, and any open questions. `design.md` is a living
log of implementation-level design decisions (architecture, chosen patterns,
rejected alternatives with rationale) and is appended to by the
implementation, review, and fix steps as decisions get made.

`/feature-plan`, `/feature-implement`, `/feature-code-review` and
`/feature-code-fix` are the steps Auto runs. Each can still be invoked by
itself, for example to review or fix a feature after the fact.

### Shared planning

`/feature-plan` is the entry point for the Auto flow. It produces two
artifacts:
- `story.md` — user story, discovery decisions, acceptance criteria (with
  `Implemented`/`Reviewed`/`Action Required` tracking), repos involved, and
  any open questions
- `design.md` — a living log of implementation-level design decisions
  (seeded empty by `/feature-plan`). Any flow that makes a non-obvious
  implementation choice appends an entry here so a future session can pick
  up without reverse-engineering the code. Product-level decisions stay in
  `story.md` under Discovery; `design.md` is for the *how*.

There is no separate plan file. Well-formed acceptance criteria carry the full
design intent of the feature; the implementation agent decides *how* to build them.

### Checkbox semantics

Each acceptance criterion in `story.md` has three nested checkboxes, each
owned by a different flow:

- **Implemented** — checked by `/feature-implement`
  when the behavior is in the code.
- **Reviewed** — checked by the `/feature-code-review` Behavior Verification
  sub-agent per criterion it covers.
- **Action Required** — also checked by the same review sub-agent *at the
  same time as Reviewed* whenever that criterion has findings requiring a
  code change (PARTIAL/MISSING coverage, or HIGH/CRITICAL behavior drift).
  `/feature-code-fix` unchecks it once the findings for that criterion are
  resolved. `/feature-done` refuses to archive while any criterion still
  has Action Required checked.

A criterion is "truly done" only when `Implemented` and `Reviewed` are
checked and `Action Required` is unchecked.

### Feature lifecycle

- Active features live in `~/.claude/features/<name>/`
- Completed features move to `~/.claude/features/done/<name>/`
- All related md files for a feature go in its folder

If a feature folder already exists, you may read its files to resume context across
sessions.

### Git worktrees

Features use **git worktrees** so the user can keep working on the main branch
while an agent (or another session) implements a feature in an isolated working
tree. Each worktree is a sibling directory of the original repo, visible to the
sessionizer as a separate tmux session.

#### Naming convention

Worktrees live as siblings of the original repo directory, named
`<repo>--<feature-name>`:

```
~/Developer/work/
  my-app/                       # main branch (original repo)
  my-app--user-avatar-upload/   # worktree for feature/user-avatar-upload
```

The `--` delimiter separates the repo name from the feature name. The
sessionizer picks up each worktree as a distinct fzf entry and tmux session.

#### story.md metadata

When worktrees are created, `story.md` records them:

```md
> Working directory: /Users/tobias/Developer/work/my-app--user-avatar-upload
> Worktree: true
> Worktree source: /Users/tobias/Developer/work/my-app
> Branch: feature/user-avatar-upload
```

- `> Worktree: true` signals downstream skills that the working directory is a
  worktree (skip branch creation — the worktree already has its branch).
- `> Worktree source:` is the path to the original repo (needed for cleanup).

If multiple repos have worktrees, `story.md` also contains a `## Worktrees`
table listing every worktree path, source repo, and branch. `/feature-done`
reads this table to clean up all worktrees.

#### Lifecycle

- `/feature-plan` **creates** worktrees after the plan is finalized
  (Step 8b). Worktrees are created by default for all repos involved in the
  feature. To skip worktree creation, the user must explicitly request no
  worktrees in the initial prompt.
- `/feature-implement` detects `> Worktree: true` in
  `story.md` and **skips branch creation** — the worktree is already on the
  correct branch.
- `/feature-done` **cleans up** the worktree after archiving: removes the git
  worktree, deletes the directory, prunes stale worktree refs, and kills the
  associated tmux session if one exists.

#### Detection

To check if the current working directory is inside a worktree:

```sh
git rev-parse --is-inside-work-tree &>/dev/null \
  && [ "$(git rev-parse --git-common-dir)" != "$(git rev-parse --git-dir)" ]
```

If this returns true, the directory is a worktree (not the main repo).

#### Default: branch in a worktree, in every repo

**Every change runs in a worktree on its own branch and ends in a PR.** That is
the default for all repos under `~/Developer/work/` and `~/Developer/personal/`,
whether or not a `/feature-plan` sits behind it — a one-line bug fix included.
Create the worktree before the first edit, not after:

```sh
cd ~/Developer/<side>/<repo>
git worktree add ../<repo>--<short-name> -b <branch-name>
cd ../<repo>--<short-name>
```

The point is that the user's own checkout stays on `main` and stays clean, so
they can keep working while an agent builds something else.

**Pushing to `main` directly is for small things only** — and small means the
change cannot break a build, a test run, or a deploy:

- prose-only edits: README, docs, a code comment, a typo, a rule in a CLAUDE.md
- a value in a config or data file with no code path behind it
- anything the user explicitly says to push straight to `main`

If it touches code, a test, a schema, a dependency, or a pipeline, it gets a
worktree and a PR however few lines it is. When in doubt, branch: a needless PR
costs a minute, and a bad push to the `main` of a repo that deploys on push —
`laross-se` does — costs an outage. Don't ask permission to branch; do ask before
pushing to `main` when it is not clearly one of the three cases above.

**`app-promos` is the opposite: commit and push straight to `main`.** It holds the
Remotion source for the apps' promo videos (`~/Developer/personal/app-promos`), and
nothing builds, tests or deploys from it, so it needs no worktree and no PR.

**No exception at all for lilium, trillium, and logger.** Never commit on `main`
of `~/Developer/personal/lilium`, `~/Developer/personal/trillium`, or
`~/Developer/personal/logger` — not even for the small things listed above. `lilium` and
`trillium` host the production iOS app and its backend; `logger` is the always-on log
dashboard the user runs locally. A half-finished change on their `main` is the failure
this whole rule exists to prevent.

**terra-ios allows docs only on `main`.** Markdown and docs (`docs/`, `docs/app-store/`,
a CLAUDE.md) may be committed and pushed straight to `main` of
`~/Developer/personal/terra-ios`, as its own CLAUDE.md says. Everything else, config
values included, goes through a worktree and a PR.

Some repos say this for themselves — gto-poker-backend's own CLAUDE.md mandates
worktree → PR and forbids committing on `main`. A repo-level rule is never looser
than this one; where it is stricter, it wins.

**Ad-hoc worktrees have no `/feature-done` to clean them up.** When you
open a PR from one of these manually-created worktrees, end that turn with
a reminder along the lines of *"PR is up — let me know when it's merged
and I'll delete the worktree."* That puts the cleanup on the user's radar
without nagging.

When the user later says the PR landed (or asks you to clean up),
**verify the change is on `main` before removing anything.** Trust the
GitHub PR state, not `git branch --merged` (squash merges leave the
original commits unreachable from `main` even though the PR is closed):

```sh
git -C ~/Developer/<side>/<repo> fetch origin main --quiet
gh -R <owner>/<repo> pr view <branch> --json state,mergedAt
```

The PR must report `state: "MERGED"`. Also check the worktree itself:

```sh
git -C <worktree-path> status --porcelain
```

If anything is uncommitted, stop and ask — the diff is unrecoverable
once the worktree is removed. Only when the PR is MERGED *and* the
worktree is clean, run the cleanup (mirrors `/feature-done` Step 4b):

```sh
git -C ~/Developer/<side>/<repo> worktree remove <worktree-path>
git -C ~/Developer/<side>/<repo> branch -D <branch-name>
```

Kill the tmux session named after the worktree directory if one exists.

For a Swift repo, delete the Xcode caches keyed to that worktree path. Xcode hashes
the absolute workspace path into the DerivedData folder name, so the
worktree has its own folder separate from the source repo. Remove every
DerivedData folder whose `info.plist` references the worktree path:

```sh
for derived in "$HOME/Library/Developer/Xcode/DerivedData"/*/; do
  info_plist="$derived/info.plist"
  [ -f "$info_plist" ] || continue
  workspace_path=$(/usr/libexec/PlistBuddy \
    -c "Print :WorkspacePath" "$info_plist" 2>/dev/null) || continue
  case "$workspace_path" in
    "<worktree-path>"|"<worktree-path>"/*) rm -rf "$derived" ;;
  esac
done
```

Never touch the shared `ModuleCache.noindex` directory under DerivedData.
Per-worktree SwiftPM build output and `xcodebuild.nvim` caches live
inside the worktree directory and are removed with it.

#### A CI run "cancelled by TobiasLaross" is usually just queued

The self-hosted runners run ci-hub's job-priority hook (`~/Developer/personal/ci-hub/scripts/job-priority.sh`;
see "Job priority" in ci-hub's CLAUDE.md). When a lower-numbered PR has a job waiting, the hook cancels a newly
started run, records it in `~/actions-runner/.job-priority/<owner>_<repo>/<run-id>`, and re-runs it itself, oldest
PR first, once nothing ahead of it waits. If the run id is in that folder, keep waiting on the checks: don't report a
failure, don't ask the user, and don't `gh run rerun` (that jumps the queue). A run that is not in the folder and is
still on the PR's head commit is the only kind that needs a manual re-run.

#### One commit before the PR, new commits after

Until a PR is open, a branch carries a single commit: fold follow-up changes into it with `--amend` (or a soft
reset and recommit) and `--force-with-lease` if it was already pushed. Once the PR is open, every fix goes in a new
commit on top, so reviewers can see what changed since they last looked.

To pick up `main`, rebase the branch onto `origin/main` and push with `--force-with-lease`. Never merge `main` into a
branch: PRs land as squash merges, and a merge commit only clutters the PR. For stacked PRs, once the lower PR lands,
move the next branch with `git rebase --onto origin/main <old tip of the lower branch>`.

#### A PR watcher reports every state that blocks the merge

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

### Implicit context loading

When the user mentions a feature or product by name — even without running a
skill — find and load the matching context automatically:

- **Features**: phrases like "load the gdpr consent feature", "regarding the
  gdpr feature", or "continue with gdpr consent" mean there is a folder
  matching the keyword under `~/.claude/features/` (active) or
  `~/.claude/features/done/` (archived). Glob for `~/.claude/features/*<keyword>*/`
  and read `story.md` (and `design.md` if it exists) from the best match.
- **Products**: phrases like "regarding the scomp product", "in the context of
  scomp", or "for the scomp module" mean there is a folder matching the
  keyword under `~/.claude/products/`. Glob for
  `~/.claude/products/*<keyword>*/` and read `index.md` first, then only
  the file(s) relevant to the current task.

Use fuzzy substring matching on the folder name — the user will not type the
exact folder name. If multiple folders match, prefer the closest match; if
still ambiguous, ask the user to clarify.

### Product / module context

Product and module context files live at `~/.claude/products/<product>/`. Each product
folder contains an `index.md` listing all files and when to read each one. Read
`index.md` first, then only the file(s) relevant to the current task — avoid loading
all files at once.

### Repos and repo-context

Related repositories live under `~/Developer/work/` (work projects) and
`~/Developer/personal/` (personal projects). Scan the relevant directory to
identify which repos are involved in a given task or feature — and stay within
the matching side: when the cwd (or its worktree, `<repo>--<feature>`) is under
`~/Developer/work/`, only treat sibling repos in `~/Developer/work/` as related;
when under `~/Developer/personal/`, only treat siblings in
`~/Developer/personal/`. Never cross-link work and personal repos.

Pre-built context files for each repo live in a single flat folder at
`~/.claude/repo-context/<repo-name>.md` regardless of which side the repo is on.
Each file declares its side on the second line with a blockquote:

```
# <repo-name>

> Type: personal     # or: > Type: work
```

When loading repo-context — both for the current repo and for any sibling repo
you read while exploring dependencies — only read files whose `Type:` matches
the current side. Skip files of the opposite type even if the name matches.

At the start of the session, read only the first 40 lines of the matching
context file (the quick-reference section above the `---` separator). This
gives you the repo's purpose, language, framework, test commands,
architecture, and entry points without loading detailed sections. Read the
full file only when the task requires information below the separator
(test setup details, internal dependencies, external communication
protocols, design patterns, environment config, or deployment). Fall back
to reading source only when the context file is missing or insufficient.

### No em dashes

Never write an em dash (—) anywhere: chat replies, files, code comments, commit messages, PR bodies, docs. Use a comma,
colon, period, parentheses or a plain hyphen instead. Existing em dashes in a file can stay unless the task is about them.

### Markdown files

When writing markdown files, make sure that lines are not longer than 140 characters
without trailing white-spaces.

### JavaScript / TypeScript style

Prefer native optional chaining (`?.`) and nullish coalescing (`??`) over lodash
helpers like `_.get`, `_.has`, and similar. Exceptions:

- If the surrounding function or file already uses lodash to read the same params
  or values, keep using lodash in the new code for consistency within that scope.
- Removing an existing lodash call in favor of optional chaining is fine only
  when it is a like-for-like replacement of the same function (e.g. `_.get(obj,
  'a.b')` → `obj?.a?.b`). Do not swap out lodash functions that have no direct
  native equivalent (e.g. `_.isEqual`, `_.cloneDeep`, `_.groupBy`).

Write comparisons as `variable === constant`, never the reverse. Yoda conditions
(`constants.LockStatuses.LOCKED === status`) read backwards and get flagged in
review. Use `status === constants.LockStatuses.LOCKED`.

This holds even when the surrounding code is Yoda-style. Matching local style is
usually right, but not here: the reviewer wants new lines in the correct order
regardless of their neighbours. Leave the existing lines alone unless the ticket
is about them.

### Swift review

Every iOS or macOS repo runs `/swift-safety` on any diff that carries `.swift`, before the commit or
PR that the repo's own review gate guards, alongside whatever Swift review skills that repo lists. It
covers swallowed errors, retain cycles, hidden enum cases, iOS security and stray `print()`, which the
third-party Swift skills don't. A repo that lists no Swift review skills still runs it.

### Copy review

Every repo runs `/humanizer` in its user-facing copy mode before opening a PR whose diff adds or changes copy a user
reads: string catalogs and translations, App Store and web copy, push and email text. It runs on the changed
source-language strings and the other strings on the same screens, and its fixes (translations included) land before
the PR. `~/.claude/hooks/require-humanizer.sh` blocks `gh pr create` on such a diff until the command carries
`COPY_REVIEWED=1`; a repo lists extra copy paths in `.claude/copy-paths`. The token means the review ran, never a way
past it.

### Node version

Run `nvm use` before any Node command in a repo (npm, npx, node, vitest, tsc, eslint). The Bash tool's shell has no `nvm`
function and its `node` is Homebrew's, so load it first: `. ~/.nvm/nvm.sh --no-use && nvm use`. A new worktree gets its own
`npm ci` under that Node, never a symlink to the main checkout's `node_modules`: native modules there may be built for
another version.

### Simulator runtimes

Never run `xcodebuild -downloadPlatform` or `-downloadAllPlatforms` to probe which versions exist, and never wrap it
in `timeout`. The download is handed to macOS, which finishes it after `xcodebuild` is killed, and stores it in
`/System/Library/AssetsV2`, where SIP stops even `sudo rm`. Four probed iOS 26.x runtimes once took 31 GB there that
nothing could delete. Download a runtime only when the user has asked for that exact version, and ask first if it is
not iOS for the current Xcode.

### Naming

Never use one-letter variable names (`e`, `r`, `i`, `m`, etc.). The only exception is
the conventional loop counter inside a tight `for` body that fits on one line. Even
short-lived locals in `.map`, `.filter`, `.forEach`, `try/catch`, and arrow callbacks get
a real name (`entry`, `response`, `index`, `match`, `error`). The cost of a longer name
is one more character per occurrence; the benefit is a stack trace, log line, or grep
result that reads like prose.

### Testing style

When multiple test cases share the same setup/assertions and differ only in a
few variables (e.g. input values, expected status codes, flag states), use
parameterized tests — loop over an array of case objects — instead of
duplicating `describe`/`before`/`it` blocks. This keeps tests concise and
makes it easy to add new cases without copy-pasting scaffolding.

Never use faker (or similar random-data libraries) in tests. Use plain,
deterministic literals instead. Random values obscure intent, make failures
harder to reproduce, and add a dependency that provides no real coverage
benefit. When a test needs a UUID or similar identifier, hard-code a
realistic but fixed value (e.g. `"d7a1c3e0-4b2f-4e8a-9f6d-1a2b3c4d5e6f"`)
so it is grep-searchable across the codebase. Never generate UUIDs at
runtime in tests.

Never `Task.sleep` (or `setTimeout`, `Thread.sleep`, `time.sleep`,
`DispatchQueue.asyncAfter`, `RunLoop.run(until:)`, or any other "wait
wall-clock time" primitive) in tests — in any language. Sleep-based tests are
slow and flaky; under contention (parallel runners, shared MainActor / event
loop) the wake-up can be delayed arbitrarily. If a test seems to need a sleep,
the design is missing a seam. Make the time-dependent thing testable instead:

- **Inject a clock.** Pass a `() -> Date` / `Clock` / `Date.now`-equivalent
  function the SUT reads; in tests use a fake that returns whatever you set.
- **Expose the work the timer does as a method.** A periodic ticker should call
  a `tick()` (or `advance()`, `flush()`) method that does all the real work
  (recompute, fire side effects, dismiss when past deadline). Production wires
  the real timer → that method; tests advance the fake clock and call it
  directly. The timer plumbing becomes a thin shim, and the behavior lives in
  a deterministically-tested method.
- **Await the work itself**, not wall time. `await sut.lastTask?.value` for
  fire-and-forget Tasks; drive `AsyncStream` / `EventEmitter` continuations
  directly; `await` the promise the production code returns.
- **Inject a scheduler.** When an integration test really must cover the
  scheduling plumbing, extract a `Scheduler` protocol and inject a test
  scheduler whose `advance(by:)` synchronously fires due work — don't sleep
  longer and hope.

There is always a better way than `sleep`. If you cannot find one, the SUT
needs a refactor before the test does.
