package states.editors;

import backend.StageData;
import backend.StageData.StageFile;
import flixel.addons.display.FlxBackdrop;
import flixel.addons.display.FlxGridOverlay;
import flixel.addons.ui.FlxUI;
import flixel.addons.ui.FlxUICheckBox;
import flixel.addons.ui.FlxUIInputText;
import flixel.addons.ui.FlxUINumericStepper;
import flixel.addons.ui.FlxUITabMenu;
import flixel.addons.ui.FlxUIDropDownMenu;
import flixel.ui.FlxButton;
import haxe.ds.IntMap;
import openfl.events.Event;
import openfl.events.IOErrorEvent;
import openfl.net.FileReference;
import objects.Character;

class StageEditorState extends MusicBeatState
{
	var stageName:String;
	var stageJson:StageFile;
	var gf:Character;
	var dad:Character;
	var boyfriend:Character;
	var actorSprites:Map<String, Character> = [];
	var spriteByIndex:IntMap<FlxSprite> = new IntMap<FlxSprite>();
	var customSprites:Array<FlxSprite> = [];
	var selectedObjectIndex:Int = -1;
	var selectedActor:String = 'boyfriend';
	var dragging:Bool = false;
	var dragOffset:FlxPoint = FlxPoint.get();
	var dragMouse:FlxPoint = FlxPoint.get();
	var camGame:FlxCamera;
	var camHUD:FlxCamera;
	var UI_box:FlxUITabMenu;
	var statusText:FlxText;
	var helpText:FlxText;
	var selectionLabel:FlxText;
	var selectionOutline:Array<FlxSprite> = [];
	var stageInput:FlxUIInputText;
	var directoryInput:FlxUIInputText;
	var stageUIInput:FlxUIInputText;
	var zoomStepper:FlxUINumericStepper;
	var cameraSpeedStepper:FlxUINumericStepper;
	var hideGirlfriendCheckbox:FlxUICheckBox;
	var pixelStageCheckbox:FlxUICheckBox;
	var actorDropdown:FlxUIDropDownMenu;
	var characterInput:FlxUIInputText;
	var actorXStepper:FlxUINumericStepper;
	var actorYStepper:FlxUINumericStepper;
	var cameraXStepper:FlxUINumericStepper;
	var cameraYStepper:FlxUINumericStepper;
	var objectTypeDropdown:FlxUIDropDownMenu;
	var objectNameInput:FlxUIInputText;
	var objectImageInput:FlxUIInputText;
	var objectXStepper:FlxUINumericStepper;
	var objectYStepper:FlxUINumericStepper;
	var objectScaleXStepper:FlxUINumericStepper;
	var objectScaleYStepper:FlxUINumericStepper;
	var objectScrollXStepper:FlxUINumericStepper;
	var objectScrollYStepper:FlxUINumericStepper;
	var objectAlphaStepper:FlxUINumericStepper;
	var objectAngleStepper:FlxUINumericStepper;
	var objectColorInput:FlxUIInputText;
	var blockTyping:Array<FlxUIInputText> = [];
	var blockTypingStepper:Array<FlxUINumericStepper> = [];
	var file:FileReference;

	public function new(stageToLoad:String = 'stage')
	{
		stageName = stageToLoad;
		super();
	}

	override function create()
	{
		FlxG.camera.bgColor = 0xFF303030;
		camGame = initPsychCamera();
		camHUD = new FlxCamera();
		camHUD.bgColor.alpha = 0;
		FlxG.cameras.add(camHUD, false);

		var grid:FlxBackdrop = new FlxBackdrop(FlxGridOverlay.createGrid(50, 50, 100, 100, true, 0xFFAAAAAA, 0xFF555555));
		grid.cameras = [camGame];
		add(grid);

		statusText = new FlxText(10, FlxG.height - 28, FlxG.width - 20, '', 16);
		statusText.setFormat(Paths.font('vcr.ttf'), 16, FlxColor.WHITE, LEFT, OUTLINE, FlxColor.BLACK);
		statusText.scrollFactor.set();
		statusText.cameras = [camHUD];
		add(statusText);

		helpText = new FlxText(10, 10, FlxG.width - 400,
			'Stage Editor: click/drag objects; arrows move selection. Shift = 10px, Ctrl = 0.1px. Tab selects next. Ctrl+D duplicates. E/Q zoom, I/J/K/L pan, F focus, Ctrl+S save, Esc back.',
			14);
		helpText.setFormat(Paths.font('vcr.ttf'), 14, FlxColor.WHITE, LEFT, OUTLINE, FlxColor.BLACK);
		helpText.scrollFactor.set();
		helpText.cameras = [camHUD];
		add(helpText);

		for (_ in 0...4)
		{
			var outline:FlxSprite = new FlxSprite().makeGraphic(1, 1, FlxColor.LIME);
			outline.alpha = 0.9;
			outline.visible = false;
			outline.cameras = [camGame];
			selectionOutline.push(outline);
			add(outline);
		}

		loadStage(stageName, false);
		buildUI();
		refreshStageControls();
		FlxG.mouse.visible = true;
		super.create();
	}

	function buildUI():Void
	{
		var tabs = [
			{name: 'Stage', label: 'Stage'},
			{name: 'Characters', label: 'Characters'},
			{name: 'Objects', label: 'Objects'}
		];
		UI_box = new FlxUITabMenu(null, tabs, true);
		UI_box.resize(370, 590);
		UI_box.x = FlxG.width - UI_box.width - 10;
		UI_box.y = 10;
		UI_box.scrollFactor.set();
		UI_box.alpha = 0.92;
		UI_box.cameras = [camHUD];
		addStageTab();
		addCharacterTab();
		addObjectTab();
		add(UI_box);
	}

	function addStageTab():Void
	{
		var group = new FlxUI(null, UI_box);
		group.name = 'Stage';

		stageInput = new FlxUIInputText(10, 28, 155, stageName, 8);
		directoryInput = new FlxUIInputText(10, 78, 155, '', 8);
		stageUIInput = new FlxUIInputText(10, 128, 155, '', 8);
		blockTyping.push(stageInput);
		blockTyping.push(directoryInput);
		blockTyping.push(stageUIInput);

		zoomStepper = new FlxUINumericStepper(10, 180, 0.05, 0.9, 0.1, 2, 2);
		cameraSpeedStepper = new FlxUINumericStepper(10, 230, 0.05, 1, 0, 10, 2);
		blockTypingStepper.push(zoomStepper);
		blockTypingStepper.push(cameraSpeedStepper);

		hideGirlfriendCheckbox = new FlxUICheckBox(10, 280, null, null, 'Hide Girlfriend', 180);
		hideGirlfriendCheckbox.callback = function()
		{
			if(stageJson != null)
			{
				stageJson.hide_girlfriend = hideGirlfriendCheckbox.checked;
				if(gf != null) gf.visible = !hideGirlfriendCheckbox.checked;
			}
		};
		pixelStageCheckbox = new FlxUICheckBox(10, 305, null, null, 'Pixel Stage', 180);
		pixelStageCheckbox.callback = function()
		{
			if(stageJson != null) stageJson.isPixelStage = pixelStageCheckbox.checked;
		};

		var loadButton = new FlxButton(10, 350, 'Load Stage', function() loadStage(stageInput.text.trim(), true));
		var newButton = new FlxButton(115, 350, 'New Stage', function() createNewStage());
		var saveButton = new FlxButton(220, 350, 'Save JSON', function() saveStage());
		var refreshButton = new FlxButton(10, 390, 'Refresh Preview', function() reloadStagePreview(selectedObjectIndex));

		addLabel(group, 10, 10, 'Stage name:');
		addLabel(group, 10, 60, 'Asset directory:');
		addLabel(group, 10, 110, 'HUD skin:');
		addLabel(group, 10, 160, 'Default camera zoom:');
		addLabel(group, 10, 210, 'Camera follow speed:');
		group.add(stageInput);
		group.add(directoryInput);
		group.add(stageUIInput);
		group.add(zoomStepper);
		group.add(cameraSpeedStepper);
		group.add(hideGirlfriendCheckbox);
		group.add(pixelStageCheckbox);
		group.add(loadButton);
		group.add(newButton);
		group.add(saveButton);
		group.add(refreshButton);
		UI_box.addGroup(group);
	}

	function addCharacterTab():Void
	{
		var group = new FlxUI(null, UI_box);
		group.name = 'Characters';

		actorDropdown = new FlxUIDropDownMenu(10, 30, FlxUIDropDownMenu.makeStrIdLabelArray(['gf', 'dad', 'boyfriend'], true),
			function(value:String)
			{
				selectedActor = value;
				selectActorEntry();
				refreshActorControls();
			});
		characterInput = new FlxUIInputText(10, 82, 155, 'gf', 8);
		blockTyping.push(characterInput);
		var applyCharacterButton = new FlxButton(175, 82, 'Apply Character', function() applyCharacter());

		actorXStepper = new FlxUINumericStepper(10, 145, 1, 0, -9000, 9000, 1);
		actorYStepper = new FlxUINumericStepper(110, 145, 1, 0, -9000, 9000, 1);
		cameraXStepper = new FlxUINumericStepper(10, 205, 1, 0, -9000, 9000, 1);
		cameraYStepper = new FlxUINumericStepper(110, 205, 1, 0, -9000, 9000, 1);
		for (stepper in [actorXStepper, actorYStepper, cameraXStepper, cameraYStepper])
			blockTypingStepper.push(stepper);

		var focusButton = new FlxButton(10, 265, 'Focus Selected Character', function()
		{
			var actor = actorSprites.get(selectedActor);
			if(actor != null) focusCamera(actor);
		});

		addLabel(group, 10, 10, 'Character anchor:');
		addLabel(group, 10, 62, 'Character ID:');
		addLabel(group, 10, 125, 'Position X / Y:');
		addLabel(group, 10, 185, 'Camera offset X / Y:');
		group.add(actorDropdown);
		group.add(characterInput);
		group.add(applyCharacterButton);
		group.add(actorXStepper);
		group.add(actorYStepper);
		group.add(cameraXStepper);
		group.add(cameraYStepper);
		group.add(focusButton);
		UI_box.addGroup(group);
	}

	function addObjectTab():Void
	{
		var group = new FlxUI(null, UI_box);
		group.name = 'Objects';

		objectTypeDropdown = new FlxUIDropDownMenu(10, 30, FlxUIDropDownMenu.makeStrIdLabelArray(['sprite', 'square'], true));
		objectTypeDropdown.selectedLabel = 'sprite';
		objectNameInput = new FlxUIInputText(10, 80, 155, '', 8);
		objectImageInput = new FlxUIInputText(10, 130, 155, '', 8);
		objectColorInput = new FlxUIInputText(10, 488, 155, 'FFFFFF', 8);
		for (input in [objectNameInput, objectImageInput, objectColorInput])
			blockTyping.push(input);

		var addButton = new FlxButton(175, 80, 'Add Object', function() addObject());
		selectionLabel = new FlxText(10, 180, 310, 'No object selected', 12);
		var previousButton = new FlxButton(10, 205, '< Previous', function() selectNextObject(-1));
		var nextButton = new FlxButton(115, 205, 'Next >', function() selectNextObject(1));

		objectXStepper = new FlxUINumericStepper(10, 260, 1, 0, -9000, 9000, 1);
		objectYStepper = new FlxUINumericStepper(110, 260, 1, 0, -9000, 9000, 1);
		objectScaleXStepper = new FlxUINumericStepper(10, 310, 0.1, 1, 0.01, 100, 2);
		objectScaleYStepper = new FlxUINumericStepper(110, 310, 0.1, 1, 0.01, 100, 2);
		objectScrollXStepper = new FlxUINumericStepper(10, 360, 0.05, 1, 0, 10, 2);
		objectScrollYStepper = new FlxUINumericStepper(110, 360, 0.05, 1, 0, 10, 2);
		objectAlphaStepper = new FlxUINumericStepper(10, 410, 0.05, 1, 0, 1, 2);
		objectAngleStepper = new FlxUINumericStepper(110, 410, 1, 0, -360, 360, 1);
		for (stepper in [objectXStepper, objectYStepper, objectScaleXStepper, objectScaleYStepper,
			objectScrollXStepper, objectScrollYStepper, objectAlphaStepper, objectAngleStepper])
			blockTypingStepper.push(stepper);

		var applyButton = new FlxButton(10, 530, 'Apply Properties', function() applyObjectProperties());
		var deleteButton = new FlxButton(130, 530, 'Delete', function() deleteSelectedObject());
		var moveUpButton = new FlxButton(10, 560, 'Layer Up', function() moveSelectedObject(1));
		var moveDownButton = new FlxButton(130, 560, 'Layer Down', function() moveSelectedObject(-1));
		var duplicateButton = new FlxButton(220, 560, 'Duplicate', function() duplicateSelectedObject());

		addLabel(group, 10, 10, 'New object type:');
		addLabel(group, 10, 60, 'Object name:');
		addLabel(group, 10, 110, 'Image path (sprites):');
		addLabel(group, 10, 240, 'Position X / Y:');
		addLabel(group, 10, 290, 'Scale X / Y:');
		addLabel(group, 10, 340, 'Scroll X / Y:');
		addLabel(group, 10, 390, 'Alpha / angle:');
		addLabel(group, 10, 468, 'Color (hex):');
		group.add(objectTypeDropdown);
		group.add(objectNameInput);
		group.add(objectImageInput);
		group.add(objectColorInput);
		group.add(addButton);
		group.add(selectionLabel);
		group.add(previousButton);
		group.add(nextButton);
		group.add(objectXStepper);
		group.add(objectYStepper);
		group.add(objectScaleXStepper);
		group.add(objectScaleYStepper);
		group.add(objectScrollXStepper);
		group.add(objectScrollYStepper);
		group.add(objectAlphaStepper);
		group.add(objectAngleStepper);
		group.add(applyButton);
		group.add(deleteButton);
		group.add(moveUpButton);
		group.add(moveDownButton);
		group.add(duplicateButton);
		UI_box.addGroup(group);
	}

	function addLabel(group:FlxUI, x:Float, y:Float, text:String):Void
	{
		var label:FlxText = new FlxText(x, y, 250, text, 12);
		label.scrollFactor.set();
		group.add(label);
	}

	function loadStage(name:String, reportMissing:Bool):Void
	{
		if(name == null || name.length == 0)
		{
			setStatus('Enter a stage file name first.');
			return;
		}

		var loaded:StageFile = StageData.getStageFile(name);
		if(loaded == null)
		{
			if(reportMissing)
			{
				setStatus('Stage "$name" was not found. Use New Stage to create one.');
				return;
			}
			loaded = StageData.dummy();
			setStatus('Stage "$name" was not found; showing a new-stage template.');
		}
		else
			setStatus('Loaded stage "$name".');

		stageName = name;
		stageJson = loaded;
		normalizeStageData();
		refreshStageControls();
		reloadStagePreview();
	}

	function createNewStage():Void
	{
		stageName = stageInput.text.trim();
		if(stageName.length == 0) stageName = 'stage';
		stageJson = StageData.dummy();
		normalizeStageData();
		refreshStageControls();
		reloadStagePreview();
		setStatus('Created a new stage template. Save JSON to export it.');
	}

	function normalizeStageData():Void
	{
		var defaults = StageData.dummy();
		if(stageJson.directory == null) stageJson.directory = defaults.directory;
		stageJson.defaultZoom = numberOr(stageJson.defaultZoom, defaults.defaultZoom);
		if(stageJson.defaultZoom <= 0) stageJson.defaultZoom = defaults.defaultZoom;
		if(stageJson.stageUI == null) stageJson.stageUI = '';
		if(stageJson.boyfriend == null || stageJson.boyfriend.length < 2) stageJson.boyfriend = defaults.boyfriend.copy();
		if(stageJson.girlfriend == null || stageJson.girlfriend.length < 2) stageJson.girlfriend = defaults.girlfriend.copy();
		if(stageJson.opponent == null || stageJson.opponent.length < 2) stageJson.opponent = defaults.opponent.copy();
		if(stageJson.camera_boyfriend == null || stageJson.camera_boyfriend.length < 2) stageJson.camera_boyfriend = [0, 0];
		if(stageJson.camera_girlfriend == null || stageJson.camera_girlfriend.length < 2) stageJson.camera_girlfriend = [0, 0];
		if(stageJson.camera_opponent == null || stageJson.camera_opponent.length < 2) stageJson.camera_opponent = [0, 0];
		stageJson.boyfriend[0] = numberOr(stageJson.boyfriend[0], defaults.boyfriend[0]);
		stageJson.boyfriend[1] = numberOr(stageJson.boyfriend[1], defaults.boyfriend[1]);
		stageJson.girlfriend[0] = numberOr(stageJson.girlfriend[0], defaults.girlfriend[0]);
		stageJson.girlfriend[1] = numberOr(stageJson.girlfriend[1], defaults.girlfriend[1]);
		stageJson.opponent[0] = numberOr(stageJson.opponent[0], defaults.opponent[0]);
		stageJson.opponent[1] = numberOr(stageJson.opponent[1], defaults.opponent[1]);
		stageJson.camera_boyfriend[0] = numberOr(stageJson.camera_boyfriend[0], 0);
		stageJson.camera_boyfriend[1] = numberOr(stageJson.camera_boyfriend[1], 0);
		stageJson.camera_girlfriend[0] = numberOr(stageJson.camera_girlfriend[0], 0);
		stageJson.camera_girlfriend[1] = numberOr(stageJson.camera_girlfriend[1], 0);
		stageJson.camera_opponent[0] = numberOr(stageJson.camera_opponent[0], 0);
		stageJson.camera_opponent[1] = numberOr(stageJson.camera_opponent[1], 0);
		stageJson.camera_speed = numberOr(stageJson.camera_speed, 1);
		if(Reflect.field(stageJson, 'hide_girlfriend') == null) stageJson.hide_girlfriend = false;
		if(stageJson.objects == null) stageJson.objects = [];

		var usedNames:Array<String> = [];
		for (index => object in stageJson.objects)
		{
			if(object == null || object.type == null) continue;
			if(StageData.reservedNames.contains(Std.string(object.type))) continue;
			var name:String = object.name == null ? '' : Std.string(object.name).trim();
			if(name.length == 0 || StageData.reservedNames.contains(name) || usedNames.contains(name))
			{
				name = 'stageObject$index';
				while(usedNames.contains(name) || StageData.reservedNames.contains(name)) name += '_';
				object.name = name;
			}
			usedNames.push(name);
		}

		for (anchor in ['gf', 'dad', 'boyfriend'])
		{
			var found:Bool = false;
			for (object in stageJson.objects)
				if(object != null && (object.type == anchor || object.type == anchor + 'Group'))
				{
					found = true;
					break;
				}
			if(!found) stageJson.objects.push({type: anchor});
		}

		if(stageJson._editorMeta == null) stageJson._editorMeta = {};
		for (actor in ['gf', 'dad', 'boyfriend'])
			if(Reflect.field(stageJson._editorMeta, actor) == null)
				Reflect.setField(stageJson._editorMeta, actor, actor == 'boyfriend' ? 'bf' : actor);
	}

	function refreshStageControls():Void
	{
		if(stageJson == null) return;
		if(stageInput != null) stageInput.text = stageName;
		if(directoryInput != null) directoryInput.text = stageJson.directory;
		if(stageUIInput != null) stageUIInput.text = stageJson.stageUI;
		if(zoomStepper != null) zoomStepper.value = stageJson.defaultZoom;
		if(cameraSpeedStepper != null) cameraSpeedStepper.value = numberOr(stageJson.camera_speed, 1);
		if(hideGirlfriendCheckbox != null) hideGirlfriendCheckbox.checked = stageJson.hide_girlfriend;
		if(pixelStageCheckbox != null) pixelStageCheckbox.checked = stageJson.isPixelStage == true;
		updateCurrentLevel();
		refreshActorControls();
		refreshObjectControls();
	}

	function updateCurrentLevel():Void
	{
		var directory:String = stageJson != null && stageJson.directory != null && stageJson.directory.length > 0
			? stageJson.directory : 'shared';
		Paths.setCurrentLevel(directory);
	}

	function reloadStagePreview(?selectIndex:Int = 0):Void
	{
		for (sprite in customSprites)
		{
			remove(sprite, true);
			sprite.destroy();
		}
		customSprites = [];

		for (actor in [gf, dad, boyfriend])
			if(actor != null)
			{
				remove(actor, true);
				actor.destroy();
			}
		actorSprites = [];
		spriteByIndex = new IntMap<FlxSprite>();

		updateCurrentLevel();
		gf = new Character(0, 0, getCharacterId('gf'));
		dad = new Character(0, 0, getCharacterId('dad'));
		boyfriend = new Character(0, 0, getCharacterId('boyfriend'), true);
		gf.scrollFactor.set(0.95, 0.95);
		gf.visible = !stageJson.hide_girlfriend;
		gf.setPosition(stageJson.girlfriend[0], stageJson.girlfriend[1]);
		dad.setPosition(stageJson.opponent[0], stageJson.opponent[1]);
		boyfriend.setPosition(stageJson.boyfriend[0], stageJson.boyfriend[1]);
		actorSprites.set('gf', gf);
		actorSprites.set('dad', dad);
		actorSprites.set('boyfriend', boyfriend);

		var objectMap:Map<String, FlxSprite> = StageData.addObjectsToState(
			stageJson.objects, stageJson.hide_girlfriend ? null : gf, dad, boyfriend, this, true);
		for (index => object in stageJson.objects)
		{
			if(object == null || object.type == null) continue;
			var key:String = actorNameForType(Std.string(object.type));
			if(key == null) key = object.name == null ? null : Std.string(object.name);
			var sprite:FlxSprite = key == null ? null : objectMap.get(key);
			if(sprite == null) continue;

			spriteByIndex.set(index, sprite);
			if(sprite != gf && sprite != dad && sprite != boyfriend && !customSprites.contains(sprite))
				customSprites.push(sprite);
		}

		if(stageJson.objects.length > 0)
			selectedObjectIndex = Std.int(Math.max(0, Math.min(selectIndex, stageJson.objects.length - 1)));
		else
			selectedObjectIndex = -1;
		if(selectedObjectIndex >= 0 && !spriteByIndex.exists(selectedObjectIndex))
		{
			selectedObjectIndex = -1;
			for (index in 0...stageJson.objects.length)
				if(spriteByIndex.exists(index))
				{
					selectedObjectIndex = index;
					break;
				}
		}

		FlxG.camera.zoom = stageJson.defaultZoom;
		if(boyfriend != null) focusCamera(boyfriend);
		for (outline in selectionOutline)
		{
			remove(outline, true);
			add(outline);
		}
		if(helpText != null)
		{
			remove(helpText, true);
			add(helpText);
		}
		if(statusText != null)
		{
			remove(statusText, true);
			add(statusText);
		}
		if(UI_box != null)
		{
			remove(UI_box, true);
			add(UI_box);
		}
		refreshActorControls();
		refreshObjectControls();
		updateSelectionOutline();
	}

	function getCharacterId(actor:String):String
	{
		var value:Dynamic = stageJson._editorMeta == null ? null : Reflect.field(stageJson._editorMeta, actor);
		if(value == null || Std.string(value).length == 0)
			return actor == 'boyfriend' ? 'bf' : actor;
		return Std.string(value);
	}

	function actorNameForType(type:String):String
	{
		return switch(type)
		{
			case 'gf', 'gfGroup': 'gf';
			case 'dad', 'dadGroup': 'dad';
			case 'boyfriend', 'boyfriendGroup': 'boyfriend';
			default: null;
		}
	}

	function actorPositionField(actor:String):Array<Dynamic>
	{
		return switch(actor)
		{
			case 'gf': stageJson.girlfriend;
			case 'dad': stageJson.opponent;
			default: stageJson.boyfriend;
		};
	}

	function actorCameraField(actor:String):Array<Dynamic>
	{
		return switch(actor)
		{
			case 'gf': stageJson.camera_girlfriend;
			case 'dad': stageJson.camera_opponent;
			default: stageJson.camera_boyfriend;
		};
	}

	function findActorIndex(actor:String):Int
	{
		for (index => object in stageJson.objects)
			if(object != null && actorNameForType(Std.string(object.type)) == actor)
				return index;
		return -1;
	}

	function selectActorEntry():Void
	{
		var index:Int = findActorIndex(selectedActor);
		if(index >= 0)
		{
			selectedObjectIndex = index;
			refreshObjectControls();
			updateSelectionOutline();
		}
	}

	function refreshActorControls():Void
	{
		if(stageJson == null || actorDropdown == null) return;
		actorDropdown.selectedLabel = selectedActor;
		characterInput.text = getCharacterId(selectedActor);
		var position = actorPositionField(selectedActor);
		var camera = actorCameraField(selectedActor);
		actorXStepper.value = numberOr(position[0], 0);
		actorYStepper.value = numberOr(position[1], 0);
		cameraXStepper.value = numberOr(camera[0], 0);
		cameraYStepper.value = numberOr(camera[1], 0);
	}

	function refreshObjectControls():Void
	{
		if(selectionLabel == null || stageJson == null) return;
		var data:Dynamic = getSelectedData();
		if(data == null)
		{
			selectionLabel.text = 'No object selected';
			return;
		}
		var actor:String = actorNameForType(Std.string(data.type));
		var name:String = actor != null ? '$actor character' : Std.string(data.name);
		selectionLabel.text = 'Selected: $name (layer ${selectedObjectIndex + 1}/${stageJson.objects.length})';
		if(actor != null)
		{
			selectedActor = actor;
			refreshActorControls();
			var pos = actorPositionField(actor);
			objectXStepper.value = numberOr(pos[0], 0);
			objectYStepper.value = numberOr(pos[1], 0);
			objectScaleXStepper.value = 1;
			objectScaleYStepper.value = 1;
			objectScrollXStepper.value = 1;
			objectScrollYStepper.value = 1;
			objectAlphaStepper.value = 1;
			objectAngleStepper.value = 0;
			objectNameInput.text = actor;
			objectImageInput.text = '';
			objectColorInput.text = 'FFFFFF';
			return;
		}

		objectNameInput.text = data.name == null ? '' : Std.string(data.name);
		objectImageInput.text = data.image == null ? '' : Std.string(data.image);
		objectXStepper.value = numberOr(data.x, 0);
		objectYStepper.value = numberOr(data.y, 0);
		objectScaleXStepper.value = arrayNumber(data.scale, 0, 1);
		objectScaleYStepper.value = arrayNumber(data.scale, 1, 1);
		objectScrollXStepper.value = arrayNumber(data.scroll, 0, 1);
		objectScrollYStepper.value = arrayNumber(data.scroll, 1, 1);
		objectAlphaStepper.value = numberOr(data.alpha, 1);
		objectAngleStepper.value = numberOr(data.angle, 0);
		objectColorInput.text = data.color == null ? 'FFFFFF' : Std.string(data.color);
	}

	function getSelectedData():Dynamic
	{
		if(stageJson == null || selectedObjectIndex < 0 || selectedObjectIndex >= stageJson.objects.length)
			return null;
		return stageJson.objects[selectedObjectIndex];
	}

	function arrayNumber(values:Dynamic, index:Int, fallback:Float):Float
	{
		if(!Std.isOfType(values, Array) || values.length <= index) return fallback;
		return numberOr(values[index], fallback);
	}

	function numberOr(value:Dynamic, fallback:Float):Float
	{
		if(value == null) return fallback;
		var number:Float = Std.parseFloat(Std.string(value));
		return Math.isNaN(number) ? fallback : number;
	}

	function applyCharacter():Void
	{
		var value:String = characterInput.text.trim();
		if(value.length == 0)
		{
			setStatus('Character ID cannot be empty.');
			return;
		}
		Reflect.setField(stageJson._editorMeta, selectedActor, value);
		reloadStagePreview(selectedObjectIndex);
		setStatus('Updated $selectedActor character to "$value".');
	}

	function addObject():Void
	{
		var name:String = objectNameInput.text.trim();
		var type:String = objectTypeDropdown.selectedId;
		var image:String = objectImageInput.text.trim();
		if(name.length == 0 || StageData.reservedNames.contains(name))
		{
			setStatus('Choose a non-empty object name that is not a character anchor.');
			return;
		}
		for (existing in stageJson.objects)
			if(existing != null && existing.name == name)
			{
				setStatus('An object named "$name" already exists.');
				return;
			}
		if(type == 'sprite' && image.length == 0)
		{
			setStatus('A sprite object requires an image path.');
			return;
		}

		var x:Float = FlxG.camera.scroll.x + FlxG.width / (2 * FlxG.camera.zoom);
		var y:Float = FlxG.camera.scroll.y + FlxG.height / (2 * FlxG.camera.zoom);
		var data:Dynamic = {
			type: type,
			name: name,
			x: x,
			y: y,
			scale: type == 'square' ? [100, 100] : [1, 1],
			scroll: [1, 1],
			alpha: 1.0,
			angle: 0.0,
			color: 'FFFFFF',
			filters: StageData.LOW_QUALITY | StageData.HIGH_QUALITY,
			antialiasing: true,
			flipX: false,
			flipY: false
		};
		if(type != 'square') data.image = image;
		stageJson.objects.push(data);
		reloadStagePreview(stageJson.objects.length - 1);
		setStatus('Added "$name".');
	}

	function applyObjectProperties():Void
	{
		var data:Dynamic = getSelectedData();
		if(data == null)
		{
			setStatus('Select a stage object first.');
			return;
		}
		if(actorNameForType(Std.string(data.type)) != null)
		{
			setStatus('Character anchors are edited in the Characters tab.');
			return;
		}

		var name:String = objectNameInput.text.trim();
		if(name.length == 0 || StageData.reservedNames.contains(name))
		{
			setStatus('Object name must be non-empty and cannot use a character anchor name.');
			return;
		}
		var image:String = objectImageInput.text.trim();
		if(data.type != 'square' && image.length == 0)
		{
			setStatus('This object type requires an image or atlas path.');
			return;
		}
		for (index => existing in stageJson.objects)
			if(index != selectedObjectIndex && existing != null && existing.name == name)
			{
				setStatus('An object named "$name" already exists.');
				return;
			}

		data.name = name;
		data.x = objectXStepper.value;
		data.y = objectYStepper.value;
		data.scale = [objectScaleXStepper.value, objectScaleYStepper.value];
		data.scroll = [objectScrollXStepper.value, objectScrollYStepper.value];
		data.alpha = objectAlphaStepper.value;
		data.angle = objectAngleStepper.value;
		data.color = objectColorInput.text.trim();
		if(data.type != 'square') data.image = image;
		reloadStagePreview(selectedObjectIndex);
		setStatus('Applied properties to "$name".');
	}

	function duplicateSelectedObject():Void
	{
		var source:Dynamic = getSelectedData();
		if(source == null)
		{
			setStatus('Select a stage object before duplicating it.');
			return;
		}
		if(actorNameForType(Std.string(source.type)) != null)
		{
			setStatus('Character anchors cannot be duplicated as background objects.');
			return;
		}
		try
		{
			var duplicate:Dynamic = haxe.Json.parse(haxe.Json.stringify(source));
			var baseName:String = (source.name == null ? 'stageObject' : Std.string(source.name)) + '_copy';
			var duplicateName:String = baseName;
			var suffix:Int = 2;
			while(true)
			{
				var used:Bool = false;
				for(existing in stageJson.objects)
					if(existing != null && existing.name != null && Std.string(existing.name).toLowerCase() == duplicateName.toLowerCase())
					{
						used = true;
						break;
					}
				if(!used) break;
				duplicateName = baseName + '_' + suffix++;
			}
			duplicate.name = duplicateName;
			duplicate.x = numberOr(duplicate.x, 0) + 20;
			duplicate.y = numberOr(duplicate.y, 0) + 20;
			stageJson.objects.push(duplicate);
			reloadStagePreview(stageJson.objects.length - 1);
			setStatus('Duplicated stage object as "$duplicateName".');
		}
		catch(error:Dynamic)
		{
			setStatus('Could not duplicate stage object: ' + Std.string(error));
		}
	}

	function deleteSelectedObject():Void
	{
		var data:Dynamic = getSelectedData();
		if(data == null) return;
		if(actorNameForType(Std.string(data.type)) != null)
		{
			setStatus('Character anchors cannot be deleted.');
			return;
		}
		stageJson.objects.splice(selectedObjectIndex, 1);
		reloadStagePreview(Std.int(Math.max(0, selectedObjectIndex - 1)));
		setStatus('Deleted stage object.');
	}

	function moveSelectedObject(change:Int):Void
	{
		var data:Dynamic = getSelectedData();
		if(data == null) return;
		var targetIndex:Int = selectedObjectIndex + change;
		if(targetIndex < 0 || targetIndex >= stageJson.objects.length) return;
		stageJson.objects.splice(selectedObjectIndex, 1);
		stageJson.objects.insert(targetIndex, data);
		reloadStagePreview(targetIndex);
		setStatus('Changed stage-object layer order.');
	}

	function selectNextObject(change:Int):Void
	{
		if(stageJson.objects.length == 0) return;
		selectedObjectIndex = (selectedObjectIndex + change) % stageJson.objects.length;
		if(selectedObjectIndex < 0) selectedObjectIndex += stageJson.objects.length;
		var data:Dynamic = getSelectedData();
		var actor:String = data == null ? null : actorNameForType(Std.string(data.type));
		if(actor != null)
		{
			selectedActor = actor;
			refreshActorControls();
		}
		refreshObjectControls();
		updateSelectionOutline();
	}

	override function getEvent(id:String, sender:Dynamic, data:Dynamic, ?params:Array<Dynamic>):Void
	{
		if(stageJson == null) return;
		if(id == FlxUIInputText.CHANGE_EVENT)
		{
			if(sender == directoryInput)
			{
				stageJson.directory = directoryInput.text.trim();
				updateCurrentLevel();
			}
			else if(sender == stageUIInput)
				stageJson.stageUI = stageUIInput.text;
		}
		else if(id == FlxUINumericStepper.CHANGE_EVENT)
		{
			if(sender == zoomStepper)
			{
				stageJson.defaultZoom = zoomStepper.value;
				FlxG.camera.zoom = zoomStepper.value;
			}
			else if(sender == cameraSpeedStepper)
				stageJson.camera_speed = cameraSpeedStepper.value;
			else if(sender == actorXStepper || sender == actorYStepper)
				updateActorPosition();
			else if(sender == cameraXStepper || sender == cameraYStepper)
				updateActorCamera();
			else if(sender == objectXStepper || sender == objectYStepper || sender == objectScaleXStepper ||
				sender == objectScaleYStepper || sender == objectScrollXStepper || sender == objectScrollYStepper ||
				sender == objectAlphaStepper || sender == objectAngleStepper)
				updateObjectTransform();
		}
	}

	function updateActorPosition():Void
	{
		var position:Array<Dynamic> = actorPositionField(selectedActor);
		position[0] = actorXStepper.value;
		position[1] = actorYStepper.value;
		var actor:Character = actorSprites.get(selectedActor);
		if(actor != null) actor.setPosition(position[0], position[1]);
		updateSelectionOutline();
	}

	function updateActorCamera():Void
	{
		var camera:Array<Dynamic> = actorCameraField(selectedActor);
		camera[0] = cameraXStepper.value;
		camera[1] = cameraYStepper.value;
	}

	function updateObjectTransform():Void
	{
		var target:FlxSprite = spriteByIndex.get(selectedObjectIndex);
		var data:Dynamic = getSelectedData();
		if(target == null || data == null || actorNameForType(Std.string(data.type)) != null) return;
		data.x = objectXStepper.value;
		data.y = objectYStepper.value;
		data.scale = [objectScaleXStepper.value, objectScaleYStepper.value];
		data.scroll = [objectScrollXStepper.value, objectScrollYStepper.value];
		data.alpha = objectAlphaStepper.value;
		data.angle = objectAngleStepper.value;
		target.setPosition(data.x, data.y);
		target.scale.set(data.scale[0], data.scale[1]);
		target.updateHitbox();
		target.scrollFactor.set(data.scroll[0], data.scroll[1]);
		target.alpha = data.alpha;
		target.angle = data.angle;
		updateSelectionOutline();
	}

	function saveStage():Void
	{
		if(file != null) return;
		stageJson.directory = directoryInput.text.trim();
		stageJson.stageUI = stageUIInput.text;
		stageJson.defaultZoom = zoomStepper.value;
		stageJson.camera_speed = cameraSpeedStepper.value;
		stageJson.hide_girlfriend = hideGirlfriendCheckbox.checked;
		stageJson.isPixelStage = pixelStageCheckbox.checked;
		var json:String = haxe.Json.stringify(stageJson, '\t');
		if(json.length == 0)
		{
			setStatus('Stage JSON is empty; nothing was saved.');
			return;
		}
		file = new FileReference();
		file.addEventListener(#if desktop Event.SELECT #else Event.COMPLETE #end, onSaveComplete);
		file.addEventListener(Event.CANCEL, onSaveCancel);
		file.addEventListener(IOErrorEvent.IO_ERROR, onSaveError);
		file.save(json, '$stageName.json');
	}

	function onSaveComplete(_):Void
	{
		cleanupFileListeners();
		setStatus('Stage JSON saved.');
	}

	function onSaveCancel(_):Void
	{
		cleanupFileListeners();
		setStatus('Save cancelled.');
	}

	function onSaveError(_):Void
	{
		cleanupFileListeners();
		setStatus('Could not save stage JSON; see the log for details.');
		FlxG.log.error('Stage Editor: could not save stage JSON.');
	}

	function cleanupFileListeners():Void
	{
		if(file == null) return;
		file.removeEventListener(#if desktop Event.SELECT #else Event.COMPLETE #end, onSaveComplete);
		file.removeEventListener(Event.CANCEL, onSaveCancel);
		file.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
		file = null;
	}

	function setStatus(message:String):Void
	{
		if(statusText != null) statusText.text = message;
	}

	function focusCamera(target:FlxSprite):Void
	{
		if(target == null) return;
		FlxG.camera.target = null;
		var zoom:Float = FlxG.camera.zoom;
		FlxG.camera.scroll.set(target.x + target.width / 2 - FlxG.width / (2 * zoom),
			target.y + target.height / 2 - FlxG.height / (2 * zoom));
	}

	function isOverUI():Bool
	{
		return UI_box != null && UI_box.visible && FlxG.mouse.screenX >= UI_box.x && FlxG.mouse.screenX <= UI_box.x + UI_box.width
			&& FlxG.mouse.screenY >= UI_box.y && FlxG.mouse.screenY <= UI_box.y + UI_box.height;
	}

	function isInputFocused():Bool
	{
		for (input in blockTyping)
			if(input.hasFocus) return true;
		for (stepper in blockTypingStepper)
		{
			@:privateAccess
			var input:FlxUIInputText = cast stepper.text_field;
			if(input != null && input.hasFocus) return true;
		}
		return (actorDropdown != null && actorDropdown.dropPanel.visible)
			|| (objectTypeDropdown != null && objectTypeDropdown.dropPanel.visible);
	}

	function moveSelectedBy(dx:Float, dy:Float):Void
	{
		var data:Dynamic = getSelectedData();
		if(data == null) return;
		var actor:String = actorNameForType(Std.string(data.type));
		if(actor != null)
		{
			var sprite:Character = actorSprites.get(actor);
			if(sprite == null) return;
			sprite.x += dx;
			sprite.y += dy;
			var position = actorPositionField(actor);
			position[0] = sprite.x;
			position[1] = sprite.y;
			if(actor == selectedActor)
			{
				actorXStepper.value = sprite.x;
				actorYStepper.value = sprite.y;
			}
		}
		else
		{
			var sprite:FlxSprite = spriteByIndex.get(selectedObjectIndex);
			if(sprite == null) return;
			sprite.x += dx;
			sprite.y += dy;
			data.x = sprite.x;
			data.y = sprite.y;
			objectXStepper.value = sprite.x;
			objectYStepper.value = sprite.y;
		}
		updateSelectionOutline();
	}

	function updateSelectionOutline():Void
	{
		var target:FlxSprite = spriteByIndex.get(selectedObjectIndex);
		if(target == null)
		{
			for (outline in selectionOutline) outline.visible = false;
			if(selectionLabel != null) selectionLabel.text = 'No object selected';
			return;
		}

		for (outline in selectionOutline)
		{
			outline.visible = true;
			outline.scrollFactor.set(target.scrollFactor.x, target.scrollFactor.y);
		}
		var thickness:Float = 3;
		selectionOutline[0].setPosition(target.x - thickness, target.y - thickness);
		selectionOutline[0].setGraphicSize(Std.int(target.width + thickness * 2), Std.int(thickness));
		selectionOutline[1].setPosition(target.x - thickness, target.y + target.height);
		selectionOutline[1].setGraphicSize(Std.int(target.width + thickness * 2), Std.int(thickness));
		selectionOutline[2].setPosition(target.x - thickness, target.y);
		selectionOutline[2].setGraphicSize(Std.int(thickness), Std.int(target.height));
		selectionOutline[3].setPosition(target.x + target.width, target.y);
		selectionOutline[3].setGraphicSize(Std.int(thickness), Std.int(target.height));
	}

	override function update(elapsed:Float)
	{
		var blocked:Bool = isInputFocused();
		if(!blocked)
		{
			if(controls.BACK)
			{
				MusicBeatState.switchState(new MasterEditorMenu());
			}
			else if(FlxG.keys.justPressed.TAB)
				selectNextObject(1);
			else if(FlxG.keys.justPressed.F)
			{
				var target = spriteByIndex.get(selectedObjectIndex);
				if(target != null) focusCamera(target);
			}
			else if(FlxG.keys.justPressed.E)
			{
				var zoom:Float = Math.min(2, FlxG.camera.zoom + 0.05);
				FlxG.camera.zoom = zoom;
				zoomStepper.value = zoom;
			}
			else if(FlxG.keys.justPressed.Q)
			{
				var zoom:Float = Math.max(0.1, FlxG.camera.zoom - 0.05);
				FlxG.camera.zoom = zoom;
				zoomStepper.value = zoom;
			}

			var cameraStep:Float = FlxG.keys.pressed.SHIFT ? 20 : 5;
			if(FlxG.keys.pressed.J) FlxG.camera.scroll.x -= cameraStep;
			if(FlxG.keys.pressed.L) FlxG.camera.scroll.x += cameraStep;
			if(FlxG.keys.pressed.I) FlxG.camera.scroll.y -= cameraStep;
			if(FlxG.keys.pressed.K) FlxG.camera.scroll.y += cameraStep;

			var moveStep:Float = FlxG.keys.pressed.SHIFT ? 10 : (FlxG.keys.pressed.CONTROL ? 0.1 : 1);
			if(FlxG.keys.justPressed.LEFT) moveSelectedBy(-moveStep, 0);
			if(FlxG.keys.justPressed.RIGHT) moveSelectedBy(moveStep, 0);
			if(FlxG.keys.justPressed.UP) moveSelectedBy(0, -moveStep);
			if(FlxG.keys.justPressed.DOWN) moveSelectedBy(0, moveStep);
			if(FlxG.keys.justPressed.S && FlxG.keys.pressed.CONTROL) saveStage();
			if(FlxG.keys.justPressed.D && FlxG.keys.pressed.CONTROL) duplicateSelectedObject();

			if(FlxG.mouse.justPressed && !isOverUI())
			{
				FlxG.mouse.getWorldPosition(camGame, dragMouse);
				for (index in 0...stageJson.objects.length)
				{
					var objectIndex:Int = stageJson.objects.length - index - 1;
					var sprite = spriteByIndex.get(objectIndex);
					if(sprite != null && FlxG.mouse.overlaps(sprite))
					{
						selectedObjectIndex = objectIndex;
						refreshObjectControls();
						updateSelectionOutline();
						dragging = true;
						dragOffset.set(sprite.x - dragMouse.x, sprite.y - dragMouse.y);
						break;
					}
				}
			}
			if(dragging && FlxG.mouse.pressed && !isOverUI())
			{
				FlxG.mouse.getWorldPosition(camGame, dragMouse);
				var data:Dynamic = getSelectedData();
				if(data != null)
				{
					var sprite:FlxSprite = spriteByIndex.get(selectedObjectIndex);
					if(sprite != null)
					{
						sprite.setPosition(dragMouse.x + dragOffset.x, dragMouse.y + dragOffset.y);
						moveSelectedBy(0, 0);
					}
				}
			}
		}
		if(FlxG.mouse.justReleased) dragging = false;
		updateSelectionOutline();
		super.update(elapsed);
	}

	override function destroy()
	{
		dragOffset.put();
		dragMouse.put();
		super.destroy();
	}
}
