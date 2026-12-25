# Lilium / BookNotes conventions

Read this only when the code being audited is in the lilium repo. It adds to `swiftui-ax-gotchas.md`, and wins where they
disagree. Its colors and namespaces mean nothing in the other apps.

## Identifier namespaces

`groups.*`, `settings.*`, `groupDeck.*`, `captureTIL.*`, `tilCard.*`, `library.*`, `auth.*`,
`feed.*`, `bookClubChapters.*`, `practice.*`, `groupDetail.*`, `suggestions.*`, `manualBook.*`,
`bookBrowse.*`, `quiz.*`, `import.*`, `userProfile.*`, `groupComments.*`, `bookSearch.*`,
`banner.*`, `groupDiscussion.*`, `linkedEditions.*`, `export.*`, `club.*`, `chapterPost.*`,
`bookDetail.*`, `readingListImport.*`, `profile.*`, `migration.*`, plus cross-cutting
`paywall.*`, `onboarding.*`, `nav.*`.

Identifier style: `surface.elementName` in lowerCamel, e.g. `captureTIL.saveButton`,
`tilCard.deleteAlertConfirm`. Note the **capture surface uses `captureTIL.*`** (renamed from
the old `createTIL.*`).

## `.keyboard` toolbars

Already moved to `safeAreaInset`: `ClozeKeyboardAccessoryBar` and `TILMarkdownKeyboardToolbar` (through
`MarkdownEditorAccessoryBar`). Still on `.keyboard`, and worth flagging only if a test scenario must drive them: the static
single-button Done bars (sign-in, sign-up, book search, manual book entry). Background: #776.

## Velvet color and contrast traps: High

The design system has two user-picked themes; tokens are asset-backed
(`Color.velvetGold`, `velvetParchment`, `velvetListRow`, `velvetCardBase`, `velvetInk`, …).
Accessibility-relevant traps:

- **Inside the always-purple TIL card**, foreground must be `Color.velvetParchmentFixed`
  (non-adaptive cream) or `Color.velvetGold`. **Never** `velvetInk` / `Color.primary` / any
  system-adaptive color there: they flip to dark-on-purple and tank contrast.
- **Tappable containers** (buttons, chips, rows, inputs) fill with `Color.velvetListRow`.
  The old recipe `velvetParchment.blended(with: .black, amount: 0.04–0.06)` is invisible in
  dark mode: flag it.
- Don't force a theme per-view (`.preferredColorScheme(.light)`,
  `.toolbarColorScheme(.light, …)`): it breaks the user's chosen appearance.
- Don't drop system-themed controls (`.pickerStyle(.segmented)`, default `Form`/`List` chrome)
  onto velvet surfaces: they bring colors that fight the palette and can lose contrast.

## Live checks

The shared matcher `ax.py` (used by `shots.sh tap-label`, `wait-label` and `tap-tab`) matches `AXUniqueId` first, so
navigate by the dot-namespaced id.
