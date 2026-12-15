# GUI layouts

The in-game GUI editor writes one JSON file per edited state in this directory. Files contain per-object position offsets, X/Y scale, rotation, opacity, visibility, text overrides/style, and definitions for editor-created text, rectangle, image, animated Sparrow sprite, and HealthIcon objects.

Use the in-game editor to change layouts; member paths for engine/mod objects depend on the screen's Flixel object hierarchy. Editor-created elements use stable generated IDs. Existing layout files keep a `.bak` backup when saved.
