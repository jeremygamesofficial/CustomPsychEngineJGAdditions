# In-game GUI editor

Open **GUI Editor** from the main menu's developer menu (press **7**). The editor previews the current screen inside its center canvas and applies changes temporarily while you work. Saved layouts are written to this mod's `data/gui/layouts/` folder.

## Editing

- Select objects from the hierarchy or click their rendered graphics in the canvas. Hold **Alt** and click repeatedly to cycle through overlapping objects.
- Use **Select**, **Move**, **Resize**, and **Rotate** tools; drag objects directly in the preview.
- Edit position, independent X/Y scale, rotation, opacity, and text properties in the inspector.
- Create text, rectangle, image, animated Sparrow sprite, and HealthIcon elements.
- Hide or lock layers. Use **Ctrl+Z / Ctrl+Y** for undo / redo and **Ctrl+S** to save.
- **Escape** exits the live editor. Unsaved changes are saved before exit; if saving fails, the editor remains open.
- Saving a mod layout retains the previous version as a `.bak` backup.
- For image and Sparrow atlas assets, enter the asset key without its extension, for example `gui/logo`.

## Scope and compatibility

The live editor inspects renderable Flixel sprites and text in the active state, including nested FlxGroups. It cannot edit arbitrary OpenFL display objects or custom draw calls. Animated sprites can be previewed, but this is not a frame-by-frame animation timeline.

The separate **GUI Screen Workspace (Optional)** manages reusable mod GUI screens. It is not required to use the live editor.
