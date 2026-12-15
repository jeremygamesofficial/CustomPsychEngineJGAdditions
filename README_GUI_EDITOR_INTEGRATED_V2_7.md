# Psych Engine 0.7.3 — Integrated GUI Editor V2.7

This consolidated source update is based on the user's latest uploaded project archive:

`Psych-Engine-0.7.3-JEREMYGAMESEDDITION-SOURCE-CODE.zip`

The archive SHA-256 used as the source baseline was:

`ecbd36bed1ede33b8a95e5ea822da5b39866025a6bbcc7e8f29da974cb9749f9`

## Main change: one editor, one workflow

The developer menu now exposes one `GUI Editor` entry. The old standalone `GUI Screen Workspace (Optional)` entry is removed. Screen creation/management is available from the `SCREENS` button inside the live GUI Editor.

Workflow:

1. From the main menu, press `7` to open the developer menu.
2. Select `GUI Editor`.
3. In the live editor, choose `SCREENS` to open the screen library as a nested editor panel/state.
4. Create/select a screen. Use `NEW ELEMENT` to clear the current element selection before creating another item.
5. Add or update `text`, `image`, `animated`, `icon`, or `rectangle` elements. Select an element row to edit it. The screen library prevents duplicate names and prevents editing/deleting a selected element through a different screen's text field.
6. Choose `OPEN PREVIEW / VISUAL EDIT`. In preview, click `EDIT SCREEN` or press `F2` to edit the preview's actual elements with the same visual tools as the live GUI editor.
7. `ESC` closes the visual editor to preview, `ESC` closes preview to the screen library, and `BACK TO LIVE EDITOR` (or `ESC`) returns to the live game editor.

The custom screen preview uses the same saved layout namespace as `states.CustomGUIState`, so edits made in the integrated editor are also used when opening that custom screen through the game's normal custom-screen menu.

## Interaction and reliability fixes retained / included

- Removes the extra standalone workspace developer-menu destination while retaining its screen-library features inside the GUI Editor.
- Adds a nested screen preview and nested visual editor without switching back through MainMenuState.
- Marks preview footer and edit controls as editor chrome so they never appear as editable user layers.
- Prevents stale/invalid graphics from being collected or applied after mod asset unloads.
- Adds selection-owner tracking so changing a screen-name input cannot redirect an update/delete operation to an item with the same name in another screen.
- Normalizes optional legacy screen text from malformed JSON values and strengthens custom-screen object reads.
- Adds hover feedback to screen and element rows using alpha only.
- Keeps focus-change clicks usable without requiring a second click, and prevents Escape from closing the whole editor while a text input is focused.
- Keeps layer row selection, ALT+click overlapping-object cycling, refresh, undo/redo, transform tools, keyboard transforms, text styling, animated Sparrow previews, and HealthIcon support.
- Keeps editor UI chrome out of the live layout target and preserves the original custom-screen layout storage key.
- Keeps input-field caret hit testing camera-relative.

## Renderer crash in the supplied screenshot

The screenshot's stack trace points into HaxeFlixel 5.6.2's `FlxDrawQuadsItem.render()` at the shader color-transform parameter assignments. In the exact 5.6.2 source, the renderer directly writes `shader.colorMultiplier.value` and `shader.colorOffset.value`, and its boolean-parameter helper directly reads `parameter.value`. A custom shader that does not expose one of those optional parameters can therefore produce the reported null-object crash. This is a dependency-level risk, not proof that a particular GUI sprite is the offending object. See the upstream 5.6.2 source: https://raw.githubusercontent.com/HaxeFlixel/flixel/5.6.2/flixel/graphics/tile/FlxDrawQuadsItem.hx

A separate optional patch is included at:

`optional_dependency_patch/FlxDrawQuadsItem_ColorTransform_Null_Guard_Flixel_5_6_2.patch`

It is also provided as a separate download. It targets the HaxeFlixel haxelib source, not this Psych Engine project. Your uploaded `export_classes.info` reports the haxelib root as `D:\\HaxEnvironment\\haxelib\\flixel\\5,6,2`. Verify that this is still the Flixel version your current build uses before applying it.

Before applying the dependency patch, back up:

`D:\\HaxEnvironment\\haxelib\\flixel\\5,6,2\\flixel\\graphics\\tile\\FlxDrawQuadsItem.hx`

From Git Bash, with the current directory set to `D:/HaxEnvironment/haxelib/flixel/5,6,2`, run:

```bash
patch --dry-run -p1 < /path/to/FlxDrawQuadsItem_ColorTransform_Null_Guard_Flixel_5_6_2.patch
patch -p1 < /path/to/FlxDrawQuadsItem_ColorTransform_Null_Guard_Flixel_5_6_2.patch
```

The patch guards `colorMultiplier`, `colorOffset`, `hasTransform`, and `hasColorTransform` before dereferencing their parameter objects. The optional dependency patch is not installed by extracting the main source ZIP.

## Installation

1. Back up the entire project.
2. Extract `Psych_Engine_0.7.3_GUI_Editor_Integrated_V2_7.zip` into the project root (the folder containing `Project.xml`).
3. Allow the included replacement files under `source/` and the two example documentation paths to overwrite their matching files.
4. Run `lime test windows`.
5. Apply the optional HaxeFlixel dependency patch only if the build is using the specified Flixel 5.6.2 installation and you want the renderer null-parameter guard.

Do not layer V2.2, V2.3, V2.4, V2.5, or the old V2.6 workspace-removal patch on top of this consolidated package. This ZIP is a single update against the exact uploaded source archive above.

## Verification and limitations

Performed in this environment:

- Inventoried the Haxe source tree and checked package/class name collisions.
- Ran focused structural checks on the modified Haxe sources.
- Verified the integrated menu and nested-state call paths by source assertions.
- Tested the complete unified project patch with `patch -p1 --dry-run`, applied it to a clean copy of the exact baseline, and compared every changed file against the edited working tree. The patch utility may normalize the terminal newline on one legacy source file; this does not change Haxe code.
- Checked ZIP integrity after packaging.
- Checked the HaxeFlixel 5.6.2 renderer lines against the upstream 5.6.2 source and tested the optional dependency patch against the corresponding source context.

Not performed: a native `haxe` compile, `lime test windows`, or in-game manual testing. Haxe and Lime are not available in this environment. Therefore this is a source-audited update, not a certified successful build. The first Windows build result is still required to confirm target-specific type/API compatibility and runtime interaction behavior.
