# GUI Editor audit report — Psych Engine 0.7.3 fork

## Scope

The audit was performed against the newly uploaded `Psych-Engine-0.7.3-JEREMYGAMESEDDITION-SOURCE-CODE.zip`, SHA-256 `ecbd36bed1ede33b8a95e5ea822da5b39866025a6bbcc7e8f29da974cb9749f9`.

Inventory: 136 Haxe source files. The active Live GUI Editor is `states.editors.GUIEditorSubState`, opened over the current `MusicBeatState` by the developer-menu handoff. The separate `states.editors.GUIEditorState` is the optional Screen Workspace. `backend.GUIEditorState` is retained as an inert deprecated marker rather than a second implementation.

## Prioritized findings addressed in the integrated source

| Priority | Area | Defect / risk | Current handling |
|---|---|---|---|
| Critical | Haxe syntax | An un-commented prose line inside `GUITransformManager.deleteCustomScreenLayout()` would be parsed as source code. | Corrected as a real compile blocker. |
| Critical | Persistence | Preference-backed layout data was aliased into the in-memory editor cache; edits could mutate `FlxSave.data` before Save. | Deep-copy on load and detached JSON copy on save. |
| High | Undo / transactions | Lock toggles bypassed the same transaction path used by other inspector edits. | Routed through `applyLayout()` rollback path. |
| High | Input | Caret placement compared world mouse coordinates with the input control's local/screen position and retained a pooled point. | Camera-relative pointer / field comparison and release of pooled points. |
| High | Object selection | The visible graphic can differ from its collision hitbox; overlapping layers also require deterministic selection-through. | Uses Flixel graphic-space transform for hit testing and retains Alt+click cycling. |
| High | Camera assignment | Objects with explicitly empty / inactive camera lists could be incorrectly represented as main-camera targets. | Camera resolver returns no render camera when no active assigned camera exists. |
| High | Lifecycle | The overlay itself could be treated as the target game's GUI by the manager. | Explicitly disables GUI-transform updates on the overlay substate. |
| High | Deleted elements | Removed created objects could retain stale target references, preventing correct undo recreation. | Removal clears target, applied-transform and stable-name mappings; restore recreates from snapshot metadata. |
| High | Original object deletion | Previously unedited game sprites had no layout record, so Delete could not create a hide override safely. | Creates a visibility override through layout state without directly mutating the sprite. |
| High | Runtime asset errors | Missing image/atlas/icon resources could return null or lack a usable frame. | Validates loaded sprites and creates a visible placeholder with an error message. |
| Medium | Text styling | Editing text properties could replace an object's original font/border or reformat each frame. | Snapshots original style and formats only when effective properties differ. |
| Medium | Undo history | Failed operations could restore only history lengths and lose oldest entries after the history cap shifted. | Full undo/redo arrays are snapshotted and restored on failure. |
| Medium | Input routing | The first click after leaving a focused field could be swallowed; Escape handling could close the editor. | Focus is processed once and the same click may reach the intended editor control; Escape is consumed for blur. |
| Medium | Hierarchy | Narrow/duplicate labels, text-only row click targets and page-boundary errors hindered selection. | Stable labels, full-row selection, page visibility synchronization and corrected paging. |
| Medium | Workspace | Screen/element list page sizes, saved-name identity, duplicate names and file cleanup could collide or stale. | Case-normalized uniqueness, canonical names, pagination and cautious layout cleanup. |
| Medium | Preview | Preview scale and selection geometry could diverge under camera scroll/zoom. | Shared camera-aware coordinate conversions; round-trip checked for 10,000 test cases. |

## Deliberately retained

`GUI Screen Workspace (Optional)` is a separate screen/element library and preview feature. It is not a prerequisite for the Live GUI Editor. Both it and `Note Splash Debug` remain in the uploaded source's `MasterEditorMenu` options. No existing menu options were removed in this patch.

## Validation boundaries

Source-level static checks and patch reproducibility succeeded. The two generic delimiter-scanner warnings are unchanged false positives in `Paths.hx` and the conditionally compiled, vendored `FlxInputText.hx`. No Haxe compiler or Lime executable was available, so compile and in-game verification remain outstanding. A Windows build must be performed before calling this runtime-certified.
