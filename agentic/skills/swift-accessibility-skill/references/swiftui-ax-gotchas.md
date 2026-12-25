# SwiftUI accessibility-tree rules shared by every app

These apply in every repo. Where a repo's own CLAUDE.md or convention file says something different, the repo wins.

## The two-modifier contract

Check this only in repos whose CLAUDE.md asks for it, or whose views already follow it. Elsewhere, a missing label is still
a finding, but a missing identifier is not.

Every `Button`, `TextField`, `SecureField`, `Toggle`, `Picker`, `Stepper`, `Slider`, view with `.onTapGesture`, and view
with the `.isButton` trait carries both. A missing label is a Blocker. A missing identifier is High: the control can't be
tested, but VoiceOver still works.

1. **A label:** what the control is, in plain English ("Email", "Save note"). It matters most for icon-only buttons and for
   `TextField`s with `prompt:`, which get no automatic label. SwiftUI already takes a label from a `Button` title or a
   single `Text` child, so an explicit one there is not needed.
2. **`.accessibilityIdentifier("namespace.elementName")`:** a stable handle for UI tests and simulator tooling. It is not
   localized and survives copy edits. Tooling finds controls by identifier, so a control without one can't be tested.

Take the prefix from the repo: its CLAUDE.md lists the namespaces, and neighbouring views show the ones in use. Invent a new
prefix only for a new surface.

## A container identifier swallows its children: High

`.accessibilityIdentifier(...)` or `.accessibilityElement(children: .combine)` on a container that holds buttons collapses
the children, so their ids and labels stop being listed. When the container needs an id too, use
`.accessibilityElement(children: .contain)`. Check every identifier on a `VStack`, `HStack`, `ZStack` or row that wraps
tappable children.

## `.keyboard` toolbars don't reach the accessibility tree: High

Buttons in `ToolbarItem(placement: .keyboard)` or `ToolbarItemGroup(placement: .keyboard)` show on screen, but iOS exposes the
whole bar as one empty `Toolbar` group, so their identifiers are never listed. A bar with conditional content
(`if isFocused { ... }`) can also stay empty for good on a physical device.

Fix both by pinning the bar as an ordinary view with `safeAreaInset(edge: .bottom)`.

## A visual-only screen needs a non-visual equivalent: Blocker

On a map, sky view, canvas, chart or other drawn surface, check that everything a sighted user can find, answer or select
there can also be done with VoiceOver, for example through `.accessibilityChildren`, `.accessibilityRepresentation`, custom
actions or a list alternative. A label on the canvas as a whole is not enough when the content inside it is the task.

## Checking live with idb

idb exposes `.accessibilityIdentifier` under the JSON key **`AXUniqueId`**. There is no `AXIdentifier` key: a tool looking
for it falls back to the localized `AXLabel`, which breaks in another language.

```sh
idb ui describe-all --json | python3 -c "import sys,json; \
  [print(entry.get('AXUniqueId'), '|', entry.get('AXLabel'), '|', entry.get('frame')) \
   for entry in json.load(sys.stdin) if entry.get('AXUniqueId')]"
```

If an id from the source is missing here, suspect one of the two swallows above before a typo. Three gaps are limits of
`describe-all` itself, not bugs, and VoiceOver still reaches the elements:

- A navigation bar with two or more items shows up as one childless `Group`.
- A presented sheet is missing entirely.
- A `Toggle` is one element covering its label and switch, so a tap at the center of its frame does nothing.

Confirm these with `idb ui describe-point`, and never restructure a view or remove an identifier to work around them. More in
`~/.claude/references/idb-ax-debugging.md`.
