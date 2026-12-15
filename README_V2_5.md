# Psych Engine 0.7.3 — GUI Editor Comprehensive Audit V2.5

This update is built against the exact source archive supplied in this conversation:

- Archive: `Psych-Engine-0.7.3-JEREMYGAMESEDDITION-SOURCE-CODE.zip`
- Baseline SHA-256: `ecbd36bed1ede33b8a95e5ea822da5b39866025a6bbcc7e8f29da974cb9749f9`

**This is a fresh integrated source update against that archive, not a patch intended to be layered blindly over an older V2.x ZIP.** The replacement source files include the GUI editor fixes already present in the uploaded source plus the additional V2.5 corrections. The unified `.patch` is the incremental delta from the uploaded archive.

## Installation

1. Close Psych Engine and make a complete copy of your project folder.
2. Confirm the backup contains `Project.xml` and your `mods` / `assets` folders.
3. Extract this ZIP into the project root (the folder containing `Project.xml`).
4. Allow the included `source/` and `example_mods/` files to overwrite their matching paths.
5. Run `lime test windows` from the same project root.

Do not combine these replacements with older GUI-editor patch ZIPs. This package is internally consistent with the uploaded archive above. If your local project has edits not present in that archive, compare and merge those first instead of blindly overwriting them.

## Main fixes in this pass

### High priority — state, save and rollback safety

- Fixed a malformed line in `GUITransformManager.hx` where a prose line inside a cleanup block was not commented. That line would be parsed as Haxe code and stop compilation.
- Preference-backed GUI layouts are now deep-copied when loaded into the editor cache. Unsaved calls to `setLayout()` / editor transforms can no longer mutate the live `FlxSave.data.guiElementLayouts` object by reference.
- Saving preferences writes a detached JSON copy of the edited layout. A failed flush restores the prior preference root while the editor retains its unsaved working copy for retry.
- Lock/unlock changes now use the same `beginEdit()` + `applyLayout()` transaction and rollback path as transform and inspector edits, instead of writing directly to the cache and discarding rollback state.
- Screen cleanup and mod layout recovery behavior from the uploaded source is retained.

### High priority — editor input and camera correctness

- `FlxInputText.getCaretIndex()` now computes the pointer and field origin in the same camera-relative screen coordinate space. It no longer subtracts a world-space mouse coordinate from a screen-fixed field position.
- The caret hit test returns all three temporary `FlxPoint` instances to the Flixel pool.
- Target-camera resolution now distinguishes the default-camera list from an explicitly empty or disabled camera assignment. A sprite with no active render camera is not given a false main-camera selection outline.
- Canvas object picking uses HaxeFlixel's `transformScreenToPixels()` API, which accounts for scale, rotation, offset, origin and scroll factor. Alt-click still cycles through overlapping candidates.

### Existing integrated fixes retained from the uploaded source

- Live preview fit, camera-aware coordinates and selection handles.
- Alpha-only hover feedback in both editor interfaces.
- Missing asset placeholders with an error message instead of an invalid null-frame render.
- User-created element deletion / recreation through undo and redo.
- Stable, disambiguated hierarchy paths and semantic labels for main-menu items.
- Per-frame transform application avoids repeatedly rebuilding text formatting when no text property has changed.
- Text font, size, color, border, alignment and original text are snapshotted and restored.
- Dirty-state, save confirmation, rollback and undo/redo history safeguards.
- Full-row hierarchy selection, Alt-click selection-through, hierarchy paging, workspace screen/element paging and small-window toolbar layout.
- The editor overlay opts out of the game GUI transform manager.
- Developer-menu-only entry flow and parent-state/mouse restoration on editor exit or failed open.
- HealthIcon normal/losing preview cleanup and Sparrow animation support.

## Menu options / feature separation

The uploaded archive still contains both `Note Splash Debug` and `GUI Screen Workspace (Optional)` entries in `MasterEditorMenu.hx`. The Screen Workspace is a separate screen-library tool; the Live GUI Editor does not depend on it. This package retains those existing menu options and their implementation rather than silently removing features. If you removed either option locally, that particular edit was not present in the uploaded ZIP and should be kept when merging.

The Live GUI Editor remains launched from the developer menu flow. This update does not add a global F6 shortcut.

## Validation performed

- Confirmed the exact uploaded baseline SHA-256.
- Compared the complete source tree; 136 Haxe files were present.
- Checked declared Haxe fully-qualified class names; no duplicate declarations were found.
- Ran focused structural checks over the modified Haxe files. The generic scanner reports two pre-existing parser false positives in untouched `source/backend/Paths.hx` and the vendored `source/flixel/addons/ui/FlxInputText.hx` because its lexical handling does not fully model conditional-compilation blocks; these are not new unmatched delimiters.
- Verified focused source invariants for preference-copy isolation, lock transaction use, camera-relative caret coordinates, pooled-point release, no invalid `TString`, and the repaired comment.
- Ran a 10,000-case coordinate round-trip test for the preview/inspector camera mapping.
- Verified the unified patch dry-run and actual application against a clean extraction of the exact uploaded archive, then compared the resulting replacements byte-for-byte.
- Verified ZIP integrity.

## Not verified here

Haxe and Lime executables are not available in this environment, so I could not run `lime test windows`, confirm C++ compilation, or launch the game. The Lime 8.1.2 / OpenFL 9.2.2 warning is separate from the GUI source corrections. Do not treat source-level validation as proof of a successful Windows build.

## Recommended Windows regression sequence

1. Compile with `lime test windows` and resolve the first compiler error before testing runtime behavior.
2. Open the developer menu and select `GUI Editor`. Confirm the game screen remains visible under the editor.
3. Select every visible menu item from both the canvas and hierarchy. Test overlapping items with Alt+click.
4. Move, resize, rotate, adjust opacity, hide, lock, unlock and delete a test object. Verify Ctrl+Z / Ctrl+Y restores both the object and its visibility/lock state.
5. Edit a text object's content, alignment, color and size. Verify its original font/border are preserved unless explicitly overridden.
6. Add a text, rectangle, image, Sparrow animation and HealthIcon. Test a deliberately invalid asset key and confirm it shows a placeholder with an explanatory message rather than crashing.
7. Save, close and reopen the editor. Confirm edits persist. Before saving, confirm changing the editor's cached layout does not change preference-backed saved data.
8. Test a mod loaded directory and verify the JSON layout and `.bak` recovery behavior.
9. Open the optional Screen Workspace and test screen/element paging, rename, delete, and preview handoff if you use that separate feature.
