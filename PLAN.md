# Blurt — Text Expander

Blurt is a native macOS menu bar app. It saves snippets and expands them while you type in any text field. Each snippet is a trigger and a body.

Target macOS 14 or later. Blurt is a menu bar agent (`LSUIElement`), with no Dock icon.

## Native interface

Keep the UI as a simple, native macOS app. SwiftUI for the snippet window and the preferences pane. AppKit for the menu bar item, the suggestion panel, and the keystroke tap.

Use standard macOS controls: lists, text fields, a text view for the body, buttons, toggles, steppers, and pop-up buttons. Use system typography and the system light and dark colors. Follow the system appearance. There is no custom theme and no web view.

The suggestion list is a small native panel beside the caret. The snippet window and preferences use the system window style. Delete and reset ask with a system confirmation.

## Code organization

No source file should exceed 500 lines. Split a file that reaches that size. Aim for units under 300 lines.

Keep three layers, matching the folders already in the project:

- **Logic:** snippet model, fuzzy match, typing decisions, import and export. No AppKit and no Defaults.
- **Services:** the event tap, caret location, text insertion, the snippet store, and loading `default-snippets.json`.
- **Views:** the menu bar, the snippet window, the preferences pane, and the suggestion panel.

## Performance

Blurt stays running, so it must use near-zero CPU when idle and very little memory.

Apply Jarred Sumner's (creator of Bun.com) performance philosophy:

> "You need to be thinking bigger. 1% faster is not enough. This should be 10x faster.
>
> some things I often say to claude when doing perf optimization work:
>
> > how do we rewrite this to better leverage data-oriented design principles
>
> > can you replace those hash tables with a flat array? can we make the pointers an index into the array? can we pack the most commonly used data into upper bits of the index?
>
> > caching is cope for a slow design. do not add caches and delete all existing caches. instead, redesign it to be faster
>
> > should this be a structure of arrays instead of an array of structures?
>
> > replace the heap-allocated lists with a stack allocated one with an inline capacity
>
> > do not use an array of bools. Use a bitset instead"
>
> — **Jarred Sumner (creator of Bun.com)**
> - https://x.com/jarredsumner/status/2117046610404442215
> - https://x.com/jarredsumner/status/2117037940031496252

For Blurt that means:

- **Idle is an event tap, not a timer.** Keystrokes arrive through one `CGEvent` tap. A click dismisses suggestions through a mouse-event monitor. Nothing polls.
- **Snippets stay a flat array.** Fuzzy search walks that array while a prefix is open. The list is small. Do not add a cache or a second index in front of it.
- **UI mounts only while it is visible.** The suggestion panel is shown only while suggestions are open. The snippet window and preferences are created when the user opens them.

## Libraries

- [Defaults](https://github.com/sindresorhus/Defaults) stores snippets and settings.
- [LaunchAtLogin-Modern](https://github.com/sindresorhus/LaunchAtLogin-Modern) starts Blurt at login.
- [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts) opens the snippet window from a global shortcut.
- [Settings](https://github.com/sindresorhus/Settings) provides the preferences window.
- [Fuse](https://github.com/krisk/fuse-swift) fuzzy-matches the trigger list while the prefix is open. The search is built from the snippet array for that keystroke and is not kept.

Watching keystrokes uses a session event tap, which macOS gates behind Input Monitoring. Inserting text into the focused field uses Accessibility. Both are system permissions, not packages.

## Snippets

Snippets support create, read, update, and delete.

The snippet window lists every snippet by its trigger. From that window you can create a snippet, open one to edit it, and delete one.

The editor has two fields:

- **Trigger**, such as `laney-big-web-search-tool`. The prefix is stored separately, so the trigger itself is the name after the prefix.
- **Body**, the full text that gets inserted.

Save keeps the snippet. Cancel drops the unsaved edit.

## Default snippets

Built-in snippets live in `Sources/Resources/default-snippets.json`. The file is copied into the app bundle. It is the seed, not the live store.

On first launch, if the user has no saved snippets, Blurt reads that file and copies the snippets into Defaults. Later creates, edits, deletes, and imports stay in Defaults. The JSON file is not written back to.

Deleting a snippet is allowed, so restoring the built-in set is allowed too. Reset snippets replaces every saved snippet with the snippets in that file.

The bundled file is an export whose triggers include the prefix and whose snippets may include extra fields such as `id` and `description`. Blurt stores the trigger without the prefix, and it stores the body. Extra fields are ignored. A body is kept in full even when it is longer than the character limit.

These triggers ship in that file: `asd-ste100`, `eng`, `create-images-per-md`, `laney-big-web-search-tool`, `laney-web-search-tool`, `fix-transcription`, `break-article`, `intent-60-second-install`, `eli15`, `eli10`, `eli5`, `readtime:10`, `readtime:5`, `readtime:2`, `github:details-summary`, `terminal`, `fix-spelling`, `just-output`, `concise`, `laney-think2`, `laney-think1`, `outline`, `blog`, `rabbit-holes`, `top-tweets`, `rewrite-tweet`, `slop`, `newline`.

Import accepts that export and the canonical shape below. Export writes the canonical shape. In both shapes the prefix is not part of the stored trigger.

```json
{
  "snippets": [
    {
      "trigger": "eng",
      "body": "Translate to English"
    }
  ]
}
```

## Typing

- Blurt can be turned on or off. It starts on.
- The trigger prefix defaults to `/`.
- Typing the prefix opens a suggestion list. Typing more filters that list with fuzzy search.
- Up to 8 suggestions show at once. That number is a setting.
- The list is placed above the caret when there is room to do so. When that would crowd the top of the screen or the focused window, the list is placed below the caret. The list stays inset from those edges. There is no setting for the side.
- The expansion key defaults to Tab. A custom key can be set.
- Choosing a suggestion, or pressing the expansion key on the highlighted one, replaces the typed trigger with the snippet body.
- A body can hold up to 5000 characters. That limit is a setting. Import and reset still keep a body that is already longer. The limit applies when a save would make a body longer than the limit.

## Settings

One General pane:

- Turn Blurt on or off.
- Trigger prefix.
- Expansion key.
- Suggestions on or off.
- How many suggestions show.
- Character limit per snippet body.
- Import snippets from JSON.
- Export snippets to JSON.
- Reset snippets to the built-in set.
- Reset every setting to its default.
- Start Blurt at login.

Reset is allowed for snippets and for every setting. Reset snippets replaces the saved snippets with the built-in set. Reset settings restores each preference below. The two actions are separate, so one does not change the other.

| Setting | Default |
| --- | --- |
| Blurt | On |
| Trigger prefix | `/` |
| Expansion key | Tab |
| Suggestions | On |
| Suggestions shown | 8 |
| Character limit | 5000 |
| Start at login | Off |
| Snippet window shortcut | None |

The shortcut that opens the snippet window is set with KeyboardShortcuts. Reset settings clears it.
