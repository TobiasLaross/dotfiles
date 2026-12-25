---
name: swift-accessibility-skill
description: >-
  Audits SwiftUI accessibility in any iOS or macOS app against Apple's Human Interface Guidelines and the repo's own
  conventions (such as a label and a dot-namespaced identifier on every interactive element). Reports findings with
  file:line, severity and a concrete fix, and offers to apply them. Covers VoiceOver, Dynamic Type, 44pt touch targets,
  color and contrast, Reduce Motion, drawn surfaces such as maps and canvases, and controls that never reach the
  accessibility tree, with an optional live check on the simulator. Use this whenever the user wants to check, audit or
  improve accessibility, a11y, VoiceOver or Dynamic Type for a SwiftUI view, screen or diff, even phrased as "is this
  screen usable with VoiceOver?", "did I miss any accessibility labels?" or "check the new sheet for a11y". Also use it
  after building or restyling any SwiftUI view, since the compiler can't see missing labels, clipped text or small tap
  targets. Do NOT use it for backend code, copy or localization review, or general SwiftUI correctness (use swiftui-pro).
argument-hint: '[files, a directory, or "the diff" — defaults to the current diff]'
allowed-tools: Read, Edit, Grep, Glob, Bash
---

# SwiftUI accessibility audit

Audit SwiftUI code so a VoiceOver, Switch Control, Voice Control, or Dynamic Type user can
actually operate it, and so UI tests and simulator tooling can drive it. Read these before judging. They
carry the *why* behind each rule, so you can reason about borderline cases instead of pattern-matching:

1. `references/hig-rules.md`: Apple's rules, the same for every app.
2. `references/swiftui-ax-gotchas.md`: the label and identifier contract, and how SwiftUI loses controls from the
   accessibility tree.
3. **The repo's own rules:** the accessibility section of its `CLAUDE.md`, and its design-system doc if it has one. They
   set the identifier namespaces, the color tokens and any app-specific requirement, and they win over 1 and 2.
4. `references/lilium-conventions.md`: only when the repo is lilium. Never apply its colors or namespaces to another app.

The goal is real findings a real assistive-tech user would feel — not a lint dump. A clean
build proves nothing here: the compiler never sees a missing label, a clipped frame at AX5
text, an undersized tap target, or a color-only state.

## 1. Establish scope

- Default (no argument, or "the diff"): the changed Swift files — `scripts/a11y_scan.py --diff`.
- A path/directory: audit those files.
- A whole surface ("the Groups screens"): glob the matching views.

Audit only SwiftUI view code (`.swift` files with view bodies). Skip tests, mocks, and
non-view types. Read the parent and direct child views too: labels, hit areas, colors and motion
handling often live there. For a reusable component, check the call sites as well, since callers
often have to pass the identifier or label. If a named file doesn't exist, look for it with
`git log --all --oneline -- '*<Name>*'` and say what happened to it.

## 2. Run the candidate finder

```sh
python3 <this skill's folder>/scripts/a11y_scan.py <paths|--diff>
```

Run it from the root of the app's repo.

This is a **heuristic pre-filter, not the verdict.** Regex can't see Swift types or view
composition, so each hit is a *candidate*: a child view may already supply the label, a small
frame may not be the tap target, an `Image` may be decorative. Treat the output as a checklist
of sites to open and confirm — never report a scanner hit as a finding without reading the code
around it. The scanner's value is coverage (nothing interactive slips past) and a starting map.

It flags: icon-only buttons with no label (A11Y001), `.onTapGesture` without the button trait
(A11Y002), hardcoded font sizes (A11Y003), sub-44pt frames near controls (A11Y004), `.keyboard`
toolbars (A11Y005), interactive elements with no identifier (A11Y006), and duplicate identifier
literals across the scanned files (A11Y007). A11Y007 is a *candidate* like the rest: the same id
on two mutually-exclusive screens (sign-in vs sign-up) is usually fine; the real bug is the same
id within one screen, or shared between a reusable component and a live call site — there the
bots match the wrong element.

## 3. Read and judge each candidate, plus what the scanner can't see

Open each flagged site and the views in scope. Confirm or dismiss each candidate, and check the
things regex misses — these need eyes on the code:

- **The two-modifier contract** (swiftui-ax-gotchas.md): every interactive element has BOTH a
  label and a dot-namespaced identifier. Confirm the prefix is one this repo uses for the surface.
- **Drawn surfaces** (swiftui-ax-gotchas.md): a map, sky, canvas or chart where the task depends on
  seeing it needs a VoiceOver way to do the same thing.
- **Label accuracy**: follow the control's action and check that the label says what it really does.
  A label that names the wrong result is as bad as a missing one.
- **VoiceOver semantics** (hig-rules.md §1): state exposed not just drawn, decorative images
  hidden, compound rows grouped — and the **container-collapse** trap (an id or `.combine` on a
  container that holds buttons swallows their ids).
- **Dynamic Type** (§2): fixed heights around text, layouts that won't survive AX5.
- **Touch targets** (§3): confirm a flagged small frame is really the hit area.
- **Color & contrast** (§4): color-only state; adaptive colors on a surface that doesn't adapt, and
  the reverse.
- **Reduce Motion** (§4.3): big animations with no degraded path.
- **Reachability & duplicate ids** (A11Y007 + a quick check): for a reusable component, grep the
  repo for its type name (`grep -rn "<TypeName>(" --include='*.swift' .`) — if it has no call site it's dead code,
  and the fix is to delete it, not to decorate it; say so instead of filing a11y findings against
  it. Confirm each A11Y007 duplicate: same id within one screen, or shared between a component and a
  live path, means the bots can match the wrong element — flag it; the same id on two screens that
  never coexist is fine.

When you add labels/identifiers to a view, also fix nearby interactive elements missing them —
but don't fan out into unrelated files just to add coverage.

### Precision — what NOT to flag

The skill's edge over a generic review is restraint: a report full of non-issues trains the user
to ignore it. Before writing a finding, make sure it would actually hurt a real assistive-tech
user. Common false alarms to suppress (the scanner will surface some of these as candidates — your
job is to dismiss them):

- **A fixed foreground (`.white`, a non-adaptive token) on a background that is also fixed.** That's
  the *correct* choice there. Recommending `Color.primary` for it would introduce the bug.
- **A `Button` whose label comes from a `Text` child or the highlight/title content.** SwiftUI
  derives the VoiceOver label from it, so an explicit `.accessibilityLabel` isn't needed, unless the
  repo's CLAUDE.md asks for one on every button.
- **Decorative images already `.accessibilityHidden(true)`**, and small frames on decorative
  shapes (an 8pt badge dot) that aren't the tap target.
- **A static `.scaleEffect`/`.offset` with no animation.** Reduce Motion is about *animations* —
  a constant transform isn't motion, so it isn't a Reduce Motion finding.
- **`.font(.system(.body, design: .serif))` and friends** — that's a *semantic* style with a
  design, which scales. Only a literal `.font(.system(size: 17))` breaks Dynamic Type.

## 4. Optional — verify live on the simulator

Offer this when identifiers/AX-tree reachability is the concern (the `.keyboard` and
container-collapse gotchas only show at runtime), or when the user asks to confirm on device.
It needs a running sim with the screen reachable. Use only the simulators the repo's docs allow. Follow "Checking live with idb" in
`references/swiftui-ax-gotchas.md`: dump `idb ui describe-all --json` and confirm each id you
expect appears under `AXUniqueId`. That section also lists the elements `describe-all` can't show even
when they work, so rule those out before reporting a missing id.

This drives the simulator — respect the screenshot/agentic-testing hygiene in the repo docs and
don't collide with a running regression. Skip it for a pure source audit.

## 5. Report

Group findings by file, ordered by severity (Blocker → High → Medium → Low). For each:

```
### <file>:<line>  [<Severity>]  <rule>
What: <the problem, one line>
Why:  <who is affected and how — VoiceOver/Dynamic Type/motor/color-blind user>
Fix:  <concrete SwiftUI change, with the exact modifier/identifier to add>
```

Open with a one-line tally (e.g. "3 Blocker, 2 High, 1 Medium across 4 files"). If a screen is
clean, say so plainly — don't invent findings to fill the report. Note anything that needs the
live pass to confirm.

Severity meanings: **Blocker** = assistive-tech user can't operate/perceive it; **High** =
degraded for a real setting (clips, mis-announced, hard to hit); **Medium** = unclear state or
grouping; **Low** = polish. Definitions in hig-rules.md.

## 6. Offer to fix

After the report, ask whether to apply the fixes. The mechanical ones (add a missing
identifier/label, enlarge a hit area, swap a hardcoded font for a semantic style) are safe to
batch. The judgment ones (regrouping for VoiceOver, restructuring a `.keyboard` toolbar into a
`safeAreaInset`) are worth confirming first. Per repo rules, code changes go in a worktree, not
on `main` — if the user wants the fixes applied, set that up. If a fix changes what's on screen,
the change still needs a screenshot to verify (the type-checker can't see it).
