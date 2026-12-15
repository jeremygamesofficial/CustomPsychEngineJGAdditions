package states.editors;

import backend.GUITransformManager;
import backend.MusicBeatSubstate;
import flixel.FlxG;
import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.math.FlxPoint;
import flixel.addons.ui.FlxInputText;
import flixel.group.FlxGroup;
import flixel.text.FlxText;
import flixel.text.FlxText.FlxTextBorderStyle;
import flixel.util.FlxColor;
import objects.HealthIcon;

/**
 * In-game visual GUI editor. It is opened as a substate so the current game
 * screen remains visible underneath the editor chrome and can be edited live.
 */
class GUIEditorSubState extends MusicBeatSubstate
{
	static inline var DRAG_SNAP_SIZE:Int = 8;

	static inline var LEFT_WIDTH:Int = 254;
	static inline var RIGHT_WIDTH:Int = 330;
	static inline var PANEL_TOP:Int = 76;
	static inline var PANEL_BOTTOM:Int = 72;

	var targetState:FlxGroup;
	var closeHandler:Void->Void;
	var targets:Array<Dynamic> = [];
	var layerRows:Array<FlxText> = [];
	var layerRowBackgrounds:Array<FlxSprite> = [];
	var layerIndices:Array<Int> = [];
	var editorButtons:Array<Dynamic> = [];
	var selected:Int = -1;
	// ALT+click cycles through canvas objects whose hitboxes overlap at the cursor.
	var lastCanvasPickX:Float = -1000000;
	var lastCanvasPickY:Float = -1000000;
	var lastCanvasPickPaths:Array<String> = [];
	var lastCanvasPickChoice:Int = 0;
	var layerOffset:Int = 0;
	var layout:Dynamic;
	var mode:String = 'Select';
	var changed:Bool = false;
	var dragHasChanged:Bool = false;
	var dragging:Bool = false;
	var snapDragToGrid:Bool = false;
	var dragStartX:Float = 0;
	var dragStartY:Float = 0;
	var dragCamera:FlxCamera;
	var selectedCamera:FlxCamera;
	var dragMousePosition:FlxPoint = new FlxPoint();
	var dragLayoutX:Float = 0;
	var dragLayoutY:Float = 0;
	var dragScaleX:Float = 1;
	var dragScaleY:Float = 1;
	var dragStartRotation:Float = 0;
	var undoStack:Array<String> = [];
	var redoStack:Array<String> = [];
	var savedSnapshot:String = null;
	var editRollbackSnapshot:String = null;
	var editRollbackUndo:Array<String> = [];
	var editRollbackRedo:Array<String> = [];
	var editRollbackDirty:Bool = false;
	var textInput:FlxInputText;
	var detailsText:FlxText;
	var statusText:FlxText;
	var highlight:FlxSprite;
	var highlightEdges:Array<FlxSprite> = [];
	var highlightHandles:Array<FlxSprite> = [];
	var iconLosingPreview:Bool = false;
	var editorClosed:Bool = false;

	public function new(targetState:FlxGroup, closeHandler:Void->Void)
	{
		super();
		this.targetState = targetState;
		this.closeHandler = closeHandler;
		// The editor's own panels are not part of the target game's layout.
		guiTransformUpdatesEnabled = false;
	}

	override function create():Void
	{
		FlxG.mouse.visible = true;

		// Selection bounds sit above the live game objects, while the editor chrome
		// stays in clearly separated, opaque panels around the editable canvas.
		highlight = new FlxSprite().makeGraphic(1, 1, 0x1A9B55FF);
		highlight.scrollFactor.set();
		highlight.visible = false;
		add(highlight);
		for(i in 0...4)
		{
			var edge:FlxSprite = new FlxSprite().makeGraphic(1, 2, 0xFFFF4BD8);
			edge.scrollFactor.set();
			edge.visible = false;
			add(edge);
			highlightEdges.push(edge);
		}
		for(i in 0...4)
		{
			var handle:FlxSprite = new FlxSprite().makeGraphic(7, 7, 0xFFFFD66E);
			handle.scrollFactor.set();
			handle.visible = false;
			add(handle);
			highlightHandles.push(handle);
		}

		var rightX:Int = FlxG.width - RIGHT_WIDTH;
		var bodyHeight:Float = FlxG.height - PANEL_TOP - PANEL_BOTTOM;
		addPanel(0, 0, FlxG.width, PANEL_TOP, 0xFF100A19);
		addPanel(0, PANEL_TOP, LEFT_WIDTH, bodyHeight, 0xF51A1027);
		addPanel(rightX, PANEL_TOP, RIGHT_WIDTH, bodyHeight, 0xF51A1027);
		addPanel(0, FlxG.height - PANEL_BOTTOM, FlxG.width, PANEL_BOTTOM, 0xFF100A19);
		addPanel(0, PANEL_TOP - 2, FlxG.width, 2, 0xFF8D35E8);
		addPanel(LEFT_WIDTH - 2, PANEL_TOP, 2, bodyHeight, 0xFF9E3CFF);
		addPanel(rightX, PANEL_TOP, 2, bodyHeight, 0xFF9E3CFF);
		addPanel(0, FlxG.height - PANEL_BOTTOM, FlxG.width, 2, 0xFF8D35E8);

		addText(18, 8, 235, 'PSYCH ENGINE 0.7.3', 18, 0xFFCF91FF, 'left');
		addText(18, 34, 235, 'GUI  /  VISUAL WORKSPACE', 13, 0xFFEEE5F7, 'left');
		addText(264, 9, 180, 'LIVE SCREEN EDITOR', 15, FlxColor.WHITE, 'left');
		addText(264, 36, 180, 'Select an object in the canvas.', 10, 0xFFB9A9C9, 'left');

		if(FlxG.width < 1280)
		{
			// At smaller resolutions, a single horizontal toolbar collided with the
			// title and EXIT button. Use two compact rows inside the existing header.
			var compactGap:Int = 5;
			var compactX:Int = LEFT_WIDTH + 190;
			var compactButtonW:Int = Std.int((FlxG.width - compactX - 10 - compactGap * 4) / 5);
			compactButtonW = Std.int(Math.max(48, compactButtonW));
			var rowTwoY:Int = 42;
			addButton('SAVE', compactX, 7, compactButtonW, saveChanges, true);
			addButton('UNDO', compactX + (compactButtonW + compactGap), 7, compactButtonW, undo);
			addButton('REDO', compactX + (compactButtonW + compactGap) * 2, 7, compactButtonW, redo);
			addButton('+ TEXT', compactX + (compactButtonW + compactGap) * 3, 7, compactButtonW, addTextElement);
			addButton('+ SHAPE', compactX + (compactButtonW + compactGap) * 4, 7, compactButtonW, addRectangleElement);
			addButton('+ IMAGE', compactX, rowTwoY, compactButtonW, addImageElement);
			addButton('+ ANIM', compactX + (compactButtonW + compactGap), rowTwoY, compactButtonW, addAnimatedElement);
			addButton('+ ICON', compactX + (compactButtonW + compactGap) * 2, rowTwoY, compactButtonW, addIconElement);
			addButton('DELETE', compactX + (compactButtonW + compactGap) * 3, rowTwoY, compactButtonW, deleteSelected);
			addButton('EXIT', compactX + (compactButtonW + compactGap) * 4, rowTwoY, compactButtonW, closeEditor);
		}
		else
		{
			var toolbarX:Int = Std.int(Math.max(280, Math.min(580, FlxG.width - 830)));
			addButton('SAVE', toolbarX, 20, 68, saveChanges, true);
			addButton('UNDO', toolbarX + 74, 20, 68, undo);
			addButton('REDO', toolbarX + 148, 20, 68, redo);
			addButton('+ TEXT', toolbarX + 222, 20, 76, addTextElement);
			addButton('+ SHAPE', toolbarX + 304, 20, 82, addRectangleElement);
			addButton('+ IMAGE', toolbarX + 392, 20, 82, addImageElement);
			addButton('+ ANIM', toolbarX + 480, 20, 78, addAnimatedElement);
			addButton('+ ICON', toolbarX + 564, 20, 72, addIconElement);
			addButton('DELETE', toolbarX + 642, 20, 78, deleteSelected);
			addButton('EXIT', FlxG.width - 92, 20, 76, closeEditor);
		}

		// Left dock: tools first, then a proper named object hierarchy.
		addText(18, 92, LEFT_WIDTH - 36, 'TOOLBOX', 18, 0xFFC58BFF, 'left');
		addText(18, 116, LEFT_WIDTH - 36, 'Select and transform canvas objects', 11, 0xFFAA9BB9, 'left');
		var toolW:Int = Std.int((LEFT_WIDTH - 48) / 2);
		addButton('SELECT', 18, 145, toolW, selectMode, true);
		addButton('MOVE', 26 + toolW, 145, toolW, moveMode);
		addButton('RESIZE', 18, 181, toolW, resizeMode);
		addButton('ROTATE', 26 + toolW, 181, toolW, rotateMode);
		addButton('SCREENS', 18, 216, 104, openScreenWorkspace, true);
		addButton('REFRESH', 130, 216, 106, refreshTargets);
		addPanel(16, 250, LEFT_WIDTH - 32, 1, 0xFF49345D);
		addText(18, 264, 118, 'OBJECTS', 17, 0xFFC58BFF, 'left');
		addText(18, 288, LEFT_WIDTH - 36, 'Select a layer to inspect its properties.', 11, 0xFFAA9BB9, 'left');
		addButton('PREV', LEFT_WIDTH - 112, 264, 42, previousLayerPage);
		addButton('NEXT', LEFT_WIDTH - 64, 264, 46, nextLayerPage);

		// Right dock: object inspector with grouped transform and content actions.
		var innerX:Int = rightX + 16;
		var innerW:Int = RIGHT_WIDTH - 32;
		addText(innerX, 92, innerW, 'INSPECTOR', 18, 0xFFC58BFF, 'left');
		detailsText = addText(innerX, 121, innerW, '', 12, FlxColor.WHITE, 'left');
		addPanel(innerX, 206, innerW, 1, 0xFF49345D);
		addText(innerX, 220, innerW, 'TRANSFORM', 15, 0xFFC58BFF, 'left');
		var buttonW:Int = Std.int((innerW - 18) / 4);
		var gap:Int = 6;
		addButton('X-', innerX, 248, buttonW, function() adjustPosition(-1, 0));
		addButton('X +', innerX + buttonW + gap, 248, buttonW, function() adjustPosition(1, 0));
		addButton('Y-', innerX + (buttonW + gap) * 2, 248, buttonW, function() adjustPosition(0, -1));
		addButton('Y +', innerX + (buttonW + gap) * 3, 248, buttonW, function() adjustPosition(0, 1));
		addButton('W-', innerX, 282, buttonW, function() adjustScale(-0.05, 0));
		addButton('W +', innerX + buttonW + gap, 282, buttonW, function() adjustScale(0.05, 0));
		addButton('H-', innerX + (buttonW + gap) * 2, 282, buttonW, function() adjustScale(0, -0.05));
		addButton('H +', innerX + (buttonW + gap) * 3, 282, buttonW, function() adjustScale(0, 0.05));
		addButton('ROT-', innerX, 316, buttonW, function() adjustRotation(-5));
		addButton('ROT +', innerX + buttonW + gap, 316, buttonW, function() adjustRotation(5));
		addButton('FADE-', innerX + (buttonW + gap) * 2, 316, buttonW, function() adjustAlpha(-0.05));
		addButton('FADE +', innerX + (buttonW + gap) * 3, 316, buttonW, function() adjustAlpha(0.05));

		addPanel(innerX, 358, innerW, 1, 0xFF49345D);
		addText(innerX, 372, innerW, 'CONTENT & STYLE', 15, 0xFFC58BFF, 'left');
		textInput = new FlxInputText(innerX, 399, innerW, '', 14);
		textInput.scrollFactor.set();
		textInput.background = true;
		textInput.backgroundColor = 0xFF24182F;
		textInput.setFormat(Paths.font('vcr.ttf'), 14, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, 0xFF5C3A76);
		textInput.callback = function(text:String, action:String)
		{
			if(action == 'enter') applyTextOrContent();
		};
		add(textInput);
		addButton('APPLY', innerX, 435, 72, applyTextOrContent, true);
		addButton('SIZE −', innerX + 78, 435, 70, function() adjustTextSize(-2));
		addButton('SIZE +', innerX + 154, 435, 70, function() adjustTextSize(2));
		addButton('COLOR', innerX + 228, 435, 70, cycleTextColor);
		addButton('ALIGN', innerX, 470, 72, cycleTextAlignment);
		addButton('VISIBLE', innerX + 78, 470, 70, toggleVisibility);
		addButton('LOCK', innerX + 154, 470, 70, toggleLock);
		addButton('ANIMATE', innerX + 228, 470, 70, previewAnimation);
		addText(innerX, 520, innerW, 'ANIMATION PREVIEW', 13, 0xFFC58BFF, 'left');
		addText(innerX, 542, innerW, 'Use ANIMATE to preview Health Icon normal / losing states or restart a sprite atlas animation.', 11, 0xFFBDB0C9, 'left');

		addText(16, FlxG.height - 62, FlxG.width - 32,
			'DRAG  Move object     G  Toggle 8px drag snap     ALT + CLICK  Select overlapping objects     ARROWS  Nudge     Q / E  Scale     R  Rotate     Z / X  Opacity     CTRL + Z / Y  Undo / Redo     CTRL + S  Save',
			12, 0xFFD9CDE4, 'left');
		statusText = addText(16, FlxG.height - 34, FlxG.width - 32, 'READY  /  Select an object in the live game view.', 13, 0xFFFFD66E, 'left');

		GUITransformManager.setPreviewBounds(targetState, LEFT_WIDTH, PANEL_TOP,
			FlxG.width - LEFT_WIDTH - RIGHT_WIDTH, FlxG.height - PANEL_TOP - PANEL_BOTTOM);
		refreshTargets();
		savedSnapshot = GUITransformManager.capture(targetState);
		super.create();
	}

	override function update(elapsed:Float):Void
	{
		// Let FlxInputText process the click that moves focus away from the
		// field, then continue handling that same click in editor controls.
		// Otherwise every button needs two clicks: one to blur, one to activate.
		var superUpdated:Bool = false;
		var escapeConsumed:Bool = false;
		if(textInput != null && textInput.hasFocus)
		{
			if(FlxG.keys.justPressed.ESCAPE)
			{
				textInput.hasFocus = false;
				escapeConsumed = true;
			}
			else
			{
				super.update(elapsed);
				superUpdated = true;
				if(textInput.hasFocus) return;
			}
		}

		if(FlxG.keys.justPressed.ESCAPE && !escapeConsumed)
		{
			closeEditor();
			return;
		}

		if(!FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.G)
		{
			snapDragToGrid = !snapDragToGrid;
			statusText.text = snapDragToGrid ? 'DRAG SNAP ON  /  8px grid. Press G to turn it off.' : 'DRAG SNAP OFF.';
		}

		if(FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.Z)
			undo();
		else if(FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.Y)
			redo();
		else if(FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.S)
			saveChanges();

		if(updateEditorButtons())
		{
			if(subState == null && !superUpdated) super.update(elapsed);
			return;
		}
		if(selected >= 0 && selected < targets.length && !isLocked())
			handleTransformKeys();

		if(FlxG.mouse.justPressed)
			selectLayerFromList();
		if(FlxG.mouse.justPressed && !overEditorPanels())
			beginCanvasGesture();
		if(dragging && FlxG.mouse.pressed)
			updateCanvasGesture();
		if(dragging && FlxG.mouse.justReleased)
		{
			dragging = false;
			dragCamera = null;
			if(dragHasChanged) updateDirtyState();
			dragHasChanged = false;
			editRollbackSnapshot = null;
			refreshSelection();
		}

		if(!superUpdated) super.update(elapsed);
		updateSelectedAnimation(elapsed);
		refreshHighlight();
	}

	// The game state is paused while editing. Advance only the selected
	// object's animation so atlas sprites and HealthIcon idle/losing previews
	// remain inspectable without allowing gameplay or menu input to continue.
	function updateSelectedAnimation(elapsed:Float):Void
	{
		if(selected < 0 || selected >= targets.length) return;
		var sprite:FlxSprite = targets[selected].sprite;
		if(sprite != null && sprite.exists && sprite.active && sprite.graphic != null && !sprite.graphic.isDestroyed && sprite.animation != null && sprite.animation.curAnim != null)
			sprite.update(elapsed);
	}

	function openScreenWorkspace():Void
	{
		if(subState != null) return;
		if(textInput != null) textInput.hasFocus = false;
		try
		{
			openSubState(new GUIEditorState());
		}
		catch(error:Dynamic)
		{
			statusText.text = 'SCREEN LIBRARY FAILED TO OPEN  /  ' + Std.string(error);
			trace('GUI Editor screen library open failed: ' + Std.string(error));
		}
	}

	function addPanel(x:Float, y:Float, width:Float, height:Float, color:FlxColor):Void
	{
		var panel:FlxSprite = new FlxSprite(x, y).makeGraphic(Std.int(width), Std.int(height), color);
		panel.scrollFactor.set();
		add(panel);
	}

	function addText(x:Float, y:Float, width:Float, text:String, size:Int, color:FlxColor, alignment:Dynamic):FlxText
	{
		var label:FlxText = new FlxText(x, y, width, text, size);
		label.setFormat(Paths.font('vcr.ttf'), size, color, alignment, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		label.scrollFactor.set();
		add(label);
		return label;
	}

	function addButton(label:String, x:Float, y:Float, width:Int, callback:Void->Void, accent:Bool = false):Void
	{
		var background:FlxSprite = new FlxSprite(x, y).makeGraphic(width, 27, accent ? 0xFF59249A : 0xFF2A1B3A);
		background.scrollFactor.set();
		add(background);
		var topLine:FlxSprite = new FlxSprite(x, y).makeGraphic(width, 2, accent ? 0xFFD49AFF : 0xFF71449B);
		topLine.scrollFactor.set();
		add(topLine);
		var buttonLabel:FlxText = new FlxText(x + 3, y + 5, width - 6, label, 12);
		buttonLabel.setFormat(Paths.font('vcr.ttf'), 12, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE);
		buttonLabel.scrollFactor.set();
		add(buttonLabel);
		editorButtons.push({background: background, topLine: topLine, label: buttonLabel, callback: callback,
			normal: accent ? 0xFF59249A : 0xFF2A1B3A, hover: accent ? 0xFF8136D2 : 0xFF49305F});
	}

	function updateEditorButtons():Bool
	{
		for(button in editorButtons)
		{
			var hovered:Bool = FlxG.mouse.overlaps(button.background);
			// Alpha-only hover feedback avoids the RGB/color-offset quad shader path.
			button.background.alpha = hovered ? 1 : 0.88;
			button.topLine.alpha = hovered ? 1 : 0.68;
			button.label.alpha = hovered ? 1 : 0.78;
			if(hovered && FlxG.mouse.justPressed)
			{
				try
				{
					FlxG.sound.play(Paths.sound('scrollMenu'), 0.25);
				}
				catch(soundError:Dynamic)
				{
					trace('GUI Editor button sound failed: ' + Std.string(soundError));
				}
				var callback:Void->Void = cast button.callback;
				try
				{
					callback();
				}
				catch(error:Dynamic)
				{
					statusText.text = 'ACTION FAILED  /  ' + Std.string(error);
					trace('GUI Editor action failed: ' + Std.string(error));
				}
				return true;
			}
		}
		return false;
	}

	function refreshTargets():Void
	{
		var selectedPath:String = selected >= 0 && selected < targets.length ? Std.string(targets[selected].path) : null;
		targets = GUITransformManager.collect(targetState);
		if(selectedPath != null)
		{
			selected = -1;
			for(i in 0...targets.length)
				if(Std.string(targets[i].path) == selectedPath) { selected = i; break; }
		}
		if(selected >= targets.length)
			selected = targets.length - 1;
		if(selected < 0 && targets.length > 0)
		{
			for(i in 0...targets.length)
			{
				var candidate:Int = targets.length - 1 - i;
				if(targets[candidate].sprite != null && targets[candidate].sprite.visible)
				{
					selected = candidate;
					break;
				}
			}
			if(selected < 0) selected = targets.length - 1;
		}
		if(selected >= 0 && selected < targets.length)
			selectedCamera = GUITransformManager.getSpriteCamera(targets[selected].sprite);
		var visibleRows:Int = layerPageSize();
		var lastPageStart:Int = targets.length == 0 ? 0 : Std.int((targets.length - 1) / visibleRows) * visibleRows;
		layerOffset = Std.int(Math.max(0, Math.min(layerOffset, lastPageStart)));
		ensureSelectedLayerVisible();
		refreshLayerRows();
		refreshSelection();
	}

	function refreshLayerRows():Void
	{
		for(row in layerRows) remove(row, true);
		for(background in layerRowBackgrounds) remove(background, true);
		layerRows = [];
		layerRowBackgrounds = [];
		layerIndices = [];

		var startY:Int = 314;
		var visibleRows:Int = layerPageSize();
		var end:Int = Std.int(Math.min(targets.length, layerOffset + visibleRows));
		for(i in layerOffset...end)
		{
			var target:Dynamic = targets[i];
			var sprite:FlxSprite = target.sprite;
			var rowY:Int = startY + (i - layerOffset) * 25;
			var bg:FlxSprite = new FlxSprite(14, rowY).makeGraphic(LEFT_WIDTH - 28, 22, i == selected ? 0xFF4B246B : 0xFF24182F);
			bg.scrollFactor.set();
			add(bg);
			var eye:String = sprite.visible ? '●' : '○';
			var lockMark:String = isTargetLocked(target.path) ? '  LOCK' : '';
			var row:FlxText = addText(22, rowY + 3, LEFT_WIDTH - 44,
				eye + '   ' + shortLabel(target.label) + lockMark, 11,
				i == selected ? 0xFFFFE1A0 : 0xFFECE5F3, 'left');
			layerRowBackgrounds.push(bg);
			layerRows.push(row);
			layerIndices.push(i);
		}
		if(targets.length == 0)
		{
			layerRows.push(addText(22, startY + 8, LEFT_WIDTH - 44, 'No editable objects found.', 12, 0xFFBDB0C9, 'left'));
			layerIndices.push(-1);
		}
	}

	function selectTarget(index:Int, camera:FlxCamera = null):Void
	{
		if(selected >= 0 && selected < targets.length && Std.isOfType(targets[selected].sprite, HealthIcon))
			cast(targets[selected].sprite, HealthIcon).setLosingIcon(false);
		iconLosingPreview = false;
		selected = index;
		selectedCamera = selected >= 0 && selected < targets.length
			? (camera == null ? GUITransformManager.getSpriteCamera(targets[selected].sprite) : camera) : null;
		ensureSelectedLayerVisible();
		refreshSelection();
	}

	function selectLayerFromList():Void
	{
		for(i in 0...layerRowBackgrounds.length)
		{
			// The complete row is the hit target, not only its text glyphs. This
			// makes the empty area to the right of a label clickable as expected.
			if(FlxG.mouse.overlaps(layerRowBackgrounds[i]) && i < layerIndices.length && layerIndices[i] >= 0)
			{
				resetCanvasPickCycle();
				selectTarget(layerIndices[i]);
				return;
			}
		}
	}

	function layerPageSize():Int
	{
		var availableBottom:Float = FlxG.height - PANEL_BOTTOM - 12;
		var rows:Int = Std.int(Math.floor((availableBottom - 22 - 314) / 25)) + 1;
		return Std.int(Math.max(1, rows));
	}

	function ensureSelectedLayerVisible():Void
	{
		var pageSize:Int = layerPageSize();
		var lastPageStart:Int = targets.length == 0 ? 0 : Std.int((targets.length - 1) / pageSize) * pageSize;
		layerOffset = Std.int(Math.max(0, Math.min(layerOffset, lastPageStart)));
		if(selected < 0 || selected >= targets.length) return;
		if(selected < layerOffset || selected >= layerOffset + pageSize)
			layerOffset = Std.int(selected / pageSize) * pageSize;
	}

	function previousLayerPage():Void
	{
		var visibleRows:Int = layerPageSize();
		layerOffset = Std.int(Math.max(0, layerOffset - visibleRows));
		refreshLayerRows();
	}

	function nextLayerPage():Void
	{
		var visibleRows:Int = layerPageSize();
		var lastPageStart:Int = targets.length == 0 ? 0 : Std.int((targets.length - 1) / visibleRows) * visibleRows;
		layerOffset = Std.int(Math.min(lastPageStart, layerOffset + visibleRows));
		refreshLayerRows();
	}

	function shortLabel(value:String):String
	{
		return value.length > 22 ? value.substr(0, 19) + '...' : value;
	}

	function refreshSelection(refreshLayers:Bool = true):Void
	{
		if(selected < 0 || selected >= targets.length)
		{
			layout = null;
			selectedCamera = null;
			detailsText.text = 'NOTHING SELECTED\n\nChoose an object from the canvas or hierarchy, or create a new text, shape, image, animated sprite or health icon.';
			if(textInput != null && !textInput.hasFocus) textInput.text = '';
			highlight.visible = false;
			if(refreshLayers) refreshLayerRows();
			return;
		}

		layout = GUITransformManager.getLayout(targetState, targets[selected].path);
		var sprite:FlxSprite = targets[selected].sprite;
		if(sprite == null || !sprite.exists || sprite.frame == null || sprite.graphic == null || sprite.graphic.isDestroyed)
		{
			selected = -1;
			layout = null;
			selectedCamera = null;
			detailsText.text = 'OBJECT NO LONGER AVAILABLE\n\nThe source sprite or its graphic was destroyed while the editor was open. Refresh the screen or select another object.';
			hideSelectionIndicators();
			if(refreshLayers) refreshLayerRows();
			return;
		}
		var locked:Bool = isLocked();
		var previewScale:Float = GUITransformManager.getPreviewScale(targetState);
		var spriteCamera:FlxCamera = selectedCamera == null ? GUITransformManager.getSpriteCamera(sprite) : selectedCamera;
		var logicalX:Float = GUITransformManager.previewToLogicalX(targetState, sprite.x, sprite.scrollFactor.x, spriteCamera);
		var logicalY:Float = GUITransformManager.previewToLogicalY(targetState, sprite.y, sprite.scrollFactor.y, spriteCamera);
		var width:Float = sprite.width / previewScale;
		var height:Float = sprite.height / previewScale;
		detailsText.text = shortLabel(targets[selected].label)
			+ '\nPOSITION     X ' + Std.int(logicalX) + '   Y ' + Std.int(logicalY)
			+ '\nSIZE         ' + Std.int(width) + ' × ' + Std.int(height)
			+ '\nSCALE        X ' + Math.round(layout.scaleX * 100) + '%   Y ' + Math.round(layout.scaleY * 100) + '%'
			+ '\nROTATION     ' + Math.round(layout.rotation) + '°'
			+ '\nOPACITY      ' + Math.round(layout.alpha * 100) + '%'
			+ '\nSTATE        ' + (sprite.visible ? 'Visible' : 'Hidden') + '  /  ' + (locked ? 'Locked' : 'Unlocked');

		if(textInput != null && !textInput.hasFocus)
		{
			if(Std.isOfType(sprite, FlxText))
				textInput.text = layout.text == null ? cast(sprite, FlxText).text : layout.text;
			else if(layout.created != null)
				textInput.text = layout.created.value == null ? '' : Std.string(layout.created.value);
			else
				textInput.text = '';
		}
		if(refreshLayers) refreshLayerRows();
		refreshHighlight();
	}

	function hideSelectionIndicators():Void
	{
		highlight.visible = false;
		for(edge in highlightEdges) edge.visible = false;
		for(handle in highlightHandles) handle.visible = false;
	}

	function refreshHighlight():Void
	{
		if(selected < 0 || selected >= targets.length)
		{
			hideSelectionIndicators();
			return;
		}
		var sprite:FlxSprite = targets[selected].sprite;
		if(sprite == null || !sprite.exists || !sprite.visible || sprite.frame == null || sprite.graphic == null || sprite.graphic.isDestroyed)
		{
			hideSelectionIndicators();
			return;
		}
		// Match the actual rendered quad, not the often-smaller collision hitbox.
		// getScreenBounds includes frame dimensions, offset, origin, scale and angle;
		// add the camera scroll back because the overlay shares the sprite's camera
		// and scrollFactor and therefore needs world-space coordinates.
		var spriteCamera:FlxCamera = selectedCamera == null ? GUITransformManager.getSpriteCamera(sprite) : selectedCamera;
		var visualBounds = sprite.getScreenBounds(null, spriteCamera);
		var cameraScrollX:Float = spriteCamera == null ? 0 : Std.int(spriteCamera.scroll.x * sprite.scrollFactor.x);
		var cameraScrollY:Float = spriteCamera == null ? 0 : Std.int(spriteCamera.scroll.y * sprite.scrollFactor.y);
		var boundsX:Float = visualBounds.x + cameraScrollX;
		var boundsY:Float = visualBounds.y + cameraScrollY;
		var boundsW:Int = Std.int(Math.max(8, visualBounds.width + 6));
		var boundsH:Int = Std.int(Math.max(8, visualBounds.height + 6));
		visualBounds.put();
		var fillW:Int = boundsW;
		var fillH:Int = boundsH;
		if(Std.int(highlight.width) != fillW || Std.int(highlight.height) != fillH)
		{
			highlight.setGraphicSize(fillW, fillH);
			highlight.updateHitbox();
		}
		highlight.setPosition(boundsX, boundsY);
		highlight.cameras = spriteCamera == null ? null : [spriteCamera];
		highlight.scrollFactor.set(sprite.scrollFactor.x, sprite.scrollFactor.y);
		highlight.visible = true;
		var edgeData:Array<Dynamic> = [
			{x: boundsX, y: boundsY, w: boundsW, h: 2},
			{x: boundsX, y: boundsY + boundsH - 2, w: boundsW, h: 2},
			{x: boundsX, y: boundsY, w: 2, h: boundsH},
			{x: boundsX + boundsW - 2, y: boundsY, w: 2, h: boundsH}
		];
		for(i in 0...highlightEdges.length)
		{
			var edge:FlxSprite = highlightEdges[i];
			var data:Dynamic = edgeData[i];
			if(Std.int(edge.width) != data.w || Std.int(edge.height) != data.h)
			{
				edge.setGraphicSize(data.w, data.h);
				edge.updateHitbox();
			}
			edge.setPosition(data.x, data.y);
			edge.cameras = spriteCamera == null ? null : [spriteCamera];
			edge.scrollFactor.set(sprite.scrollFactor.x, sprite.scrollFactor.y);
			edge.visible = true;
		}
		var handlePositions:Array<Dynamic> = [
			{x: boundsX - 3, y: boundsY - 3}, {x: boundsX + boundsW - 4, y: boundsY - 3},
			{x: boundsX - 3, y: boundsY + boundsH - 4}, {x: boundsX + boundsW - 4, y: boundsY + boundsH - 4}
		];
		for(i in 0...highlightHandles.length)
		{
			var handle:FlxSprite = highlightHandles[i];
			handle.setPosition(handlePositions[i].x, handlePositions[i].y);
			handle.cameras = spriteCamera == null ? null : [spriteCamera];
			handle.scrollFactor.set(sprite.scrollFactor.x, sprite.scrollFactor.y);
			handle.visible = true;
		}
	}

	function handleTransformKeys():Void
	{
		// Ctrl+Z / Ctrl+Y / Ctrl+S are editor commands and must never leak into
		// the single-key transform shortcuts.
		if(FlxG.keys.pressed.CONTROL || layout == null || selected < 0 || selected >= targets.length)
			return;
		var step:Float = FlxG.keys.pressed.SHIFT ? 10 : 1;
		var moveX:Float = (FlxG.keys.justPressed.RIGHT ? step : 0) - (FlxG.keys.justPressed.LEFT ? step : 0);
		var moveY:Float = (FlxG.keys.justPressed.DOWN ? step : 0) - (FlxG.keys.justPressed.UP ? step : 0);
		var scaleDelta:Float = (FlxG.keys.justPressed.E ? 0.05 : 0) - (FlxG.keys.justPressed.Q ? 0.05 : 0);
		var rotationDelta:Float = FlxG.keys.justPressed.R ? 5 : 0;
		var alphaDelta:Float = (FlxG.keys.justPressed.X ? 0.05 : 0) - (FlxG.keys.justPressed.Z ? 0.05 : 0);
		var toggleVisible:Bool = FlxG.keys.justPressed.H;
		var nextScaleX:Float = Math.max(0.05, Math.min(8, layout.scaleX + scaleDelta));
		var nextScaleY:Float = Math.max(0.05, Math.min(8, layout.scaleY + scaleDelta));
		var nextAlpha:Float = Math.max(0, Math.min(1, layout.alpha + alphaDelta));
		var modified:Bool = moveX != 0 || moveY != 0 || nextScaleX != layout.scaleX
			|| nextScaleY != layout.scaleY || rotationDelta != 0 || nextAlpha != layout.alpha || toggleVisible;
		if(!modified) return;

		// Capture one pre-edit state for all keys pressed in this frame. Previously
		// each independent key branch pushed another identical undo snapshot.
		beginEdit();
		layout.x += moveX;
		layout.y += moveY;
		layout.scaleX = nextScaleX;
		layout.scaleY = nextScaleY;
		layout.rotation += rotationDelta;
		layout.alpha = nextAlpha;
		if(toggleVisible) layout.visible = !targets[selected].sprite.visible;
		applyLayout();
		if(toggleVisible) refreshLayerRows();
	}

	function beginCanvasGesture():Void
	{
		// Gather every visible layer hit by the cursor instead of stopping at the
		// first topmost hit. Menu graphics frequently overlap, so Alt+click gives
		// access to the layers underneath without changing normal click behavior.
		var hitIndices:Array<Int> = [];
		var hitCameras:Array<FlxCamera> = [];
		for(i in 0...targets.length)
		{
			var index:Int = targets.length - 1 - i;
			var camera:FlxCamera = hitCameraForSprite(targets[index].sprite);
			if(camera != null)
			{
				hitIndices.push(index);
				hitCameras.push(camera);
			}
		}

		if(hitIndices.length == 0)
		{
			resetCanvasPickCycle();
			return;
		}

		var hitChoice:Int = 0;
		if(mode == 'Select' && FlxG.keys.pressed.ALT)
		{
			var sameSpot:Bool = Math.abs(FlxG.mouse.screenX - lastCanvasPickX) <= 6
				&& Math.abs(FlxG.mouse.screenY - lastCanvasPickY) <= 6;
			var sameHits:Bool = sameSpot && sameCanvasHitSet(hitIndices);

			// The first Alt+click skips the topmost object. Repeated Alt+clicks
			// cycle through all overlapping layers and wrap back to the top.
			if(sameHits)
				lastCanvasPickChoice = (lastCanvasPickChoice + 1) % hitIndices.length;
			else
				lastCanvasPickChoice = hitIndices.length > 1 ? 1 : 0;

			lastCanvasPickX = FlxG.mouse.screenX;
			lastCanvasPickY = FlxG.mouse.screenY;
			lastCanvasPickPaths = [];
			for(index in hitIndices)
				lastCanvasPickPaths.push(Std.string(targets[index].path));
			hitChoice = lastCanvasPickChoice;
			if(hitIndices.length > 1)
				statusText.text = 'ALT PICK  /  Layer ' + (hitChoice + 1) + ' of ' + hitIndices.length
					+ ' overlapping objects. Alt+click again to cycle.';
		}
		else
		{
			resetCanvasPickCycle();
		}

		var selectedHit:Int = hitIndices[hitChoice];
		var selectedHitCamera:FlxCamera = hitCameras[hitChoice];
		selectTarget(selectedHit, selectedHitCamera);
		if(mode == 'Select') return;
		if(isLocked())
		{
			statusText.text = 'Selected layer is locked. Unlock it in Element Properties.';
			return;
		}
		dragCamera = selectedHitCamera;
		if(dragCamera == null) dragCamera = FlxG.camera;
		if(dragCamera != null)
			FlxG.mouse.getWorldPosition(dragCamera, dragMousePosition);
		dragging = true;
		dragHasChanged = false;
		dragStartX = dragCamera == null ? FlxG.mouse.x : dragMousePosition.x;
		dragStartY = dragCamera == null ? FlxG.mouse.y : dragMousePosition.y;
		dragLayoutX = layout.x;
		dragLayoutY = layout.y;
		dragScaleX = layout.scaleX;
		dragScaleY = layout.scaleY;
		dragStartRotation = layout.rotation;
	}

	function sameCanvasHitSet(indices:Array<Int>):Bool
	{
		if(indices == null || indices.length != lastCanvasPickPaths.length)
			return false;
		for(i in 0...indices.length)
		{
			if(Std.string(targets[indices[i]].path) != lastCanvasPickPaths[i])
				return false;
		}
		return true;
	}

	function resetCanvasPickCycle():Void
	{
		lastCanvasPickX = -1000000;
		lastCanvasPickY = -1000000;
		lastCanvasPickPaths = [];
		lastCanvasPickChoice = 0;
	}

	function hitTarget(target:Dynamic):Bool
	{
		return target != null && hitCameraForSprite(target.sprite) != null;
	}

	/** Return the camera actually under the pointer for this sprite, if any. */
	function hitCameraForSprite(sprite:FlxSprite):FlxCamera
	{
		if(sprite == null || !sprite.exists || !sprite.visible || !sprite.alive || sprite.graphic == null || sprite.graphic.isDestroyed || sprite.frame == null)
			return null;

		// A null cameras array means Flixel draws the sprite through the global
		// camera list. An explicit empty array means it has no assigned cameras.
		var candidateCameras:Array<FlxCamera> = sprite.cameras == null ? FlxG.cameras.list : sprite.cameras;
		if(candidateCameras == null || candidateCameras.length == 0)
			return null;

		for(camera in candidateCameras)
		{
			if(camera == null || !camera.exists || !camera.visible) continue;
			// Test the rendered graphic, not FlxObject's collision hitbox. The
			// transform API accounts for camera, scroll factor, frame size, offset,
			// origin, scale and rotation, so text and offset-heavy sprites remain
			// selectable across their visible bounds.
			var pointerScreen:FlxPoint = FlxG.mouse.getScreenPosition(camera);
			if(pointerScreen == null) continue;
			var pixelPosition:FlxPoint = sprite.transformScreenToPixels(pointerScreen, camera);
			var hit:Bool = pixelPosition != null && pixelPosition.x >= 0 && pixelPosition.y >= 0
				&& pixelPosition.x < sprite.frameWidth && pixelPosition.y < sprite.frameHeight;
			if(pixelPosition != null) pixelPosition.putWeak();
			pointerScreen.putWeak();
			if(hit) return camera;
		}
		return null;
	}

	function updateCanvasGesture():Void
	{
		if(dragCamera != null)
			FlxG.mouse.getWorldPosition(dragCamera, dragMousePosition);
		var worldDX:Float = (dragCamera == null ? FlxG.mouse.x : dragMousePosition.x) - dragStartX;
		var worldDY:Float = (dragCamera == null ? FlxG.mouse.y : dragMousePosition.y) - dragStartY;
		var cameraZoom:Float = dragCamera == null || dragCamera.zoom <= 0 ? 1 : dragCamera.zoom;
		var screenDX:Float = worldDX * cameraZoom;
		var previewScale:Float = GUITransformManager.getPreviewScale(targetState);
		var dx:Float = worldDX / previewScale;
		var dy:Float = worldDY / previewScale;
		if(snapDragToGrid && mode == 'Move')
		{
			dx = Math.round((dragLayoutX + dx) / DRAG_SNAP_SIZE) * DRAG_SNAP_SIZE - dragLayoutX;
			dy = Math.round((dragLayoutY + dy) / DRAG_SNAP_SIZE) * DRAG_SNAP_SIZE - dragLayoutY;
		}
		if(!dragHasChanged && (Math.abs(dx) > 0.5 || Math.abs(dy) > 0.5))
		{
			beginEdit();
			dragHasChanged = true;
		}
		if(!dragHasChanged) return;
		switch(mode)
		{
			case 'Move':
				layout.x = dragLayoutX + dx;
				layout.y = dragLayoutY + dy;
			case 'Resize':
				layout.scaleX = Math.max(0.05, Math.min(8, dragScaleX + dx / 300));
				layout.scaleY = Math.max(0.05, Math.min(8, dragScaleY + dy / 300));
			case 'Rotate':
				layout.rotation = dragStartRotation + screenDX;
		}
		applyLayout(false);
	}

	function beginEdit():Void
	{
		// Preserve complete history state so a failed edit can roll back even when
		// the 80-entry limit would otherwise have shifted the oldest undo record.
		editRollbackSnapshot = GUITransformManager.capture(targetState);
		editRollbackUndo = undoStack.copy();
		editRollbackRedo = redoStack.copy();
		editRollbackDirty = changed;
		undoStack.push(editRollbackSnapshot);
		if(undoStack.length > 80)
			undoStack.shift();
		redoStack = [];
		changed = true;
	}

	function updateDirtyState():Void
	{
		changed = savedSnapshot == null || GUITransformManager.capture(targetState) != savedSnapshot;
	}

	function restoreSelectionPath(path:String):Void
	{
		if(path != null)
		{
			for(i in 0...targets.length)
				if(Std.string(targets[i].path) == path) { selected = i; break; }
		}
		if(selected >= targets.length) selected = targets.length - 1;
		selectedCamera = selected >= 0 && selected < targets.length
			? GUITransformManager.getSpriteCamera(targets[selected].sprite) : null;
		ensureSelectedLayerVisible();
	}

	function applyLayout(checkDirty:Bool = true):Bool
	{
		if(layout == null || selected < 0 || selected >= targets.length)
			return false;
		var selectedPath:String = Std.string(targets[selected].path);
		try
		{
			GUITransformManager.setLayout(targetState, selectedPath, layout);
			GUITransformManager.apply(targetState);
			if(checkDirty) updateDirtyState();
			refreshSelection(false);
			statusText.text = changed ? 'Unsaved changes — ' + shortLabel(targets[selected].label) : 'Changes match the last saved layout.';
			return true;
		}
		catch(error:Dynamic)
		{
			if(editRollbackSnapshot != null)
			{
				try
				{
					GUITransformManager.restore(targetState, editRollbackSnapshot);
				}
				catch(rollbackError:Dynamic)
				{
					trace('GUI transform rollback failed: ' + Std.string(rollbackError));
				}
				undoStack = editRollbackUndo.copy();
				redoStack = editRollbackRedo.copy();
				changed = editRollbackDirty;
				targets = GUITransformManager.collect(targetState);
				restoreSelectionPath(selectedPath);
				editRollbackSnapshot = null;
				if(dragging) { dragging = false; dragHasChanged = false; dragCamera = null; }
				refreshSelection();
			}
			statusText.text = 'EDIT FAILED — ' + Std.string(error);
			trace('GUI Editor transform failed: ' + Std.string(error));
			return false;
		}
	}

	function applyTextOrContent():Void
	{
		if(!canEditSelected()) return;
		var sprite:FlxSprite = targets[selected].sprite;
		if(Std.isOfType(sprite, FlxText))
		{
			if(textInput.text == cast(sprite, FlxText).text) { textInput.hasFocus = false; return; }
			var selectedPath:String = targets[selected].path;
			beginEdit();
			layout.text = textInput.text;
			if(!applyLayout()) return;
			// Text rows use their contents as the visible hierarchy label. Recollect
			// after editing so the object list does not keep the previous text label.
			targets = GUITransformManager.collect(targetState);
			for(i in 0...targets.length)
				if(targets[i].path == selectedPath) { selected = i; break; }
			ensureSelectedLayerVisible();
			refreshSelection();
			textInput.hasFocus = false;
		}
		else if(layout.created != null)
		{
			statusText.text = 'Asset keys are set when an image / atlas / icon is created. Recreate it to change its source.';
		}
	}

	function selectMode():Void { resetCanvasPickCycle(); mode = 'Select'; statusText.text = 'SELECT — click an object; ALT+click cycles overlapping layers.'; }
	function moveMode():Void { resetCanvasPickCycle(); mode = 'Move'; statusText.text = 'MOVE — drag an object in the live game area.'; }
	function resizeMode():Void { resetCanvasPickCycle(); mode = 'Resize'; statusText.text = 'RESIZE — drag horizontally / vertically to scale each axis.'; }
	function rotateMode():Void { resetCanvasPickCycle(); mode = 'Rotate'; statusText.text = 'ROTATE — drag horizontally to rotate the selected object.'; }

	function addTextElement():Void
	{
		// Keep intentional leading / trailing spaces in text content; only use
		// trimming to decide whether the input is effectively empty.
		var value:String = textInput.text == null ? '' : textInput.text;
		if(StringTools.trim(value).length == 0) value = 'New GUI Text';
		addElement('text', 'GUI Text', value);
	}

	function addRectangleElement():Void
	{
		addElement('rectangle', 'GUI Box', '');
	}

	function addImageElement():Void
	{
		var value:String = StringTools.trim(textInput.text);
		if(value.length == 0)
		{
			statusText.text = 'Enter an image key first, e.g. menuDesat or icons/bf.';
			return;
		}
		addElement('image', 'GUI Image', value);
	}

	function addAnimatedElement():Void
	{
		var value:String = StringTools.trim(textInput.text);
		if(value.length == 0)
		{
			statusText.text = 'Enter a Sparrow atlas key, e.g. icons/bf or characters/myCharacter.';
			return;
		}
		addElement('animated', 'Animated Sprite', value);
	}

	function addIconElement():Void
	{
		var value:String = StringTools.trim(textInput.text);
		if(value.length == 0) value = 'bf';
		addElement('icon', 'Health Icon', value);
	}

	function nextElementName(baseName:String):String
	{
		var suffix:Int = 1;
		while(true)
		{
			var candidate:String = baseName + ' ' + suffix;
			var used:Bool = false;
			for(target in targets)
			{
				if(target == null || target.sprite == null) continue;
				var existingName:Dynamic = Reflect.field(target.sprite, 'name');
				if(existingName != null && StringTools.trim(Std.string(existingName)).toLowerCase() == candidate.toLowerCase())
				{
					used = true;
					break;
				}
			}
			if(!used) return candidate;
			suffix++;
		}
		return baseName;
	}

	function addElement(kind:String, baseName:String, value:String):Void
	{
		var beforeSnapshot:String = GUITransformManager.capture(targetState);
		var previousDirty:Bool = changed;
		var previousRedo:Array<String> = redoStack.copy();
		var previousUndo:Array<String> = undoStack.copy();
		beginEdit();
		try
		{
			var name:String = nextElementName(baseName);
			var path:String = GUITransformManager.createElement(targetState, kind, name, value, FlxG.width * 0.42, FlxG.height * 0.42);
			var assetError:String = GUITransformManager.lastAssetError;
			GUITransformManager.apply(targetState);
			targets = GUITransformManager.collect(targetState);
			for(i in 0...targets.length)
			{
				if(targets[i].path == path)
				{
					selected = i;
					break;
				}
			}
			ensureSelectedLayerVisible();
			refreshSelection();
			updateDirtyState();
			editRollbackSnapshot = null;
			statusText.text = assetError == null
				? 'Created ' + name + '. Save to keep it in this mod GUI layout.'
				: 'Created a placeholder for ' + name + '. Asset load failed: ' + assetError;
		}
		catch(error:Dynamic)
		{
			try
			{
				GUITransformManager.restore(targetState, beforeSnapshot);
			}
			catch(rollbackError:Dynamic)
			{
				trace('GUI element creation rollback failed: ' + Std.string(rollbackError));
			}
			undoStack = previousUndo;
			redoStack = previousRedo;
			changed = previousDirty;
			targets = GUITransformManager.collect(targetState);
			ensureSelectedLayerVisible();
			refreshSelection();
			statusText.text = 'Could not create element: ' + Std.string(error);
		}
	}

	function deleteSelected():Void
	{
		if(selected < 0 || selected >= targets.length) return;
		if(isLocked())
		{
			statusText.text = 'This layer is locked. Unlock it before deleting.';
			return;
		}
		var path:String = targets[selected].path;
		var sprite:FlxSprite = targets[selected].sprite;
		var existing:Dynamic = GUITransformManager.getLayout(targetState, path);
		if(sprite != null && !sprite.visible && existing != null && existing.visible == false && existing.created == null)
		{
			statusText.text = 'This original game layer is already hidden.';
			return;
		}

		var beforeSnapshot:String = GUITransformManager.capture(targetState);
		var previousDirty:Bool = changed;
		var previousRedo:Array<String> = redoStack.copy();
		var previousUndo:Array<String> = undoStack.copy();
		beginEdit();
		try
		{
			if(!GUITransformManager.deleteElement(targetState, path))
				throw 'The selected object could not be removed.';
			targets = GUITransformManager.collect(targetState);
			selected = Std.int(Math.min(selected, targets.length - 1));
			ensureSelectedLayerVisible();
			GUITransformManager.apply(targetState);
			refreshSelection();
			updateDirtyState();
			editRollbackSnapshot = null;
			statusText.text = 'Element removed / hidden. Ctrl+Z restores it.';
		}
		catch(error:Dynamic)
		{
			try
			{
				GUITransformManager.restore(targetState, beforeSnapshot);
			}
			catch(rollbackError:Dynamic)
			{
				trace('GUI delete rollback failed: ' + Std.string(rollbackError));
			}
			undoStack = previousUndo;
			redoStack = previousRedo;
			changed = previousDirty;
			targets = GUITransformManager.collect(targetState);
			selected = Std.int(Math.min(selected, targets.length - 1));
			ensureSelectedLayerVisible();
			refreshSelection();
			statusText.text = 'Delete failed: ' + Std.string(error);
		}
	}

	function adjustPosition(dx:Float, dy:Float):Void
	{
		if(!canEditSelected()) return;
		beginEdit(); layout.x += dx; layout.y += dy; applyLayout();
	}

	function adjustScale(dx:Float, dy:Float):Void
	{
		if(!canEditSelected()) return;
		var nextX:Float = Math.max(0.05, Math.min(8, layout.scaleX + dx));
		var nextY:Float = Math.max(0.05, Math.min(8, layout.scaleY + dy));
		if(nextX == layout.scaleX && nextY == layout.scaleY) return;
		beginEdit();
		layout.scaleX = nextX;
		layout.scaleY = nextY;
		applyLayout();
	}

	function adjustRotation(amount:Float):Void
	{
		if(!canEditSelected()) return;
		beginEdit(); layout.rotation += amount; applyLayout();
	}

	function adjustAlpha(amount:Float):Void
	{
		if(!canEditSelected()) return;
		var nextAlpha:Float = Math.max(0, Math.min(1, layout.alpha + amount));
		if(nextAlpha == layout.alpha) return;
		beginEdit(); layout.alpha = nextAlpha; applyLayout();
	}

	function adjustTextSize(amount:Int):Void
	{
		if(!canEditSelected() || !Std.isOfType(targets[selected].sprite, FlxText)) return;
		var text:FlxText = cast targets[selected].sprite;
		var nextSize:Int = Std.int(Math.max(8, Math.min(160, (layout.textSize == null ? text.size : layout.textSize) + amount)));
		if(nextSize == (layout.textSize == null ? text.size : layout.textSize)) return;
		beginEdit();
		layout.textSize = nextSize;
		applyLayout();
	}

	function cycleTextColor():Void
	{
		if(!canEditSelected() || !Std.isOfType(targets[selected].sprite, FlxText)) return;
		beginEdit();
		var current:Dynamic = layout.textColor;
		var color:Int = current == null ? 0xFFFFFFFF : cast current;
		layout.textColor = color == 0xFFFFFFFF ? 0xFFFF4DFF : (color == 0xFFFF4DFF ? 0xFF40E8FF : 0xFFFFFFFF);
		applyLayout();
	}

	function cycleTextAlignment():Void
	{
		if(!canEditSelected() || !Std.isOfType(targets[selected].sprite, FlxText)) return;
		beginEdit();
		var current:String = layout.textAlignment == null ? 'center' : Std.string(layout.textAlignment).toLowerCase();
		layout.textAlignment = current == 'center' ? 'left' : (current == 'left' ? 'right' : 'center');
		applyLayout();
	}

	function toggleVisibility():Void
	{
		if(selected < 0 || selected >= targets.length) return;
		if(isLocked())
		{
			statusText.text = 'This layer is locked. Unlock it before changing visibility.';
			return;
		}
		beginEdit();
		layout.visible = !targets[selected].sprite.visible;
		applyLayout();
		// Keep the hierarchy's eye indicator synchronized with the layer state.
		refreshLayerRows();
	}

	function toggleLock():Void
	{
		if(selected < 0 || selected >= targets.length) return;
		var lockNow:Bool = !isLocked();
		beginEdit();
		layout.locked = lockNow;
		// Use the same transaction / rollback path as every other inspector edit.
		// A failed manager write must not leave a phantom undo entry or dirty state.
		if(!applyLayout()) return;
		statusText.text = lockNow ? 'Layer locked.' : 'Layer unlocked.';
	}

	function previewAnimation():Void
	{
		if(selected < 0 || selected >= targets.length) return;
		var sprite:FlxSprite = targets[selected].sprite;
		if(Std.isOfType(sprite, HealthIcon))
		{
			iconLosingPreview = !iconLosingPreview;
			cast(sprite, HealthIcon).setLosingIcon(iconLosingPreview);
			statusText.text = iconLosingPreview ? 'Previewing the losing icon animation.' : 'Previewing the normal icon animation.';
			return;
		}
		if(sprite.animation != null && sprite.animation.curAnim != null)
		{
			var name:String = sprite.animation.curAnim.name;
			sprite.animation.play(name, true);
			statusText.text = 'Restarted animation: ' + name;
		}
		else
			statusText.text = 'This element has no animation to preview.';
	}

	function isTargetLocked(path:String):Bool
	{
		var value:Dynamic = GUITransformManager.getLayout(targetState, path);
		return value != null && value.locked == true;
	}

	function isLocked():Bool
	{
		return layout != null && layout.locked == true;
	}

	function canEditSelected():Bool
	{
		if(selected < 0 || selected >= targets.length || isLocked())
		{
			if(isLocked()) statusText.text = 'This layer is locked. Unlock it first.';
			return false;
		}
		return true;
	}

	function undo():Void
	{
		if(undoStack.length == 0) return;
		var beforeSnapshot:String = GUITransformManager.capture(targetState);
		var selectedPath:String = selected >= 0 && selected < targets.length ? Std.string(targets[selected].path) : null;
		var previousUndo:Array<String> = undoStack.copy();
		var previousRedo:Array<String> = redoStack.copy();
		var snapshot:String = undoStack.pop();
		try
		{
			GUITransformManager.restore(targetState, snapshot);
			redoStack.push(beforeSnapshot);
			targets = GUITransformManager.collect(targetState);
			restoreSelectionPath(selectedPath);
			updateDirtyState();
			refreshSelection();
			statusText.text = 'Undo applied.';
		}
		catch(error:Dynamic)
		{
			undoStack = previousUndo;
			redoStack = previousRedo;
			try
			{
				GUITransformManager.restore(targetState, beforeSnapshot);
			}
			catch(rollbackError:Dynamic)
			{
				trace('GUI undo rollback failed: ' + Std.string(rollbackError));
			}
			targets = GUITransformManager.collect(targetState);
			restoreSelectionPath(selectedPath);
			refreshSelection();
			statusText.text = 'Undo failed: ' + Std.string(error);
		}
	}

	function redo():Void
	{
		if(redoStack.length == 0) return;
		var beforeSnapshot:String = GUITransformManager.capture(targetState);
		var selectedPath:String = selected >= 0 && selected < targets.length ? Std.string(targets[selected].path) : null;
		var previousUndo:Array<String> = undoStack.copy();
		var previousRedo:Array<String> = redoStack.copy();
		var snapshot:String = redoStack.pop();
		try
		{
			GUITransformManager.restore(targetState, snapshot);
			undoStack.push(beforeSnapshot);
			if(undoStack.length > 80) undoStack.shift();
			targets = GUITransformManager.collect(targetState);
			restoreSelectionPath(selectedPath);
			updateDirtyState();
			refreshSelection();
			statusText.text = 'Redo applied.';
		}
		catch(error:Dynamic)
		{
			undoStack = previousUndo;
			redoStack = previousRedo;
			try
			{
				GUITransformManager.restore(targetState, beforeSnapshot);
			}
			catch(rollbackError:Dynamic)
			{
				trace('GUI redo rollback failed: ' + Std.string(rollbackError));
			}
			targets = GUITransformManager.collect(targetState);
			restoreSelectionPath(selectedPath);
			refreshSelection();
			statusText.text = 'Redo failed: ' + Std.string(error);
		}
	}

	function saveChanges():Void
	{
		try
		{
			GUITransformManager.save(targetState);
			savedSnapshot = GUITransformManager.capture(targetState);
			changed = false;
			statusText.text = 'Saved GUI layout. Existing mod layouts are backed up as .bak.';
		}
		catch(error:Dynamic)
		{
			statusText.text = 'Save failed: ' + Std.string(error);
			return;
		}
		// Confirmation audio and inspector refresh happen after the durable save.
		// Their failure must never misreport a successfully committed file as lost.
		try
		{
			FlxG.sound.play(Paths.sound('confirmMenu'), 0.5);
		}
		catch(soundError:Dynamic)
		{
			trace('GUI layout saved, but confirmation sound failed: ' + Std.string(soundError));
		}
		try
		{
			refreshSelection();
		}
		catch(refreshError:Dynamic)
		{
			trace('GUI layout saved, but inspector refresh failed: ' + Std.string(refreshError));
		}
	}

	function overEditorPanels():Bool
	{
		var x:Float = FlxG.mouse.screenX;
		var y:Float = FlxG.mouse.screenY;
		return y < PANEL_TOP || y > FlxG.height - PANEL_BOTTOM || x < LEFT_WIDTH || x > FlxG.width - RIGHT_WIDTH;
	}

	function closeEditor():Void
	{
		if(editorClosed) return;
		if(changed)
		{
			saveChanges();
			if(changed) return; // Keep the editor open if saving failed.
		}
		// The losing-icon state is a preview only; never leave it applied to the
		// underlying game screen after the editor closes.
		if(selected >= 0 && selected < targets.length && Std.isOfType(targets[selected].sprite, HealthIcon))
			cast(targets[selected].sprite, HealthIcon).setLosingIcon(false);
		editorClosed = true;
		try
		{
			GUITransformManager.clearPreviewBounds(targetState);
		}
		catch(previewError:Dynamic)
		{
			trace('GUI Editor preview cleanup failed: ' + Std.string(previewError));
		}
		try
		{
			if(closeHandler != null) closeHandler();
		}
		catch(parentError:Dynamic)
		{
			trace('GUI Editor parent restore failed: ' + Std.string(parentError));
		}
		GUITransformManager.editorOpen = false;
		close();
	}

	override function destroy():Void
	{
		// If the parent state is destroyed or switches away without the Exit button,
		// release the global editor flag and restore any temporary preview state.
		if(!editorClosed)
		{
			// State transitions outside the editor's Exit button should not silently
			// discard dirty layout edits. closeEditor already saves explicitly; this
			// is the last-resort path for parent-state teardown.
			if(changed && targetState != null)
			{
				try
				{
					GUITransformManager.save(targetState);
				}
				catch(saveError:Dynamic)
				{
					trace('GUI Editor could not save during state teardown: ' + Std.string(saveError));
				}
			}
			if(selected >= 0 && selected < targets.length && Std.isOfType(targets[selected].sprite, HealthIcon))
				cast(targets[selected].sprite, HealthIcon).setLosingIcon(false);
			try
			{
				if(targetState != null) GUITransformManager.clearPreviewBounds(targetState);
			}
			catch(previewError:Dynamic)
			{
				trace('GUI Editor preview cleanup failed during destroy: ' + Std.string(previewError));
			}
			try
			{
				if(closeHandler != null) closeHandler();
			}
			catch(parentError:Dynamic)
			{
				trace('GUI Editor parent restore failed during destroy: ' + Std.string(parentError));
			}
			GUITransformManager.editorOpen = false;
			editorClosed = true;
		}
		super.destroy();
	}
}
