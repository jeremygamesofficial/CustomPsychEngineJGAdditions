package states.editors;

using StringTools;

import flixel.addons.ui.FlxUIDropDownMenu;
import flixel.addons.ui.FlxUIInputText;
import flixel.ui.FlxButton;
import openfl.events.Event;
import openfl.events.IOErrorEvent;
import openfl.net.FileReference;
import objects.Note;
import objects.NoteSplash;
import objects.NoteSplash.NoteSplashAnim;
import objects.NoteSplash.NoteSplashConfig;
import objects.StrumNote;

class NoteSplashEditorState extends MusicBeatState
{
	var textureInput:FlxUIInputText;
	var animNameInput:FlxUIInputText;
	var prefixInput:FlxUIInputText;
	var noteDataInput:FlxUIInputText;
	var indicesInput:FlxUIInputText;
	var minFpsInput:FlxUIInputText;
	var maxFpsInput:FlxUIInputText;
	var offsetXInput:FlxUIInputText;
	var offsetYInput:FlxUIInputText;
	var scaleInput:FlxUIInputText;
	var animationDropdown:FlxUIDropDownMenu;
	var statusText:FlxText;
	var flagsText:FlxText;
	var config:NoteSplashConfig;
	var selectedAnimation:String;
	var texture:String = NoteSplash.defaultNoteSplash;
	var preview:FlxSprite;
	var strums:FlxTypedGroup<StrumNote>;
	var saveFile:FileReference;

	override function create()
	{
		FlxG.mouse.visible = true;
		FlxG.camera.bgColor = FlxColor.fromRGB(55, 55, 65);

		var title = new FlxText(20, 12, 0, "Note Splash Editor", 24);
		title.setFormat(Paths.font("vcr.ttf"), 24, FlxColor.WHITE);
		add(title);
		add(new FlxText(20, 42, 0, "Legacy .txt splash configs load automatically. Saving exports the editable JSON format.", 14));

		strums = new FlxTypedGroup<StrumNote>();
		for(i in 0...Note.colArray.length)
		{
			var strum = new StrumNote(390 + i * 145, 180, i, 0);
			strum.playAnim("static");
			strums.add(strum);
		}
		add(strums);

		preview = new FlxSprite();
		add(preview);

		addLabel(20, 82, "Texture");
		textureInput = input(20, 101, 260, texture);
		add(textureInput);
		add(new FlxButton(290, 100, "Load", loadTexture));

		addLabel(20, 145, "Animations");
		animationDropdown = new FlxUIDropDownMenu(20, 165, FlxUIDropDownMenu.makeStrIdLabelArray([""], true), selectAnimation);
		add(animationDropdown);

		addLabel(20, 205, "Animation name");
		animNameInput = input(20, 224, 160, "");
		add(animNameInput);
		addLabel(195, 205, "Note data");
		noteDataInput = input(195, 224, 85, "0");
		add(noteDataInput);

		addLabel(20, 260, "Atlas prefix");
		prefixInput = input(20, 279, 260, "");
		add(prefixInput);

		addLabel(20, 315, "Frame indices (optional, comma-separated)");
		indicesInput = input(20, 334, 260, "");
		add(indicesInput);

		addLabel(20, 370, "Min FPS");
		minFpsInput = input(20, 389, 80, "22");
		add(minFpsInput);
		addLabel(110, 370, "Max FPS");
		maxFpsInput = input(110, 389, 80, "26");
		add(maxFpsInput);

		addLabel(20, 425, "Offset X");
		offsetXInput = input(20, 444, 80, "0");
		add(offsetXInput);
		addLabel(110, 425, "Offset Y");
		offsetYInput = input(110, 444, 80, "0");
		add(offsetYInput);

		addLabel(20, 480, "Scale");
		scaleInput = input(20, 499, 80, "1");
		add(scaleInput);
		add(new FlxButton(110, 499, "Toggle RGB", toggleRGB));
		add(new FlxButton(220, 499, "Toggle Pixel", togglePixel));
		flagsText = new FlxText(20, 525, 350, "", 14);
		add(flagsText);

		add(new FlxButton(20, 555, "Add / Update", updateAnimation));
		add(new FlxButton(130, 555, "Remove", removeAnimation));
		add(new FlxButton(220, 555, "Save JSON", saveConfig));
		add(new FlxButton(20, 595, "Back", goBack));

		statusText = new FlxText(20, 640, FlxG.width - 40, "", 16);
		statusText.setFormat(Paths.font("vcr.ttf"), 16, FlxColor.WHITE);
		add(statusText);

		loadTexture();
		super.create();
	}

	function addLabel(x:Float, y:Float, text:String):Void
	{
		add(new FlxText(x, y, 0, text, 14));
	}

	function input(x:Float, y:Float, width:Int, text:String):FlxUIInputText
	{
		return new FlxUIInputText(x, y, width, text, 12);
	}

	function loadTexture():Void
	{
		texture = StringTools.trim(textureInput.text);
		if(texture.length < 1)
			texture = NoteSplash.defaultNoteSplash;
		textureInput.text = texture;

		if(!Paths.fileExists('images/$texture.png', IMAGE))
		{
			config = newConfig();
			selectedAnimation = null;
			updateFlagsText();
			refreshDropdown();
			preview.visible = false;
			statusText.text = 'Could not find images/$texture.png';
			return;
		}

		NoteSplash.configs.clear();
		config = NoteSplash.precacheConfig(texture);
		if(config == null)
		{
			config = newConfig();
		}
		else if(config.animations == null)
		{
			config = convertLegacyConfig(config);
		}
		updateFlagsText();

		refreshDropdown();
		selectedAnimation = null;
		var names = animationNames();
		if(names.length > 0)
		{
			selectedAnimation = names[0];
			animationDropdown.selectedLabel = selectedAnimation;
			selectAnimation(selectedAnimation);
		}
		else
			clearAnimationFields();

		refreshPreview();
		statusText.text = 'Loaded $texture';
	}

	function newConfig():NoteSplashConfig
	{
		return {
			anim: "",
			minFps: 22,
			maxFps: 26,
			offsets: [[0, 0]],
			animations: new Map<String, NoteSplashAnim>(),
			scale: 1,
			allowRGB: true,
			allowPixel: true,
			rgb: null
		};
	}

	function convertLegacyConfig(legacy:NoteSplashConfig):NoteSplashConfig
	{
		var converted = newConfig();
		converted.anim = legacy.anim;
		converted.minFps = legacy.minFps;
		converted.maxFps = legacy.maxFps;
		converted.offsets = legacy.offsets;

		var variants:Int = Std.int(Math.ceil(legacy.offsets.length / Note.colArray.length));
		if(variants < 1) variants = 1;
		for(variant in 0...variants)
		{
			for(direction in 0...Note.colArray.length)
			{
				var noteData:Int = variant * Note.colArray.length + direction;
				var color:String = Note.colArray[direction];
				var name:String = variant == 0 ? color : '$color${variant + 1}';
				var offset:Array<Float> = legacy.offsets[noteData % legacy.offsets.length];
				converted.animations.set(name, {
					name: name,
					noteData: noteData,
					prefix: '${legacy.anim} $color ${variant + 1}',
					indices: [],
					offsets: offset != null ? offset.copy() : [0, 0],
					fps: [legacy.minFps, legacy.maxFps]
				});
			}
		}
		return converted;
	}

	function animationNames():Array<String>
	{
		var names:Array<String> = [];
		if(config != null && config.animations != null)
			for(name in config.animations.keys())
				names.push(name);
		names.sort(Reflect.compare);
		return names;
	}

	function selectAnimation(name:String):Void
	{
		if(name == null || name.length < 1 || config == null || config.animations == null || !config.animations.exists(name))
			return;
		var anim = config.animations.get(name);
		selectedAnimation = name;
		animNameInput.text = anim.name;
		prefixInput.text = anim.prefix;
		noteDataInput.text = Std.string(anim.noteData);
		indicesInput.text = anim.indices != null ? anim.indices.join(",") : "";
		minFpsInput.text = anim.fps != null && anim.fps.length > 0 ? Std.string(anim.fps[0]) : "22";
		maxFpsInput.text = anim.fps != null && anim.fps.length > 1 ? Std.string(anim.fps[1]) : "26";
		offsetXInput.text = anim.offsets != null && anim.offsets.length > 0 ? Std.string(anim.offsets[0]) : "0";
		offsetYInput.text = anim.offsets != null && anim.offsets.length > 1 ? Std.string(anim.offsets[1]) : "0";
		scaleInput.text = Std.string(config.scale != null ? config.scale : 1);
		refreshPreview();
	}

	function updateAnimation():Void
	{
		var name = StringTools.trim(animNameInput.text);
		var prefix = StringTools.trim(prefixInput.text);
		var noteData = Std.parseInt(noteDataInput.text);
		var minFps = Std.parseInt(minFpsInput.text);
		var maxFps = Std.parseInt(maxFpsInput.text);
		var offsetX = Std.parseFloat(offsetXInput.text);
		var offsetY = Std.parseFloat(offsetYInput.text);
		var scale = Std.parseFloat(scaleInput.text);

		if(name.length < 1 || prefix.length < 1 || noteData == null || minFps == null || maxFps == null
			|| minFps < 1 || maxFps < minFps || Math.isNaN(offsetX) || Math.isNaN(offsetY) || Math.isNaN(scale) || scale <= 0)
		{
			statusText.text = "Invalid animation fields. Check name, prefix, note data, FPS, offsets, and scale.";
			return;
		}

		var indices:Array<Int> = [];
		var indicesText = StringTools.trim(indicesInput.text);
		if(indicesText.length > 0)
		{
			for(part in indicesText.split(","))
			{
				var index = Std.parseInt(StringTools.trim(part));
				if(index == null || index < 0)
				{
					statusText.text = "Frame indices must be non-negative integers separated by commas.";
					return;
				}
				indices.push(index);
			}
		}

		config.animations.set(name, {
			name: name,
			noteData: noteData,
			prefix: prefix,
			indices: indices,
			offsets: [offsetX, offsetY],
			fps: [minFps, maxFps]
		});
		if(selectedAnimation != null && selectedAnimation != name)
			config.animations.remove(selectedAnimation);
		config.scale = scale;
		selectedAnimation = name;
		refreshDropdown();
		selectAnimation(name);
		statusText.text = 'Updated "$name"';
	}

	function removeAnimation():Void
	{
		if(selectedAnimation == null || config.animations == null || !config.animations.exists(selectedAnimation))
			return;
		config.animations.remove(selectedAnimation);
		selectedAnimation = null;
		refreshDropdown();
		clearAnimationFields();
		refreshPreview();
		statusText.text = "Animation removed";
	}

	function clearAnimationFields():Void
	{
		animNameInput.text = "";
		prefixInput.text = "";
		noteDataInput.text = "0";
		indicesInput.text = "";
		minFpsInput.text = "22";
		maxFpsInput.text = "26";
		offsetXInput.text = "0";
		offsetYInput.text = "0";
		scaleInput.text = config != null && config.scale != null ? Std.string(config.scale) : "1";
	}

	function toggleRGB():Void
	{
		config.allowRGB = config.allowRGB != true;
		updateFlagsText();
	}

	function togglePixel():Void
	{
		config.allowPixel = config.allowPixel != true;
		updateFlagsText();
	}

	function updateFlagsText():Void
	{
		flagsText.text = 'Allow RGB: ${config.allowRGB == true ? "Yes" : "No"}    Allow Pixel Effects: ${config.allowPixel == true ? "Yes" : "No"}';
	}

	function refreshDropdown():Void
	{
		var names = animationNames();
		if(names.length < 1) names.push("");
		animationDropdown.setData(FlxUIDropDownMenu.makeStrIdLabelArray(names, true));
		if(selectedAnimation != null)
			animationDropdown.selectedLabel = selectedAnimation;
	}

	function refreshPreview():Void
	{
		preview.animation.destroyAnimations();
		preview.frames = Paths.getSparrowAtlas(texture);
		preview.visible = false;
		preview.scale.set(config.scale != null ? config.scale : 1, config.scale != null ? config.scale : 1);
		if(selectedAnimation != null && config.animations.exists(selectedAnimation))
		{
			var anim = config.animations.get(selectedAnimation);
			if(anim.indices != null && anim.indices.length > 0)
				preview.animation.addByIndices(anim.name, anim.prefix, anim.indices, "", anim.fps[1], false);
			else
				preview.animation.addByPrefix(anim.name, anim.prefix, anim.fps[1], false);
			preview.animation.play(anim.name, true);
			preview.offset.set(anim.offsets[0], anim.offsets[1]);
			preview.screenCenter(X);
			preview.y = 300;
			preview.visible = true;
		}
	}

	function saveConfig():Void
	{
		if(config == null || config.animations == null || countAnimations() < 1)
		{
			statusText.text = "Add at least one animation before saving.";
			return;
		}
		var scale = Std.parseFloat(scaleInput.text);
		if(Math.isNaN(scale) || scale <= 0)
		{
			statusText.text = "Scale must be a positive number.";
			return;
		}
		config.scale = scale;

		var animations:Dynamic = {};
		for(name in config.animations.keys())
			Reflect.setField(animations, name, config.animations.get(name));
		var output:Dynamic = {
			animations: animations,
			scale: config.scale != null ? config.scale : 1,
			allowRGB: config.allowRGB != null ? config.allowRGB : true,
			allowPixel: config.allowPixel != null ? config.allowPixel : true,
			rgb: config.rgb
		};
		saveFile = new FileReference();
		saveFile.addEventListener(Event.COMPLETE, onSaveComplete);
		saveFile.addEventListener(Event.CANCEL, onSaveCancel);
		saveFile.addEventListener(IOErrorEvent.IO_ERROR, onSaveError);
		saveFile.save(haxe.Json.stringify(output, "\t"), texture.split("/").pop() + ".json");
	}

	function countAnimations():Int
	{
		var count = 0;
		for(_ in config.animations) count++;
		return count;
	}

	function onSaveComplete(_):Void
	{
		clearSaveListeners();
		statusText.text = "JSON config saved";
	}

	function onSaveCancel(_):Void
	{
		clearSaveListeners();
		statusText.text = "Save cancelled";
	}

	function onSaveError(_):Void
	{
		clearSaveListeners();
		statusText.text = "Could not save JSON config";
	}

	function clearSaveListeners():Void
	{
		if(saveFile == null) return;
		saveFile.removeEventListener(Event.COMPLETE, onSaveComplete);
		saveFile.removeEventListener(Event.CANCEL, onSaveCancel);
		saveFile.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
		saveFile = null;
	}

	function goBack():Void
	{
		MusicBeatState.switchState(new MasterEditorMenu());
		FlxG.mouse.visible = false;
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);
		if(controls.BACK)
			goBack();
		else if(FlxG.keys.justPressed.SPACE && selectedAnimation != null)
			refreshPreview();
	}

	override function destroy():Void
	{
		NoteSplash.configs.clear();
		if(saveFile != null)
			clearSaveListeners();
		super.destroy();
	}
}
