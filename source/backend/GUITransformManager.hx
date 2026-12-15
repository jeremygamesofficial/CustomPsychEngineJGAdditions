package backend;

import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.text.FlxText.FlxTextBorderStyle;
import flixel.group.FlxGroup;
import flixel.util.FlxColor;
import objects.HealthIcon;
import haxe.ds.ObjectMap;

#if (MODS_ALLOWED && sys)
import sys.FileSystem;
import sys.io.File;
#end

class GUITransformManager
{
	public static var editorOpen:Bool = false;
	/** Error from the most recent element asset creation; null means success. */
	public static var lastAssetError:String = null;
	/** Set by the developer menu; consumed by the destination state's update after its transition. */
	public static var pendingEditorOpen:Bool = false;
	static var layoutsByScreen:Map<String, Dynamic> = new Map<String, Dynamic>();
	static var appliedByContainer:ObjectMap<FlxGroup, ObjectMap<FlxSprite, AppliedGUITransform>> =
		new ObjectMap<FlxGroup, ObjectMap<FlxSprite, AppliedGUITransform>>();
	static var modByContainer:ObjectMap<FlxGroup, String> = new ObjectMap<FlxGroup, String>();
	static var targetsByContainer:ObjectMap<FlxGroup, Map<String, FlxSprite>> =
		new ObjectMap<FlxGroup, Map<String, FlxSprite>>();
	static var stableNamesByContainer:ObjectMap<FlxGroup, ObjectMap<FlxSprite, String>> =
		new ObjectMap<FlxGroup, ObjectMap<FlxSprite, String>>();
	// Temporary editor-only mapping from the game's logical screen to the center canvas.
	// It is never written into the saved layout.
	static var previewBoundsByContainer:ObjectMap<FlxGroup, Dynamic> = new ObjectMap<FlxGroup, Dynamic>();

	public static function collect(state:FlxGroup):Array<Dynamic>
	{
		var result:Array<Dynamic> = [];
		if(state == null || state.members == null)
			return result;
		var stableNames:ObjectMap<FlxSprite, String> = stableNamesByContainer.get(state);
		for(i in 0...state.members.length)
			collectBasic(state.members[i], Std.string(i), result, stableNames);
		// Stable names are supplied by several game states and mods. A duplicate
		// name must not collapse two different sprites onto one layout entry or
		// make the hierarchy select a different object than the clicked row.
		var pathCounts:Map<String, Int> = new Map<String, Int>();
		var targets:Map<String, FlxSprite> = new Map<String, FlxSprite>();
		for(target in result)
		{
			var basePath:String = Std.string(target.path);
			var count:Int = pathCounts.exists(basePath) ? pathCounts.get(basePath) : 0;
			pathCounts.set(basePath, count + 1);
			if(count > 0)
			{
				target.path = basePath + '#duplicate:' + count;
				trace('GUI Editor found duplicate stable object name "$basePath"; using a unique hierarchy path.');
			}
			targets.set(target.path, target.sprite);
		}
		targetsByContainer.set(state, targets);
		return result;
	}

	public static function setStableName(state:FlxGroup, sprite:FlxSprite, name:String):Void
	{
		var stableNames:ObjectMap<FlxSprite, String> = stableNamesByContainer.get(state);
		if(stableNames == null)
		{
			stableNames = new ObjectMap<FlxSprite, String>();
			stableNamesByContainer.set(state, stableNames);
		}
		stableNames.set(sprite, name);
	}

	static function collectBasic(basic:FlxBasic, path:String, result:Array<Dynamic>, stableNames:ObjectMap<FlxSprite, String>):Void
	{
		if(basic == null || !basic.exists)
			return;

		if(Std.isOfType(basic, FlxGroup))
		{
			var group:FlxGroup = cast basic;
			if(group.members != null)
			{
				for(i in 0...group.members.length)
					collectBasic(group.members[i], path + '/' + i, result, stableNames);
			}
		}
		else if(Std.isOfType(basic, FlxSprite))
		{
			var sprite:FlxSprite = cast basic;
			// Editor-only controls in a preview substate are interaction chrome,
			// not part of the user's saved screen layout or selectable layer tree.
			if(Reflect.field(sprite, 'guiEditorIgnore') == true)
				return;
			// Test the FlxGraphic before reading frame/size data. Some mods can
			// destroy a graphic while retaining its sprite in the state group.
			var graphic:Dynamic = Reflect.field(sprite, 'graphic');
			if(graphic == null || Reflect.field(graphic, 'isDestroyed') == true)
			{
				trace('GUI Editor skipped an object with a missing or destroyed graphic at ' + path);
				return;
			}
			// Empty UI wrappers and not-yet-loaded sprites cannot be selected or drawn.
			if(sprite.frame == null || sprite.width <= 0 || sprite.height <= 0)
				return;
			var name:String = stableNames == null ? null : stableNames.get(sprite);
			if(name != null && StringTools.trim(name).length > 0)
				path = StringTools.startsWith(name, 'created:') ? name : 'named:' + name;
			result.push({sprite: sprite, path: path, label: getLabel(sprite, name)});
		}
	}

	static function getLabel(sprite:FlxSprite, stableName:String):String
	{
		// The object tree is for mod creators, not a Haxe debugger. Show useful
		// editor-facing object names instead of fully-qualified engine classes.
		var kind:String = 'Image / Sprite';
		if(Std.isOfType(sprite, HealthIcon))
			kind = 'Animated Health Icon';
		else if(Std.isOfType(sprite, FlxText))
			kind = 'Text';
		else
		{
			var className:String = Type.getClassName(Type.getClass(sprite));
			if(className != null && className.indexOf('FlxUI') >= 0)
				kind = 'UI Container';
			else if(sprite.animation != null && sprite.animation.curAnim != null)
				kind = 'Animated Sprite';
		}

		var detail:String = '';
		if(Std.isOfType(sprite, HealthIcon))
			detail = cast(sprite, HealthIcon).getCharacter();
		else if(Std.isOfType(sprite, FlxText))
			detail = StringTools.trim(cast(sprite, FlxText).text);
		else
		{
			var name:Dynamic = Reflect.field(sprite, 'name');
			if(name == null || Std.string(name).length == 0) name = stableName;
			if(name != null)
			{
				detail = Std.string(name);
				if(StringTools.startsWith(detail, 'created:')) detail = 'New ' + kind;
				if(StringTools.startsWith(detail, 'named:')) detail = detail.substr('named:'.length);
			}
		}
		// Main-menu options are all atlas sprites. Put their stable semantic name
		// first so the narrow hierarchy does not truncate every row to
		// "Animated Sprite: ma...".
		if(stableName != null && StringTools.startsWith(stableName, 'main-menu:'))
		{
			var menuName:String = stableName.substr('main-menu:'.length);
			var isCustomText:Bool = StringTools.startsWith(menuName, 'custom:');
			if(isCustomText) menuName = menuName.substr('custom:'.length);
			menuName = StringTools.replace(menuName, '_', ' ').toUpperCase();
			return menuName + (isCustomText ? ' [TEXT]' : ' [ANIMATED]');
		}

		var label:String = kind + (detail.length > 0 ? ': ' + detail : '');
		return label.length > 48 ? label.substr(0, 45) + '...' : label;
	}

	public static function getLayout(state:FlxGroup, path:String):Dynamic
	{
		var data:Dynamic = loadScreen(state);
		var value:Dynamic = Reflect.field(data, path);
		var uniformScale:Float = value == null ? 1 : readNumber(value, 'scale', 1);
		return value == null ? {x: 0.0, y: 0.0, scale: 1.0, scaleX: 1.0, scaleY: 1.0, alpha: 1.0, rotation: 0.0} : {
			x: readNumber(value, 'x', 0),
			y: readNumber(value, 'y', 0),
			scale: uniformScale,
			scaleX: readNumber(value, 'scaleX', uniformScale),
			scaleY: readNumber(value, 'scaleY', uniformScale),
			alpha: readNumber(value, 'alpha', 1),
			rotation: readNumber(value, 'rotation', 0),
			visible: Reflect.field(value, 'visible'),
			locked: Reflect.field(value, 'locked'),
			created: Reflect.field(value, 'created'),
			text: Reflect.field(value, 'text'),
			textSize: Reflect.field(value, 'textSize'),
			textColor: Reflect.field(value, 'textColor'),
			outlineColor: Reflect.field(value, 'outlineColor'),
			outlineSize: Reflect.field(value, 'outlineSize'),
			textAlignment: Reflect.field(value, 'textAlignment')
		};
	}

	public static function setLayout(state:FlxGroup, path:String, layout:Dynamic):Void
	{
		var existing:Dynamic = Reflect.field(loadScreen(state), path);
		var fallbackScale:Float = layout.scale == null ? (existing == null ? 1 : readNumber(existing, 'scale', 1)) : layout.scale;
		Reflect.setField(loadScreen(state), path, {
			x: layout.x,
			y: layout.y,
			scale: fallbackScale,
			scaleX: layout.scaleX == null ? (existing == null ? fallbackScale : readNumber(existing, 'scaleX', fallbackScale)) : layout.scaleX,
			scaleY: layout.scaleY == null ? (existing == null ? fallbackScale : readNumber(existing, 'scaleY', fallbackScale)) : layout.scaleY,
			alpha: layout.alpha,
			rotation: layout.rotation == null ? 0 : layout.rotation,
			visible: layout.visible == null && existing != null ? Reflect.field(existing, 'visible') : layout.visible,
			locked: layout.locked == null && existing != null ? Reflect.field(existing, 'locked') : layout.locked,
			created: layout.created == null && existing != null ? Reflect.field(existing, 'created') : layout.created,
			text: layout.text == null && existing != null ? Reflect.field(existing, 'text') : layout.text,
			textSize: layout.textSize == null && existing != null ? Reflect.field(existing, 'textSize') : layout.textSize,
			textColor: layout.textColor == null && existing != null ? Reflect.field(existing, 'textColor') : layout.textColor,
			outlineColor: layout.outlineColor == null && existing != null ? Reflect.field(existing, 'outlineColor') : layout.outlineColor,
			outlineSize: layout.outlineSize == null && existing != null ? Reflect.field(existing, 'outlineSize') : layout.outlineSize,
			textAlignment: layout.textAlignment == null && existing != null ? Reflect.field(existing, 'textAlignment') : layout.textAlignment
		});
	}

	public static function createElement(state:FlxGroup, kind:String, name:String, value:String, x:Float, y:Float):String
	{
		var data:Dynamic = loadScreen(state);
		var index:Int = 1;
		var path:String = 'created:' + index;
		while(Reflect.hasField(data, path))
		{
			index++;
			path = 'created:' + index;
		}

		var sprite:FlxSprite = makeElement(kind, value);
		Reflect.setField(sprite, 'name', name);
		setStableName(state, sprite, path);
		state.add(sprite);
		var created:Dynamic = {type: kind, name: name, value: value, index: state.members.indexOf(sprite)};
		Reflect.setField(data, path, {
			x: x,
			y: y,
			scale: 1.0,
			scaleX: 1.0,
			scaleY: 1.0,
			alpha: 1.0,
			rotation: 0.0,
			visible: true,
			locked: false,
			created: created,
			text: kind == 'text' ? value : null
		});
		collect(state);
		return path;
	}

	public static function deleteElement(state:FlxGroup, path:String):Bool
	{
		if(state == null || path == null || path.length == 0) return false;
		var data:Dynamic = loadScreen(state);
		var layout:Dynamic = Reflect.field(data, path);
		if(layout == null || Type.typeof(layout) != TObject)
			layout = {x: 0.0, y: 0.0, scale: 1.0, scaleX: 1.0, scaleY: 1.0, alpha: 1.0, rotation: 0.0};
		var targets:Map<String, FlxSprite> = targetsByContainer.get(state);
		var sprite:FlxSprite = targets == null ? null : targets.get(path);
		if(Reflect.field(layout, 'created') == null)
		{
			// Most game sprites have never been edited, so they have no persisted
			// layout record yet. Deleting one must create a visibility override.
			// Do not write sprite.visible directly: apply() owns the baseline/output
			// bookkeeping so undo can restore the original visibility correctly.
			Reflect.setField(layout, 'visible', false);
			Reflect.setField(data, path, layout);
			return true;
		}
		if(sprite != null)
		{
			state.remove(sprite, true);
			var applied:ObjectMap<FlxSprite, AppliedGUITransform> = appliedByContainer.get(state);
			if(applied != null)
				applied.remove(sprite);
			var stableNames:ObjectMap<FlxSprite, String> = stableNamesByContainer.get(state);
			if(stableNames != null)
				stableNames.remove(sprite);
		}
		Reflect.deleteField(data, path);
		if(targets != null)
			targets.remove(path);
		return true;
	}

	public static function capture(state:FlxGroup):String
	{
		var data:Dynamic = loadScreen(state);
		var targets:Map<String, FlxSprite> = targetsByContainer.get(state);
		if(targets != null && state.members != null)
		{
			var snapshot:Dynamic = null;
			for(path in Reflect.fields(data))
			{
				var layout:Dynamic = Reflect.field(data, path);
				var created:Dynamic = layout == null ? null : Reflect.field(layout, 'created');
				var sprite:FlxSprite = targets.get(path);
				if(created != null && sprite != null)
				{
					var index:Int = state.members.indexOf(sprite);
					if(index >= 0)
					{
						if(snapshot == null) snapshot = cloneLayoutData(data);
						Reflect.setField(Reflect.field(Reflect.field(snapshot, path), 'created'), 'index', index);
					}
				}
			}
			if(snapshot != null) data = snapshot;
		}
		return haxe.Json.stringify(data);
	}

	public static function restore(state:FlxGroup, snapshot:String):Void
	{
		var data:Dynamic = sanitizeLayoutData(haxe.Json.parse(snapshot));
		var targets:Map<String, FlxSprite> = targetsByContainer.get(state);
		if(targets != null)
		{
			// Do not mutate the map while iterating its key iterator. More importantly,
			// remove the stale path entry as well as the sprite from the group. Otherwise
			// undo sees a non-null target and never recreates the deleted GUI element.
			var removedPaths:Array<String> = [];
			for(path in targets.keys())
				if(StringTools.startsWith(path, 'created:') && !Reflect.hasField(data, path))
					removedPaths.push(path);
			for(path in removedPaths)
			{
				var removed:FlxSprite = targets.get(path);
				if(removed != null)
				{
					state.remove(removed, true);
					var applied:ObjectMap<FlxSprite, AppliedGUITransform> = appliedByContainer.get(state);
					if(applied != null) applied.remove(removed);
					var names:ObjectMap<FlxSprite, String> = stableNamesByContainer.get(state);
					if(names != null) names.remove(removed);
				}
				targets.remove(path);
			}
		}
		layoutsByScreen.set(screenId(state), data);
		collect(state);
		apply(state);
	}

	static function makeElement(kind:String, value:String):FlxSprite
	{
		return createVisualElement(kind, value);
	}

	/** Create a render-safe GUI element. Missing images / atlases become a visible placeholder. */
	public static function createVisualElement(kind:String, value:String):FlxSprite
	{
		lastAssetError = null;
		try
		{
			var sprite:FlxSprite = makeElementUnsafe(kind, value);
			if(sprite == null || sprite.frame == null)
				throw 'The requested asset did not produce a valid sprite frame.';
			return sprite;
		}
		catch(error:Dynamic)
		{
			lastAssetError = 'Could not load ' + kind + ' asset "' + value + '": ' + Std.string(error);
			trace('GUI Editor ' + lastAssetError);
			return new FlxSprite().makeGraphic(64, 64, 0xFFFF00FF);
		}
	}

	static function makeElementUnsafe(kind:String, value:String):FlxSprite
	{
		switch(kind)
		{
			case 'text':
				var text:FlxText = new FlxText(0, 0, 480, value, 32);
				text.setFormat(Paths.font('vcr.ttf'), 32, FlxColor.WHITE, 'center', FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
				return text;
			case 'rectangle':
				return new FlxSprite().makeGraphic(240, 80, FlxColor.WHITE);
			case 'image':
				var imageGraphic = Paths.image(value);
				if(imageGraphic == null) throw 'Image asset was not found: ' + value;
				return new FlxSprite().loadGraphic(imageGraphic);
			case 'animated':
				var animated:FlxSprite = new FlxSprite();
				var xmlPath:String = 'images/' + value + '.xml';
				if(Paths.fileExists(xmlPath, TEXT))
				{
					var xmlText:String = Paths.getTextFromFile(xmlPath);
					var prefixes:Array<String> = [];
					if(xmlText != null)
					{
						var root:Xml = Xml.parse(xmlText).firstElement();
						if(root == null) throw 'Atlas XML has no root element';
						for(frame in root.elementsNamed('SubTexture'))
						{
							var frameName:String = frame.get('name');
							if(frameName == null) continue;
							var prefix:String = ~/\d+$/.replace(frameName, '');
							while(StringTools.endsWith(prefix, '_') || StringTools.endsWith(prefix, '-'))
								prefix = prefix.substr(0, prefix.length - 1);
							if(prefix.length > 0 && !prefixes.contains(prefix)) prefixes.push(prefix);
						}
					}
					if(prefixes.length > 0)
					{
						var atlasFrames = Paths.getSparrowAtlas(value);
						if(atlasFrames == null) throw 'Sparrow atlas image or XML could not be loaded: ' + value;
						animated.frames = atlasFrames;
						if(animated.frame == null) throw 'Sparrow atlas did not contain a usable frame: ' + value;
						for(prefix in prefixes)
							animated.animation.addByPrefix(prefix, prefix, 24, true);
						var initial:String = prefixes.contains('idle') ? 'idle' : (prefixes.contains('normal') ? 'normal' : prefixes[0]);
						animated.animation.play(initial);
						return animated;
					}
				}
				var animatedGraphic = Paths.image(value);
				if(animatedGraphic == null) throw 'Animated sprite image was not found: ' + value;
				return animated.loadGraphic(animatedGraphic);
			case 'icon':
				var icon:HealthIcon = new HealthIcon(value);
				if(icon.frame == null) throw 'Health icon has no usable frame: ' + value;
				return icon;
			default:
				throw 'Unsupported GUI element type: $kind';
		}
	}

	/** Fit the logical game screen into the live editor canvas without changing saved coordinates. */
	public static function setPreviewBounds(state:FlxGroup, x:Float, y:Float, width:Float, height:Float):Void
	{
		if(state == null || FlxG.width <= 0 || FlxG.height <= 0 || width <= 0 || height <= 0)
			return;
		var scale:Float = Math.min(width / FlxG.width, height / FlxG.height);
		if(Math.isNaN(scale) || scale <= 0 || scale == Math.POSITIVE_INFINITY)
			return;
		var drawWidth:Float = FlxG.width * scale;
		var drawHeight:Float = FlxG.height * scale;
		previewBoundsByContainer.set(state, {
			x: x + (width - drawWidth) * 0.5,
			y: y + (height - drawHeight) * 0.5,
			scale: scale
		});
		collect(state);
		apply(state);
	}

	/** Restore the exact game-space transforms after the editor closes. */
	public static function clearPreviewBounds(state:FlxGroup):Void
	{
		if(state == null) return;
		previewBoundsByContainer.remove(state);
		apply(state);
	}

	public static function getPreviewScale(state:FlxGroup):Float
	{
		var bounds:Dynamic = state == null ? null : previewBoundsByContainer.get(state);
		return bounds == null ? 1 : readNumber(bounds, 'scale', 1);
	}

	/** Camera used to render a target sprite. Most Psych Engine UI uses FlxG.camera,
	 * but modded screens may assign a dedicated camera to individual elements. */
	public static function getSpriteCamera(sprite:FlxSprite):FlxCamera
	{
		if(sprite == null) return null;
		var assigned:Array<FlxCamera> = sprite.cameras;
		// A null camera list means the object uses Flixel's default camera set.
		// An explicitly assigned empty / disabled list means it is not rendered;
		// do not pretend it belongs to the main camera or draw a false selection.
		if(assigned == null) return FlxG.camera;
		for(camera in assigned)
			if(camera != null && camera.exists && camera.visible) return camera;
		return null;
	}

	public static function previewToLogicalX(state:FlxGroup, value:Float, scrollFactor:Float = 1, camera:FlxCamera = null):Float
	{
		var bounds:Dynamic = state == null ? null : previewBoundsByContainer.get(state);
		if(bounds == null) return value;
		if(camera == null) camera = FlxG.camera;
		var zoom:Float = camera == null || camera.zoom <= 0 ? 1 : camera.zoom;
		var cameraScroll:Float = camera == null ? 0 : camera.scroll.x * scrollFactor;
		return (value - cameraScroll - readNumber(bounds, 'x', 0) / zoom) / getPreviewScale(state) + cameraScroll;
	}

	public static function previewToLogicalY(state:FlxGroup, value:Float, scrollFactor:Float = 1, camera:FlxCamera = null):Float
	{
		var bounds:Dynamic = state == null ? null : previewBoundsByContainer.get(state);
		if(bounds == null) return value;
		if(camera == null) camera = FlxG.camera;
		var zoom:Float = camera == null || camera.zoom <= 0 ? 1 : camera.zoom;
		var cameraScroll:Float = camera == null ? 0 : camera.scroll.y * scrollFactor;
		return (value - cameraScroll - readNumber(bounds, 'y', 0) / zoom) / getPreviewScale(state) + cameraScroll;
	}

	/** Remove a custom screen's persisted layout when that screen is deleted. */
	public static function deleteCustomScreenLayout(tabName:String):Void
	{
		if(tabName == null || StringTools.trim(tabName).length == 0)
			return;
		var key:String = 'states.CustomGUIState__' + StringTools.trim(tabName);
		var id:String = key;
		#if MODS_ALLOWED
		var activeMod:String = Mods.currentModDirectory;
		if(activeMod != null && activeMod.length > 0)
			id = activeMod + '::' + key;
		#end
		var cachedData:Dynamic = layoutsByScreen.get(id);
		#if (MODS_ALLOWED && sys)
		var mod:String = Mods.currentModDirectory;
		if(mod != null && mod.length > 0)
		{
			var safeKey:String = ~/[^A-Za-z0-9_-]/g.replace(key, '_');
			var legacyFile:String = Paths.mods(mod + '/data/gui/layouts/' + safeKey + '.json');
			var currentFile:String = Paths.mods(mod + '/data/gui/layouts/' + hashedLayoutFileName(key));
			var previousFile:String = Paths.mods(mod + '/data/gui/layouts/' + previousHashedLayoutFileName(key));
			var cleanupFailed:Bool = false;
			for(file in [currentFile, currentFile + '.bak', previousFile, previousFile + '.bak'])
				if(FileSystem.exists(file))
				{
					try
					{
						FileSystem.deleteFile(file);
					}
					catch(error:Dynamic)
					{
						cleanupFailed = true;
						trace('Could not remove deleted GUI screen layout $file: ' + Std.string(error));
					}
				}

			// The pre-hash legacy filename could be shared by names such as "A/B"
			// and "A:B". Before removing it, migrate its data and backup to each
			// remaining screen that still depends on that shared legacy path.
			if(FileSystem.exists(legacyFile) || FileSystem.exists(legacyFile + '.bak'))
			{
				var remainingKeys:Array<String> = [];
				for(tab in CustomGUITabs.getAll())
				{
					if(tab == null) continue;
					var otherName:Dynamic = Reflect.field(tab, 'name');
					if(otherName == null) continue;
					var otherKey:String = 'states.CustomGUIState__' + StringTools.trim(Std.string(otherName));
					if(otherKey != key && ~/[^A-Za-z0-9_-]/g.replace(otherKey, '_') == safeKey)
						remainingKeys.push(otherKey);
				}
				var migrationFailed:Bool = false;
				for(otherKey in remainingKeys)
				{
					var otherCurrent:String = Paths.mods(mod + '/data/gui/layouts/' + hashedLayoutFileName(otherKey));
					var otherPrevious:String = Paths.mods(mod + '/data/gui/layouts/' + previousHashedLayoutFileName(otherKey));
					if(!FileSystem.exists(otherCurrent) && !FileSystem.exists(otherPrevious))
					{
						try
						{
							ensureDirectory(otherCurrent.substring(0, otherCurrent.lastIndexOf('/')));
							if(FileSystem.exists(legacyFile)) File.copy(legacyFile, otherCurrent);
							if(FileSystem.exists(legacyFile + '.bak')) File.copy(legacyFile + '.bak', otherCurrent + '.bak');
							else if(!FileSystem.exists(otherCurrent) && FileSystem.exists(legacyFile))
								File.copy(legacyFile, otherCurrent + '.bak');
						}
						catch(error:Dynamic)
						{
							migrationFailed = true;
							trace('Could not migrate shared legacy GUI layout for $otherKey: ' + Std.string(error));
						}
					}
				}
				if(migrationFailed)
					cleanupFailed = true;
				else
				{
					for(file in [legacyFile, legacyFile + '.bak'])
						if(FileSystem.exists(file))
						{
							try
							{
								FileSystem.deleteFile(file);
							}
							catch(error:Dynamic)
							{
								cleanupFailed = true;
								trace('Could not remove legacy GUI layout $file: ' + Std.string(error));
							}
						}
				}
			}
			if(cleanupFailed)
			{
				// The screen record has already been deleted. Never leave its old
				// layout in memory, where recreating the same screen name would reuse it.
				layoutsByScreen.set(id, {});
				throw 'The screen was deleted, but one or more old layout files could not be removed. Its old layout has been cleared for this session; remove the remaining files from data/gui/layouts if you recreate this screen after restarting.';
			}
			layoutsByScreen.remove(id);
			return;
		}
		#end
		if(FlxG.save == null || FlxG.save.data == null)
			throw 'Game preferences are not available to remove the saved GUI layout.';
		var previous:Dynamic = FlxG.save.data.guiElementLayouts;
		var updated:Dynamic = previous != null && Type.typeof(previous) == TObject ? Reflect.copy(previous) : {};
		Reflect.deleteField(updated, key);
		FlxG.save.data.guiElementLayouts = updated;
		try
		{
			if(!FlxG.save.flush()) throw 'The game save did not confirm removing the GUI layout.';
			layoutsByScreen.remove(id);
		}
		catch(error:Dynamic)
		{
			FlxG.save.data.guiElementLayouts = previous;
			if(cachedData != null) layoutsByScreen.set(id, cachedData);
			throw error;
		}
	}

	public static function save(state:FlxGroup):Void
	{
		var id:String = screenId(state);
		var data:Dynamic = loadScreen(state);
		#if (MODS_ALLOWED && sys)
		var mod:String = modFor(state);
		if(mod != null && mod.length > 0)
		{
			var file:String = layoutFile(state);
			ensureDirectory(file.substring(0, file.lastIndexOf('/')));
			var temporary:String = file + '.tmp';
			File.saveContent(temporary, haxe.Json.stringify(data, null, '\t'));
			commitTemporaryFile(file, temporary);
			return;
		}
		#end
		if(FlxG.save == null || FlxG.save.data == null)
			throw 'Game preferences are not available to save GUI layouts.';
		var previous:Dynamic = FlxG.save.data.guiElementLayouts;
		var updated:Dynamic = previous != null && Type.typeof(previous) == TObject ? Reflect.copy(previous) : {};
		// Persist a detached copy; the editor's cached object remains an unsaved draft.
		Reflect.setField(updated, id, cloneLayoutData(data));
		FlxG.save.data.guiElementLayouts = updated;
		try
		{
			if(!FlxG.save.flush()) throw 'The game save did not confirm writing the GUI layout.';
		}
		catch(error:Dynamic)
		{
			FlxG.save.data.guiElementLayouts = previous;
			throw error;
		}
	}

	public static function apply(state:FlxGroup):Void
	{
		if(state == null) return;
		var data:Dynamic = loadScreen(state);
		var preview:Dynamic = previewBoundsByContainer.get(state);
		var applied:ObjectMap<FlxSprite, AppliedGUITransform> = appliedByContainer.get(state);
		if(preview == null && Reflect.fields(data).length == 0
			&& (applied == null || !applied.iterator().hasNext()))
			return;
		if(applied == null)
		{
			applied = new ObjectMap<FlxSprite, AppliedGUITransform>();
			appliedByContainer.set(state, applied);
		}

		var targets:Map<String, FlxSprite> = targetsByContainer.get(state);
		if(targets == null)
		{
			collect(state);
			targets = targetsByContainer.get(state);
		}
		var previewScale:Float = preview == null ? 1 : readNumber(preview, 'scale', 1);
		var previewX:Float = preview == null ? 0 : readNumber(preview, 'x', 0);
		var previewY:Float = preview == null ? 0 : readNumber(preview, 'y', 0);

		// Recreate missing custom objects in their original order so multiple
		// deletions restore the same stacking as the captured state.
		var missing:Array<Dynamic> = [];
		for(path in Reflect.fields(data))
		{
			var layout:Dynamic = Reflect.field(data, path);
			if(targets.get(path) == null && layout != null && Reflect.field(layout, 'created') != null)
			{
				var created:Dynamic = Reflect.field(layout, 'created');
				var savedIndex:Dynamic = Reflect.field(created, 'index');
				missing.push({
					path: path,
					created: created,
					index: savedIndex == null ? state.members.length : Std.int(readNumber(created, 'index', state.members.length)),
					hasIndex: savedIndex != null
				});
			}
		}
		missing.sort(function(a:Dynamic, b:Dynamic):Int return Std.int(a.index) - Std.int(b.index));
		for(item in missing)
		{
			var path:String = Std.string(item.path);
			var created:Dynamic = item.created;
			var sprite:FlxSprite = createVisualElement(Std.string(created.type), Std.string(created.value));
			// Undo / redo recreates the sprite from serialized metadata. Restore the
			// original user-facing name too, otherwise recreated layers all become
			// generic "New Image / Sprite" rows in the hierarchy.
			var createdName:Dynamic = Reflect.field(created, 'name');
			if(createdName != null && StringTools.trim(Std.string(createdName)).length > 0)
				Reflect.setField(sprite, 'name', Std.string(createdName));
			setStableName(state, sprite, path);
			if(item.hasIndex)
			{
				var index:Int = Std.int(Math.max(0, Math.min(state.members.length, item.index)));
				state.insert(index, sprite);
			}
			else
				state.add(sprite);
			targets.set(path, sprite);
		}

		// In preview mode every drawable object is mapped into the canvas, even when
		// it has no saved layout entry. With preview disabled, unedited objects are
		// restored to their original transforms.
		var targetPaths:Array<String> = [];
		for(path in targets.keys()) targetPaths.push(path);
		for(path in targetPaths)
		{
			var sprite:FlxSprite = targets.get(path);
			if(sprite == null) continue;
			var graphic:Dynamic = Reflect.field(sprite, 'graphic');
			if(graphic == null || Reflect.field(graphic, 'isDestroyed') == true)
			{
				// A mod can destroy/unload the graphic while its sprite remains in
				// the group. Drop stale bookkeeping instead of reading invalid frame,
				// camera or text metrics on every frame.
				var appliedStale:AppliedGUITransform = applied.get(sprite);
				if(appliedStale != null) applied.remove(sprite);
				targets.remove(path);
				var stableNames:ObjectMap<FlxSprite, String> = stableNamesByContainer.get(state);
				if(stableNames != null) stableNames.remove(sprite);
				continue;
			}
			var layout:Dynamic = Reflect.field(data, path);
			var previous:AppliedGUITransform = applied.get(sprite);
			if(layout == null && preview == null)
			{
				if(previous != null)
				{
					restoreBase(sprite, previous);
					applied.remove(sprite);
				}
				continue;
			}
			if(layout == null) layout = {};
			if(Type.typeof(layout) != TObject) continue;

			var offsetX:Float = readNumber(layout, 'x', 0);
			var offsetY:Float = readNumber(layout, 'y', 0);
			var scale:Float = readNumber(layout, 'scale', 1);
			var scaleX:Float = readNumber(layout, 'scaleX', scale);
			var scaleY:Float = readNumber(layout, 'scaleY', scale);
			var alpha:Float = readNumber(layout, 'alpha', 1);
			var rotation:Float = readNumber(layout, 'rotation', 0);
			var textOverride:Dynamic = Reflect.field(layout, 'text');
			var baseX:Float = previous != null && sprite.x == previous.outputX ? previous.baseX : sprite.x;
			var baseY:Float = previous != null && sprite.y == previous.outputY ? previous.baseY : sprite.y;
			var baseScaleX:Float = previous != null && sprite.scale.x == previous.outputScaleX ? previous.baseScaleX : sprite.scale.x;
			var baseScaleY:Float = previous != null && sprite.scale.y == previous.outputScaleY ? previous.baseScaleY : sprite.scale.y;
			var baseAlpha:Float = previous != null && sprite.alpha == previous.outputAlpha ? previous.baseAlpha : sprite.alpha;
			var baseRotation:Float = previous != null && sprite.angle == previous.outputRotation ? previous.baseRotation : sprite.angle;
			var visibleOverride:Dynamic = Reflect.field(layout, 'visible');
			var baseVisible:Bool = previous != null && sprite.visible == previous.outputVisible ? previous.baseVisible : sprite.visible;
			var textSprite:FlxText = Std.isOfType(sprite, FlxText) ? cast(sprite, FlxText) : null;
			var baseText:String = textSprite == null ? null : textSprite.text;
			if(textSprite != null && previous != null && textSprite.text == previous.outputText)
				baseText = previous.baseText;
			var outputText:String = textSprite == null ? null : (textOverride == null ? baseText : Std.string(textOverride));
			var spriteCamera:FlxCamera = getSpriteCamera(sprite);
			var cameraZoom:Float = spriteCamera == null || spriteCamera.zoom <= 0 ? 1 : spriteCamera.zoom;
			var cameraScrollX:Float = spriteCamera == null ? 0 : spriteCamera.scroll.x * sprite.scrollFactor.x;
			var cameraScrollY:Float = spriteCamera == null ? 0 : spriteCamera.scroll.y * sprite.scrollFactor.y;
			var appliedTransform:AppliedGUITransform = new AppliedGUITransform(sprite, baseX, baseY, baseText);
			if(previous != null && textSprite != null)
			{
				appliedTransform.baseFont = previous.baseFont;
				appliedTransform.baseTextSize = previous.baseTextSize;
				appliedTransform.baseTextColor = previous.baseTextColor;
				appliedTransform.baseBorderColor = previous.baseBorderColor;
				appliedTransform.baseBorderSize = previous.baseBorderSize;
				appliedTransform.baseAlignment = previous.baseAlignment;
				appliedTransform.baseBorderStyle = previous.baseBorderStyle;
			}
			appliedTransform.baseScaleX = baseScaleX;
			appliedTransform.baseScaleY = baseScaleY;
			appliedTransform.baseAlpha = baseAlpha;
			appliedTransform.baseRotation = baseRotation;
			appliedTransform.baseVisible = baseVisible;
			// Preserve the same camera-space anchor while fitting both screen-fixed
			// and world-scrolled sprites into the preview canvas.
			appliedTransform.outputX = cameraScrollX + previewX / cameraZoom + (baseX + offsetX - cameraScrollX) * previewScale;
			appliedTransform.outputY = cameraScrollY + previewY / cameraZoom + (baseY + offsetY - cameraScrollY) * previewScale;
			appliedTransform.outputScaleX = baseScaleX * scaleX * previewScale;
			appliedTransform.outputScaleY = baseScaleY * scaleY * previewScale;
			appliedTransform.outputAlpha = baseAlpha * alpha;
			appliedTransform.outputRotation = baseRotation + rotation;
			appliedTransform.outputVisible = visibleOverride == null ? baseVisible : cast visibleOverride;
			appliedTransform.outputText = outputText;
			if(textSprite != null && textSprite.text != outputText)
				textSprite.text = outputText;
			if(textSprite != null)
			{
				// Keep the original font and border behavior unless the saved layout
				// explicitly overrides a property. The previous implementation forced
				// every edited FlxText into VCR + OUTLINE, even when only alignment or
				// color was changed, and rebuilt its bitmap on every state update.
				var desiredFont:String = appliedTransform.baseFont == null ? textSprite.font : appliedTransform.baseFont;
				var desiredSize:Int = Reflect.field(layout, 'textSize') == null
					? appliedTransform.baseTextSize : Std.int(readNumber(layout, 'textSize', appliedTransform.baseTextSize));
				var desiredColor:FlxColor = cast (Reflect.field(layout, 'textColor') == null
					? appliedTransform.baseTextColor : Reflect.field(layout, 'textColor'));
				var desiredBorderColor:FlxColor = cast (Reflect.field(layout, 'outlineColor') == null
					? appliedTransform.baseBorderColor : Reflect.field(layout, 'outlineColor'));
				var desiredBorderSize:Float = Reflect.field(layout, 'outlineSize') == null
					? appliedTransform.baseBorderSize : readNumber(layout, 'outlineSize', appliedTransform.baseBorderSize);
				var desiredAlignment:Dynamic = Reflect.field(layout, 'textAlignment') == null
					? appliedTransform.baseAlignment : Reflect.field(layout, 'textAlignment');
				var hasOutlineOverride:Bool = Reflect.field(layout, 'outlineColor') != null || Reflect.field(layout, 'outlineSize') != null;
				var desiredBorderStyle:FlxTextBorderStyle = hasOutlineOverride
					? FlxTextBorderStyle.OUTLINE : appliedTransform.baseBorderStyle;
				if(desiredFont != null && (textSprite.font != desiredFont || textSprite.size != desiredSize
					|| textSprite.color != desiredColor || textSprite.borderColor != desiredBorderColor
					|| textSprite.borderSize != desiredBorderSize || textSprite.alignment != desiredAlignment
					|| textSprite.borderStyle != desiredBorderStyle))
				{
					textSprite.setFormat(desiredFont, desiredSize, desiredColor, desiredAlignment, desiredBorderStyle, desiredBorderColor);
					textSprite.borderSize = desiredBorderSize;
				}
			}
			sprite.setPosition(appliedTransform.outputX, appliedTransform.outputY);
			sprite.scale.set(appliedTransform.outputScaleX, appliedTransform.outputScaleY);
			sprite.updateHitbox();
			sprite.alpha = appliedTransform.outputAlpha;
			sprite.angle = appliedTransform.outputRotation;
			sprite.visible = appliedTransform.outputVisible;
			applied.set(sprite, appliedTransform);
		}
	}

	static function restoreBase(sprite:FlxSprite, old:AppliedGUITransform):Void
	{
		sprite.setPosition(old.baseX, old.baseY);
		sprite.scale.set(old.baseScaleX, old.baseScaleY);
		sprite.updateHitbox();
		sprite.alpha = old.baseAlpha;
		sprite.angle = old.baseRotation;
		sprite.visible = old.baseVisible;
		if(Std.isOfType(sprite, FlxText))
		{
			var text:FlxText = cast sprite;
			if(old.baseText != null) text.text = old.baseText;
			if(old.baseFont != null)
			{
				text.setFormat(old.baseFont, old.baseTextSize, old.baseTextColor, old.baseAlignment, old.baseBorderStyle, old.baseBorderColor);
				text.borderSize = old.baseBorderSize;
			}
		}
	}

	public static function forget(state:FlxGroup):Void
	{
		appliedByContainer.remove(state);
		modByContainer.remove(state);
		targetsByContainer.remove(state);
		stableNamesByContainer.remove(state);
		previewBoundsByContainer.remove(state);
	}

	/** Clone preference-backed JSON records so unsaved editor mutations never
	 * alias the live FlxSave object. These records are JSON data by contract. */
	static function cloneLayoutData(source:Dynamic):Dynamic
	{
		if(source == null) return {};
		try
		{
			return haxe.Json.parse(haxe.Json.stringify(source));
		}
		catch(error:Dynamic)
		{
			throw 'Could not copy GUI layout data safely: ' + Std.string(error);
		}
	}

	static function loadScreen(state:FlxGroup):Dynamic
	{
		var id:String = screenId(state);
		if(layoutsByScreen.exists(id))
			return layoutsByScreen.get(id);

		var data:Dynamic = null;
		#if (MODS_ALLOWED && sys)
		var mod:String = modFor(state);
		if(mod != null && mod.length > 0)
		{
			var file:String = layoutFile(state);
			// Prefer the newest filename, then its backup, then the V2.2 / V2.3
			// 10-hex filename and the pre-hash legacy filename (with backups).
			var previousFile:String = previousHashedLayoutFile(state);
			var legacyFile:String = legacyLayoutFile(state);
			var candidates:Array<String> = [file, file + '.bak', previousFile, previousFile + '.bak', legacyFile, legacyFile + '.bak'];
			for(candidate in candidates)
			{
				if(!FileSystem.exists(candidate)) continue;
				try
				{
					var parsed:Dynamic = haxe.Json.parse(File.getContent(candidate));
					if(parsed == null || Type.typeof(parsed) != TObject)
						throw 'GUI layout root schema is invalid.';
					// A single malformed entry should not discard every valid layout
					// record in the file. sanitizeLayoutData() removes bad entries below.
					data = parsed;
					if(candidate != file)
					{
						trace('Recovered GUI layout from fallback file: ' + candidate);
						// Repair / migrate the preferred file immediately so a later failed
						// save cannot replace the only good backup with a corrupt main file.
						try
						{
							File.copy(candidate, file);
						}
						catch(copyError:Dynamic)
						{
							trace('Could not restore preferred GUI layout file: ' + Std.string(copyError));
						}
					}
					break;
				}
				catch(error:Dynamic)
				{
					trace('Could not read GUI layout $candidate: ' + Std.string(error));
				}
			}
		}
		else
		#end
		{
			var saved:Dynamic = FlxG.save == null || FlxG.save.data == null ? null : FlxG.save.data.guiElementLayouts;
			var savedRecord:Dynamic = saved == null || Type.typeof(saved) != TObject ? null : Reflect.field(saved, id);
			// Never let workspace edits mutate FlxSave.data before the user presses Save.
			data = savedRecord == null ? null : cloneLayoutData(savedRecord);
		}
		data = sanitizeLayoutData(data);
		layoutsByScreen.set(id, data);
		return data;
	}

	/** Normalize external / user-edited layout JSON before any transform is applied. */
	static function sanitizeLayoutData(source:Dynamic):Dynamic
	{
		if(source == null || Type.typeof(source) != TObject)
			return {};
		for(path in Reflect.fields(source))
		{
			var layout:Dynamic = Reflect.field(source, path);
			if(layout == null || Type.typeof(layout) != TObject)
			{
				Reflect.deleteField(source, path);
				continue;
			}
			// Clamp persisted numeric values before they reach Flixel's renderer.
			// The editor UI already enforces these ranges; this protects against
			// malformed or hand-edited JSON (NaN, infinity, negative scale, etc.).
			for(field in ['x', 'y', 'scale', 'scaleX', 'scaleY', 'alpha', 'rotation', 'textSize', 'outlineSize'])
			{
				var rawNumber:Dynamic = Reflect.field(layout, field);
				if(rawNumber == null) continue;
				var parsedNumber:Float = Std.parseFloat(Std.string(rawNumber));
				if(Math.isNaN(parsedNumber) || parsedNumber == Math.POSITIVE_INFINITY || parsedNumber == Math.NEGATIVE_INFINITY)
				{
					Reflect.deleteField(layout, field);
					continue;
				}
				switch(field)
				{
					case 'x', 'y': parsedNumber = Math.max(-100000, Math.min(100000, parsedNumber));
					case 'scale', 'scaleX', 'scaleY': parsedNumber = Math.max(0.05, Math.min(8, parsedNumber));
					case 'alpha': parsedNumber = Math.max(0, Math.min(1, parsedNumber));
					case 'rotation': parsedNumber = Math.max(-36000, Math.min(36000, parsedNumber));
					case 'textSize': parsedNumber = Std.int(Math.max(8, Math.min(160, parsedNumber)));
					case 'outlineSize': parsedNumber = Math.max(0, Math.min(20, parsedNumber));
				}
				Reflect.setField(layout, field, parsedNumber);
			}

			var visible:Dynamic = Reflect.field(layout, 'visible');
			if(visible != null && Type.typeof(visible) != TBool)
				Reflect.deleteField(layout, 'visible');
			var locked:Dynamic = Reflect.field(layout, 'locked');
			if(locked != null && Type.typeof(locked) != TBool)
				Reflect.deleteField(layout, 'locked');

			var textValue:Dynamic = Reflect.field(layout, 'text');
			if(textValue != null && !Std.isOfType(textValue, String))
				Reflect.setField(layout, 'text', Std.string(textValue));
			var alignment:Dynamic = Reflect.field(layout, 'textAlignment');
			if(alignment != null)
			{
				var normalizedAlignment:String = Std.string(alignment).toLowerCase();
				if(normalizedAlignment == 'left' || normalizedAlignment == 'center' || normalizedAlignment == 'right')
					Reflect.setField(layout, 'textAlignment', normalizedAlignment);
				else
					Reflect.deleteField(layout, 'textAlignment');
			}
			for(colorField in ['textColor', 'outlineColor'])
			{
				var colorValue:Dynamic = Reflect.field(layout, colorField);
				if(colorValue != null && Type.typeof(colorValue) != TInt && Type.typeof(colorValue) != TFloat)
					Reflect.deleteField(layout, colorField);
			}

			var created:Dynamic = Reflect.field(layout, 'created');
			if(created != null)
			{
				if(Type.typeof(created) != TObject)
					Reflect.deleteField(layout, 'created');
				else
				{
					var kindValue:Dynamic = Reflect.field(created, 'type');
					var assetValue:Dynamic = Reflect.field(created, 'value');
					var kind:String = kindValue == null ? '' : Std.string(kindValue).toLowerCase();
					if(kind != 'text' && kind != 'rectangle' && kind != 'image' && kind != 'animated' && kind != 'icon')
						Reflect.deleteField(layout, 'created');
					else
					{
						Reflect.setField(created, 'type', kind);
						Reflect.setField(created, 'value', assetValue == null ? '' : Std.string(assetValue));
						var createdName:Dynamic = Reflect.field(created, 'name');
						if(createdName != null && StringTools.trim(Std.string(createdName)).length > 0)
							Reflect.setField(created, 'name', Std.string(createdName));
						else
							Reflect.setField(created, 'name', 'New ' + kind);
					}
				}
			}
		}
		return source;
	}

	static function screenId(state:FlxGroup):String
	{
		var className:String = layoutKey(state);
		#if MODS_ALLOWED
		var mod:String = modFor(state);
		if(mod != null && mod.length > 0)
			return mod + '::' + className;
		#end
		return className;
	}

	static function layoutKey(state:FlxGroup):String
	{
		var className:String = Type.getClassName(Type.getClass(state));
		// Preview substates share the saved layout namespace with the normal
		// custom-screen state so edits made in the integrated editor also appear
		// when the screen is opened from the game's custom-screen menu.
		var customClass:Dynamic = Reflect.field(state, 'guiLayoutClass');
		if(customClass != null && Std.string(customClass).length > 0)
			className = Std.string(customClass);
		var customId:Dynamic = Reflect.field(state, 'guiLayoutId');
		if(customId != null && Std.string(customId).length > 0)
			className += '__' + Std.string(customId);
		return className;
	}

	#if (MODS_ALLOWED && sys)
	static function legacyLayoutFile(state:FlxGroup):String
	{
		var className:String = ~/[^A-Za-z0-9_-]/g.replace(layoutKey(state), '_');
		return Paths.mods(modFor(state) + '/data/gui/layouts/' + className + '.json');
	}

	static function previousHashedLayoutFile(state:FlxGroup):String
	{
		return Paths.mods(modFor(state) + '/data/gui/layouts/' + previousHashedLayoutFileName(layoutKey(state)));
	}

	static function previousHashedLayoutFileName(rawKey:String):String
	{
		var safeKey:String = ~/[^A-Za-z0-9_-]/g.replace(rawKey, '_');
		var digest:String = haxe.crypto.Md5.encode(rawKey).substr(0, 10);
		return safeKey + '_' + digest + '.json';
	}

	static function hashedLayoutFileName(rawKey:String):String
	{
		var safeKey:String = ~/[^A-Za-z0-9_-]/g.replace(rawKey, '_');
		// Keep the filename safely below Windows' per-component limit, while
		// retaining enough digest bits to distinguish sanitized-name collisions.
		if(safeKey.length > 80) safeKey = safeKey.substr(0, 80);
		var digest:String = haxe.crypto.Md5.encode(rawKey).substr(0, 16);
		return safeKey + '_' + digest + '.json';
	}

	static function layoutFile(state:FlxGroup):String
	{
		var rawKey:String = layoutKey(state);
		// Sanitization alone is not injective (for example, "A/B" and "A:B"
		// both become "A_B"). The raw-key digest keeps their files distinct.
		return Paths.mods(modFor(state) + '/data/gui/layouts/' + hashedLayoutFileName(rawKey));
	}

	static function ensureDirectory(path:String):Void
	{
		var current:String = '';
		for(part in path.split('/'))
		{
			if(part.length == 0)
				continue;
			current = current.length == 0 ? part : current + '/' + part;
			if(!FileSystem.exists(current))
				FileSystem.createDirectory(current);
		}
	}

	/** Replace a mod data file while retaining/restoring the previous version if rename fails. */
	static function commitTemporaryFile(file:String, temporary:String):Void
	{
		var backup:String = file + '.bak';
		var hadOriginal:Bool = FileSystem.exists(file);
		try
		{
			if(hadOriginal) File.copy(file, backup);
			if(hadOriginal) FileSystem.deleteFile(file);
			FileSystem.rename(temporary, file);
		}
		catch(error:Dynamic)
		{
			if(hadOriginal && !FileSystem.exists(file) && FileSystem.exists(backup))
			{
				try
				{
					File.copy(backup, file);
				}
				catch(restoreError:Dynamic)
				{
					trace('Failed to restore GUI layout backup $backup: ' + Std.string(restoreError));
				}
			}
			if(FileSystem.exists(temporary))
			{
				try
				{
					FileSystem.deleteFile(temporary);
				}
				catch(cleanupError:Dynamic) {}
			}
			throw error;
		}
	}
	#end

	#if MODS_ALLOWED
	static function modFor(state:FlxGroup):String
	{
		if(!modByContainer.exists(state))
		{
			var mod:String = Mods.currentModDirectory;
			modByContainer.set(state, mod == null ? '' : mod);
		}
		return modByContainer.get(state);
	}
	#end

	static function readNumber(source:Dynamic, field:String, fallback:Float):Float
	{
		var value:Dynamic = Reflect.field(source, field);
		if(value == null) return fallback;
		var number:Float = Std.parseFloat(Std.string(value));
		return Math.isNaN(number) || number == Math.POSITIVE_INFINITY || number == Math.NEGATIVE_INFINITY ? fallback : number;
	}
}
