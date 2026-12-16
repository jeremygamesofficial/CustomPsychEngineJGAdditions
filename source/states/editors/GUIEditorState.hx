package states.editors;

import backend.CustomGUITabs;
import backend.GUITransformManager;
import backend.MusicBeatSubstate;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.addons.ui.FlxInputText;
import flixel.text.FlxText;
import flixel.text.FlxText.FlxTextBorderStyle;
import flixel.util.FlxColor;

/**
 * Integrated in-game GUI screen library. It is opened from the live GUI Editor,
 * not as a separate developer-menu destination. Saved screens preview and open
 * the same live visual editor without leaving the current editor session.
 */
class GUIEditorState extends MusicBeatSubstate
{
	static inline var SIDEBAR_WIDTH:Int = 310;
	static inline var RIGHT_WIDTH:Int = 370;
	var screenNameInput:FlxInputText;
	var elementNameInput:FlxInputText;
	var elementTypeInput:FlxInputText;
	var elementValueInput:FlxInputText;
	var tabsText:FlxText;
	var elementsText:FlxText;
	var statusText:FlxText;
	var screenRows:Array<FlxText> = [];
	var screenRowBgs:Array<FlxSprite> = [];
	var screenRowNames:Array<String> = [];
	var elementRowBgs:Array<FlxSprite> = [];
	var elementRowTexts:Array<FlxText> = [];
	var elementRowData:Array<Dynamic> = [];
	var actionButtons:Array<Dynamic> = [];
	var screenPageText:FlxText;
	var elementPageText:FlxText;
	var screenOffset:Int = 0;
	var elementOffset:Int = 0;
	var selectedScreen:String = '';
	var selectedElementOriginalName:String = null;
	// Keep the owning screen with the selected row. The editable screen-name field
	// can be changed independently and must never redirect an update/delete.
	var selectedElementScreenName:String = null;
	var previousMouseVisible:Bool = true;
	var workspaceClosed:Bool = false;

	public function new()
	{
		super();
		guiTransformUpdatesEnabled = false;
	}

	override function create():Void
	{
		previousMouseVisible = FlxG.mouse.visible;
		FlxG.mouse.visible = true;

		var bg:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xFF0D0913);
		add(bg);
		addPanel(0, 0, FlxG.width, 82, 0xFF120B1D);
		addPanel(0, 80, FlxG.width, 2, 0xFF8737D8);
		addPanel(18, 98, SIDEBAR_WIDTH, FlxG.height - 178, 0xFF191123);
		addPanel(SIDEBAR_WIDTH + 34, 98, FlxG.width - SIDEBAR_WIDTH - RIGHT_WIDTH - 58, FlxG.height - 178, 0xFF171020);
		addPanel(FlxG.width - RIGHT_WIDTH - 18, 98, RIGHT_WIDTH, FlxG.height - 178, 0xFF191123);
		addPanel(0, FlxG.height - 64, FlxG.width, 64, 0xFF120B1D);
		addPanel(0, FlxG.height - 64, FlxG.width, 2, 0xFF8737D8);

		addText(24, 12, 300, 'PSYCH ENGINE 0.7.3', 20, 0xFFD39BFF, LEFT);
		addText(24, 42, 460, 'GUI EDITOR  /  SCREEN LIBRARY', 13, 0xFFECE4F5, LEFT);
		addText(FlxG.width - 520, 24, 250, 'SCREEN LIBRARY', 16, 0xFFFFD66E, RIGHT);
		addActionButton('BACK TO LIVE EDITOR', FlxG.width - 252, 18, 230, 36, closeWorkspace, true);

		// Screen library.
		addText(34, 114, SIDEBAR_WIDTH - 32, 'SCREEN LIBRARY', 17, 0xFFC58BFF, LEFT);
		addText(34, 142, SIDEBAR_WIDTH - 32, 'Create and organize selectable mod screens.', 11, 0xFFB8A9C7, LEFT);
		addText(34, 174, SIDEBAR_WIDTH - 32, 'SCREEN NAME', 12, 0xFFE6D9F1, LEFT);
		screenNameInput = addInput(34, 196, SIDEBAR_WIDTH - 32, 'My Custom Screen');
		addActionButton('CREATE / SAVE SCREEN', 34, 232, SIDEBAR_WIDTH - 32, 31, saveScreen, true);
		addPanel(34, 278, SIDEBAR_WIDTH - 32, 1, 0xFF49345D);
		addText(34, 292, SIDEBAR_WIDTH - 32, 'SAVED SCREENS', 13, 0xFFC58BFF, LEFT);
		addActionButton('PREV', 34, 302, 48, 22, previousScreenPage, false);
		addActionButton('NEXT', 86, 302, 48, 22, nextScreenPage, false);
		screenPageText = addText(142, 306, SIDEBAR_WIDTH - 150, '1 / 1', 10, 0xFFBDB0C9, LEFT);

		// Workspace overview / screen contents.
		var centerX:Int = SIDEBAR_WIDTH + 52;
		var centerW:Int = FlxG.width - SIDEBAR_WIDTH - RIGHT_WIDTH - 94;
		addText(centerX + 8, 114, centerW - 16, 'SCREEN OVERVIEW', 17, 0xFFC58BFF, LEFT);
		addText(centerX + 8, 142, centerW - 16, 'Choose a screen on the left, then add or edit its elements.', 11, 0xFFB8A9C7, LEFT);
		addPanel(centerX + 8, 176, centerW - 16, 2, 0xFF5D3B77);
		tabsText = addText(centerX + 24, 198, centerW - 48, 'NO SCREEN SELECTED', 24, FlxColor.WHITE, LEFT);
		elementsText = addText(centerX + 24, 250, centerW - 48, 'Create a screen to begin building a custom menu.', 14, 0xFFD3C7DE, LEFT);
		addPanel(centerX + 8, 340, centerW - 16, 1, 0xFF49345D);
		addText(centerX + 24, 358, centerW - 48, 'SCREEN ELEMENTS', 14, 0xFFFFD66E, LEFT);
		var elementPagerX:Int = centerX + centerW - 126;
		elementPageText = addText(elementPagerX - 82, 356, 76, '1 / 1', 10, 0xFFBDB0C9, RIGHT);
		addActionButton('PREV', elementPagerX, 352, 52, 22, previousElementPage, false);
		addActionButton('NEXT', elementPagerX + 56, 352, 52, 22, nextElementPage, false);
		addPanel(centerX + 8, FlxG.height - 252, centerW - 16, 1, 0xFF49345D);
		addText(centerX + 24, FlxG.height - 234, centerW - 48, 'VISUAL EDITING WORKFLOW', 13, 0xFFC58BFF, LEFT);
		addText(centerX + 24, FlxG.height - 208, centerW - 48,
			'Open Preview / Visual Edit to run this screen with the live editor. Changes save to the active mod; ESC leaves visual editing, then ESC again returns to this library.',
			12, 0xFFD3C7DE, LEFT);

		// Element inspector.
		var rightX:Int = FlxG.width - RIGHT_WIDTH - 2;
		var rightW:Int = RIGHT_WIDTH - 32;
		addText(rightX, 114, rightW, 'ELEMENT EDITOR', 17, 0xFFC58BFF, LEFT);
		addText(rightX, 144, rightW, 'Screen element name', 11, 0xFFE6D9F1, LEFT);
		elementNameInput = addInput(rightX, 164, rightW, 'new_element');
		addText(rightX, 204, rightW, 'Element type', 11, 0xFFE6D9F1, LEFT);
		elementTypeInput = addInput(rightX, 224, rightW, 'text');
		addText(rightX, 264, rightW, 'Text, asset key or empty rectangle', 11, 0xFFE6D9F1, LEFT);
		elementValueInput = addInput(rightX, 284, rightW, '');
		addActionButton('NEW ELEMENT', rightX, 326, rightW, 31, newElement, false);
		addActionButton('ADD / UPDATE ELEMENT', rightX, 364, rightW, 31, saveElement, true);
		addActionButton('DELETE SELECTED ELEMENT', rightX, 402, rightW, 31, deleteElement, false);
		addActionButton('DUPLICATE ELEMENT', rightX, 440, rightW, 31, duplicateElement, false);
		addPanel(rightX, 482, rightW, 1, 0xFF49345D);
		addText(rightX, 500, rightW, 'SCREEN ACTIONS', 13, 0xFFC58BFF, LEFT);
		addActionButton('OPEN PREVIEW  /  VISUAL EDIT', rightX, 530, rightW, 34, openSelectedScreen, true);
		addActionButton('DELETE SELECTED SCREEN', rightX, 572, rightW, 31, deleteScreen, false);
		addText(rightX, 612, rightW, 'Types: text / image / animated / icon / rectangle\nAnimated uses Sparrow atlases; icons use HealthIcon.',
			11, 0xFFBDB0C9, LEFT);

		statusText = addText(22, FlxG.height - 42, FlxG.width - 44, 'READY  /  Create a screen or select an existing one.', 13, 0xFFFFD66E, LEFT);
		refreshLists();
		super.create();
	}

	override function update(elapsed:Float):Void
	{
		// FlxInputText clears focus during super.update() when the user clicks
		// elsewhere. Continue processing that click in the workspace instead
		// of discarding it and forcing a second click on the target control.
		var superUpdated:Bool = false;
		var escapeConsumed:Bool = false;
		if(hasFocusedInput())
		{
			if(FlxG.keys.justPressed.ESCAPE)
			{
				clearFocus();
				escapeConsumed = true;
			}
			else
			{
				super.update(elapsed);
				superUpdated = true;
				if(hasFocusedInput()) return;
			}
		}

		updateListHover();
		if(updateActionButtons())
		{
			if(!superUpdated && !workspaceClosed) super.update(elapsed);
			return;
		}
		if(FlxG.mouse.justPressed)
		{
			selectScreenFromList();
			selectElementFromList();
		}
		if(!escapeConsumed && (controls.BACK || FlxG.keys.justPressed.ESCAPE))
		{
			closeWorkspace();
			return;
		}
		if(!superUpdated && !workspaceClosed) super.update(elapsed);
	}

	function addPanel(x:Float, y:Float, width:Float, height:Float, color:FlxColor):Void
	{
		var panel:FlxSprite = new FlxSprite(x, y).makeGraphic(Std.int(width), Std.int(height), color);
		panel.scrollFactor.set();
		add(panel);
	}

	function addText(x:Float, y:Float, width:Float, value:String, size:Int, color:FlxColor, alignment:Dynamic):FlxText
	{
		var text:FlxText = new FlxText(x, y, width, value, size);
		text.setFormat(Paths.font('vcr.ttf'), size, color, alignment, FlxTextBorderStyle.OUTLINE, 0xFF08050B);
		text.scrollFactor.set();
		add(text);
		return text;
	}

	function addInput(x:Float, y:Float, width:Int, value:String):FlxInputText
	{
		var input:FlxInputText = new FlxInputText(x, y, width, value, 14);
		input.scrollFactor.set();
		input.background = true;
		input.backgroundColor = 0xFF24182F;
		input.setFormat(Paths.font('vcr.ttf'), 14, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, 0xFF68468A);
		add(input);
		return input;
	}

	function addActionButton(label:String, x:Float, y:Float, width:Int, height:Int, callback:Void->Void, accent:Bool):Void
	{
		var bg:FlxSprite = new FlxSprite(x, y).makeGraphic(width, height, accent ? 0xFF59249A : 0xFF2A1B3A);
		bg.scrollFactor.set();
		add(bg);
		var edge:FlxSprite = new FlxSprite(x, y).makeGraphic(width, 2, accent ? 0xFFD49AFF : 0xFF71449B);
		edge.scrollFactor.set();
		add(edge);
		var text:FlxText = new FlxText(x + 5, y + Std.int((height - 16) / 2), width - 10, label, 12);
		text.setFormat(Paths.font('vcr.ttf'), 12, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE);
		text.scrollFactor.set();
		add(text);
		actionButtons.push({background: bg, edge: edge, label: text, callback: callback,
			normal: accent ? 0xFF59249A : 0xFF2A1B3A, hover: accent ? 0xFF8136D2 : 0xFF49305F});
	}

	function updateActionButtons():Bool
	{
		for(button in actionButtons)
		{
			var hovered:Bool = FlxG.mouse.overlaps(button.background);
			// Alpha-only hover feedback avoids forcing RGB tint shaders on editor controls.
			button.background.alpha = hovered ? 1 : 0.88;
			button.edge.alpha = hovered ? 1 : 0.68;
			button.label.alpha = hovered ? 1 : 0.78;
			if(hovered && FlxG.mouse.justPressed)
			{
				// Optional UI audio must never prevent the actual editor action.
				try
				{
					FlxG.sound.play(Paths.sound('scrollMenu'), 0.25);
				}
				catch(soundError:Dynamic)
				{
					trace('GUI Screen Workspace button sound failed: ' + Std.string(soundError));
				}
				var callback:Void->Void = cast button.callback;
				try
				{
					callback();
				}
				catch(error:Dynamic)
				{
					statusText.text = 'ACTION FAILED  /  ' + Std.string(error);
					trace('GUI Screen Workspace action failed: ' + Std.string(error));
				}
				return true;
			}
		}
		return false;
	}

	function updateListHover():Void
	{
		for(i in 0...screenRowBgs.length)
		{
			var hovered:Bool = FlxG.mouse.overlaps(screenRowBgs[i]);
			screenRowBgs[i].alpha = hovered ? 1 : 0.9;
			if(i < screenRows.length) screenRows[i].alpha = hovered ? 1 : 0.86;
		}
		for(i in 0...elementRowBgs.length)
		{
			var hovered:Bool = FlxG.mouse.overlaps(elementRowBgs[i]);
			 elementRowBgs[i].alpha = hovered ? 1 : 0.9;
			if(i < elementRowTexts.length) elementRowTexts[i].alpha = hovered ? 1 : 0.86;
		}
	}

	function selectScreenFromList():Void
	{
		for(i in 0...screenRowBgs.length)
		{
			if(FlxG.mouse.overlaps(screenRowBgs[i]))
			{
				selectScreen(screenRowNames[i]);
				return;
			}
		}
	}

	function selectElementFromList():Void
	{
		for(i in 0...elementRowBgs.length)
		{
			if(FlxG.mouse.overlaps(elementRowBgs[i]))
			{
				var element:Dynamic = elementRowData[i];
				selectedElementOriginalName = Std.string(element.name);
				selectedElementScreenName = selectedScreen.length > 0 ? selectedScreen : StringTools.trim(screenNameInput.text);
				elementNameInput.text = Std.string(element.name);
				elementTypeInput.text = Std.string(element.type);
				elementValueInput.text = Std.string(element.value);
				statusText.text = 'ELEMENT SELECTED  /  ' + elementNameInput.text;
				return;
			}
		}
	}

	function selectScreen(name:String):Void
	{
		selectedScreen = name;
		elementOffset = 0;
		selectedElementOriginalName = null;
		selectedElementScreenName = null;
		elementNameInput.text = 'new_element';
		elementTypeInput.text = 'text';
		elementValueInput.text = '';
		screenNameInput.text = name;
		refreshLists();
		statusText.text = 'SELECTED  /  ' + name;
	}

	function saveScreen():Void
	{
		var name:String = StringTools.trim(screenNameInput.text);
		if(name.length == 0)
		{
			statusText.text = 'Enter a name for the screen.';
			return;
		}
		try
		{
			CustomGUITabs.saveTab(name);
			var savedScreen:Dynamic = CustomGUITabs.find(name);
			selectedScreen = savedScreen == null ? name : Std.string(savedScreen.name);
			screenNameInput.text = selectedScreen;
			var savedTabs:Array<Dynamic> = CustomGUITabs.getAll();
			for(i in 0...savedTabs.length)
				if(StringTools.trim(Std.string(savedTabs[i].name)).toLowerCase() == selectedScreen.toLowerCase())
					screenOffset = Std.int(i / screenPageSize()) * screenPageSize();
			selectedElementOriginalName = null;
			selectedElementScreenName = null;
			clearFocus();
			statusText.text = 'SAVED  /  Screen "' + name + '" is ready for elements.';
			refreshLists();
		}
		catch(error:Dynamic)
		{
			statusText.text = 'SAVE FAILED  /  ' + Std.string(error);
		}
	}

	function newElement():Void
	{
		selectedElementOriginalName = null;
		selectedElementScreenName = null;
		elementNameInput.text = 'new_element';
		elementTypeInput.text = 'text';
		elementValueInput.text = '';
		clearFocus();
		statusText.text = 'NEW ELEMENT  /  Enter a name, type and value, then click ADD / UPDATE ELEMENT.';
	}

	function saveElement():Void
	{
		var screenName:String = StringTools.trim(screenNameInput.text);
		var elementName:String = StringTools.trim(elementNameInput.text);
		var type:String = StringTools.trim(elementTypeInput.text).toLowerCase();
		var value:String = elementValueInput.text == null ? '' : elementValueInput.text;
		if(type != 'text') value = StringTools.trim(value);
		if(screenName.length == 0 || CustomGUITabs.find(screenName) == null)
		{
			statusText.text = 'CREATE OR SELECT A SCREEN FIRST.';
			return;
		}
		if(selectedElementOriginalName != null && selectedElementScreenName != null
			&& selectedElementScreenName.toLowerCase() != screenName.toLowerCase())
		{
			statusText.text = 'The selected element belongs to ' + selectedElementScreenName + '. Select that screen or click NEW ELEMENT to create a different item.';
			return;
		}
		if(elementName.length == 0 || (StringTools.trim(value).length == 0 && type != 'rectangle'))
		{
			statusText.text = 'Enter an element name and its content / asset key (rectangles may be empty).';
			return;
		}
		if(type != 'text' && type != 'image' && type != 'animated' && type != 'icon' && type != 'rectangle')
		{
			statusText.text = 'TYPE MUST BE: text, image, animated, icon OR rectangle.';
			return;
		}
		var selectedTab:Dynamic = CustomGUITabs.find(screenName);
		if(selectedTab != null && selectedTab.elements != null)
		{
			var existingElements:Array<Dynamic> = cast selectedTab.elements;
			for(existing in existingElements)
			{
				if(StringTools.trim(Std.string(existing.name)).toLowerCase() == elementName.toLowerCase()
					&& (selectedElementOriginalName == null
						|| StringTools.trim(Std.string(existing.name)).toLowerCase() != selectedElementOriginalName.toLowerCase()))
				{
					statusText.text = 'That element name is already in use on this screen.';
					return;
				}
			}
		}
		try
		{
			CustomGUITabs.saveElement(screenName, elementName, type, value, selectedElementOriginalName);
			var refreshedTab:Dynamic = CustomGUITabs.find(screenName);
			selectedScreen = refreshedTab == null ? screenName : Std.string(refreshedTab.name);
			if(refreshedTab != null && refreshedTab.elements != null)
			{
				var refreshedElements:Array<Dynamic> = cast refreshedTab.elements;
				for(i in 0...refreshedElements.length)
					if(StringTools.trim(Std.string(refreshedElements[i].name)).toLowerCase() == elementName.toLowerCase())
						elementOffset = Std.int(i / elementPageSize()) * elementPageSize();
			}
			selectedElementOriginalName = elementName;
			selectedElementScreenName = selectedScreen;
			clearFocus();
			statusText.text = 'SAVED  /  ' + elementName + ' (' + type + ')';
			refreshLists();
		}
		catch(error:Dynamic)
		{
			statusText.text = 'SAVE FAILED  /  ' + Std.string(error);
		}
	}

	function deleteScreen():Void
	{
		var requestedName:String = selectedScreen.length > 0 ? selectedScreen : StringTools.trim(screenNameInput.text);
		try
		{
			if(requestedName.length == 0)
			{
				statusText.text = 'Select a screen before deleting it.';
				return;
			}
			var existing:Dynamic = CustomGUITabs.find(requestedName);
			if(existing == null)
			{
				statusText.text = 'No screen named "' + requestedName + '" was found.';
				return;
			}
			// The tab lookup is case-insensitive, but persisted layout IDs and their
			// hashed filenames use the canonical stored spelling. Delete that exact key.
			var name:String = Std.string(existing.name);
			var deletedCurrentScreen:Bool = selectedScreen.length > 0 && selectedScreen.toLowerCase() == name.toLowerCase();
			if(!CustomGUITabs.deleteTab(name))
			{
				statusText.text = 'Could not delete screen "' + name + '".';
				return;
			}
			var layoutCleanupWarning:String = null;
			try
			{
				GUITransformManager.deleteCustomScreenLayout(name);
			}
			catch(layoutError:Dynamic)
			{
				layoutCleanupWarning = Std.string(layoutError);
				trace('GUI screen was deleted, but its saved layout could not be removed: ' + layoutCleanupWarning);
			}
			selectedElementOriginalName = null;
			selectedElementScreenName = null;
			elementNameInput.text = 'new_element';
			elementTypeInput.text = 'text';
			elementValueInput.text = '';
			if(deletedCurrentScreen)
			{
				selectedScreen = '';
				screenNameInput.text = '';
				elementOffset = 0;
			}
			else
			{
				// Deleting another screen must not silently deselect the screen that
				// is currently open in the center inspector.
				var stillSelected:Dynamic = CustomGUITabs.find(selectedScreen);
				if(stillSelected != null)
					screenNameInput.text = Std.string(stillSelected.name);
				else
				{ selectedScreen = ''; screenNameInput.text = ''; elementOffset = 0; }
			}
			var remainingTabs:Array<Dynamic> = CustomGUITabs.getAll();
			for(i in 0...remainingTabs.length)
				if(Std.string(remainingTabs[i].name).toLowerCase() == selectedScreen.toLowerCase())
					screenOffset = Std.int(i / screenPageSize()) * screenPageSize();
			clearFocus();
			statusText.text = layoutCleanupWarning == null
				? 'DELETED  /  Screen "' + name + '"'
				: 'DELETED  /  Layout cleanup warning: ' + layoutCleanupWarning;
			refreshLists();
		}
		catch(error:Dynamic)
		{
			statusText.text = 'DELETE FAILED  /  ' + Std.string(error);
		}
	}

	function deleteElement():Void
	{
		var screenName:String = selectedElementOriginalName != null && selectedElementScreenName != null
			? selectedElementScreenName : StringTools.trim(screenNameInput.text);
		var elementName:String = selectedElementOriginalName == null ? StringTools.trim(elementNameInput.text) : selectedElementOriginalName;
		if(selectedElementOriginalName != null && selectedScreen.length > 0 && selectedElementScreenName != null
			&& selectedScreen.toLowerCase() != selectedElementScreenName.toLowerCase())
		{
			statusText.text = 'The selected element belongs to another screen. Select its screen before deleting it.';
			return;
		}
		try
		{
			if(!CustomGUITabs.deleteElement(screenName, elementName))
			{
				statusText.text = 'No element named "' + elementName + '" was found.';
				return;
			}
			elementNameInput.text = 'new_element';
			elementTypeInput.text = 'text';
			elementValueInput.text = '';
			selectedElementOriginalName = null;
			selectedElementScreenName = null;
			clearFocus();
			statusText.text = 'DELETED  /  Element "' + elementName + '"';
			refreshLists();
		}
		catch(error:Dynamic)
		{
			statusText.text = 'DELETE FAILED  /  ' + Std.string(error);
		}
	}

	function duplicateElement():Void
	{
		if(selectedElementOriginalName == null || selectedElementScreenName == null)
		{
			statusText.text = 'Select an existing element before duplicating it.';
			return;
		}
		if(selectedScreen.length > 0 && selectedScreen.toLowerCase() != selectedElementScreenName.toLowerCase())
		{
			statusText.text = 'Select the screen that owns this element before duplicating it.';
			return;
		}
		try
		{
			var tab:Dynamic = CustomGUITabs.find(selectedElementScreenName);
			if(tab == null || tab.elements == null) throw 'The selected screen no longer exists.';
			var elements:Array<Dynamic> = cast tab.elements;
			var source:Dynamic = null;
			for(element in elements)
				if(element != null && StringTools.trim(Std.string(element.name)).toLowerCase() == selectedElementOriginalName.toLowerCase())
				{
					source = element;
					break;
				}
			if(source == null) throw 'The selected element no longer exists.';

			var baseName:String = selectedElementOriginalName + '_copy';
			var duplicateName:String = baseName;
			var suffix:Int = 2;
			while(true)
			{
				var nameExists:Bool = false;
				for(element in elements)
					if(element != null && StringTools.trim(Std.string(element.name)).toLowerCase() == duplicateName.toLowerCase())
					{
						nameExists = true;
						break;
					}
				if(!nameExists) break;
				duplicateName = baseName + '_' + suffix++;
			}

			var screenName:String = Std.string(tab.name);
			CustomGUITabs.saveElement(screenName, duplicateName, Std.string(source.type), Std.string(source.value));
			selectedScreen = screenName;
			screenNameInput.text = screenName;
			selectedElementOriginalName = duplicateName;
			selectedElementScreenName = screenName;
			elementNameInput.text = duplicateName;
			elementTypeInput.text = Std.string(source.type);
			elementValueInput.text = Std.string(source.value);
			elementOffset = Std.int(elements.length / elementPageSize()) * elementPageSize();
			clearFocus();
			statusText.text = 'DUPLICATED  /  ' + duplicateName;
			refreshLists();
		}
		catch(error:Dynamic)
		{
			statusText.text = 'DUPLICATE FAILED  /  ' + Std.string(error);
		}
	}

	function openSelectedScreen():Void
	{
		var name:String = StringTools.trim(screenNameInput.text);
		var tab:Dynamic = CustomGUITabs.find(name);
		if(name.length == 0 || tab == null)
		{
			statusText.text = 'Create or select a screen before opening its preview.';
			return;
		}
		// Layout IDs use the stored screen spelling. Resolve case-insensitive input
		// to the canonical name before creating the preview state.
		name = Std.string(tab.name);
		screenNameInput.text = name;
		selectedScreen = name;
		// Sound is optional; a missing sound asset must not block screen preview.
		try
		{
			FlxG.sound.play(Paths.sound('confirmMenu'));
		}
		catch(soundError:Dynamic)
		{
			trace('Custom GUI preview sound failed: ' + Std.string(soundError));
		}
		try
		{
			openSubState(new CustomGUIPreviewSubState(name, function()
			{
				statusText.text = 'PREVIEW CLOSED  /  Returned to the screen library.';
			}));
			statusText.text = 'PREVIEW OPEN  /  Press ESC to return to the screen library.';
		}
		catch(error:Dynamic)
		{
			statusText.text = 'PREVIEW FAILED  /  ' + Std.string(error);
			trace('Could not open custom GUI preview: ' + Std.string(error));
		}
	}

	function screenPageSize():Int
	{
		// Include the row height as well as the 6px gap in the visible-area calculation.
		return Std.int(Math.max(1, Std.int(Math.floor((FlxG.height - 80 - 330 - 30) / 36)) + 1));
	}

	function elementPageSize():Int
	{
		// Reserve the full 25px element-row height before calculating page size.
		return Std.int(Math.max(1, Std.int(Math.floor((FlxG.height - 280 - 392) / 30)) + 1));
	}

	function previousScreenPage():Void
	{
		screenOffset = Std.int(Math.max(0, screenOffset - screenPageSize()));
		refreshLists();
	}

	function nextScreenPage():Void
	{
		var all:Array<Dynamic> = CustomGUITabs.getAll();
		var size:Int = screenPageSize();
		var lastPageStart:Int = all.length == 0 ? 0 : Std.int((all.length - 1) / size) * size;
		screenOffset = Std.int(Math.min(lastPageStart, screenOffset + size));
		refreshLists();
	}

	function previousElementPage():Void
	{
		elementOffset = Std.int(Math.max(0, elementOffset - elementPageSize()));
		refreshLists();
	}

	function nextElementPage():Void
	{
		var tab:Dynamic = CustomGUITabs.find(StringTools.trim(screenNameInput.text));
		var elements:Array<Dynamic> = tab == null || tab.elements == null ? [] : cast tab.elements;
		var size:Int = elementPageSize();
		var lastPageStart:Int = elements.length == 0 ? 0 : Std.int((elements.length - 1) / size) * size;
		elementOffset = Std.int(Math.min(lastPageStart, elementOffset + size));
		refreshLists();
	}

	function refreshLists():Void
	{
		for(row in screenRows) remove(row, true);
		for(bg in screenRowBgs) remove(bg, true);
		for(row in elementRowTexts) remove(row, true);
		for(bg in elementRowBgs) remove(bg, true);
		screenRows = [];
		screenRowBgs = [];
		screenRowNames = [];
		elementRowTexts = [];
		elementRowBgs = [];
		elementRowData = [];
		var all:Array<Dynamic> = CustomGUITabs.getAll();
		var screenSize:Int = screenPageSize();
		var lastScreenStart:Int = all.length == 0 ? 0 : Std.int((all.length - 1) / screenSize) * screenSize;
		screenOffset = Std.int(Math.max(0, Math.min(screenOffset, lastScreenStart)));
		screenPageText.text = all.length == 0 ? '0 / 0' : (Std.int(screenOffset / screenSize) + 1) + ' / ' + Std.int(Math.ceil(all.length / screenSize));
		var y:Int = 330;
		var screenEnd:Int = Std.int(Math.min(all.length, screenOffset + screenSize));
		for(i in screenOffset...screenEnd)
		{
			var tab:Dynamic = all[i];
			var name:String = Std.string(tab.name);
			var count:Int = tab.elements == null ? 0 : (cast tab.elements:Array<Dynamic>).length;
			var bg:FlxSprite = new FlxSprite(32, y).makeGraphic(SIDEBAR_WIDTH - 28, 30, name == selectedScreen ? 0xFF4B246B : 0xFF24182F);
			bg.scrollFactor.set();
			add(bg);
			var row:FlxText = addText(44, y + 7, SIDEBAR_WIDTH - 52, name + '   /   ' + count + ' ELEMENTS', 11,
				name == selectedScreen ? 0xFFFFE1A0 : 0xFFECE5F3, LEFT);
			screenRowBgs.push(bg);
			screenRows.push(row);
			screenRowNames.push(name);
			y += 36;
			if(y > FlxG.height - 96) break;
		}
		if(all.length == 0)
			screenRows.push(addText(42, 338, SIDEBAR_WIDTH - 48, 'No screens yet.\nCreate your first screen above.', 12, 0xFFBDB0C9, LEFT));

		var selected:Dynamic = CustomGUITabs.find(StringTools.trim(screenNameInput.text));
		if(selected == null)
		{
			elementPageText.text = '0 / 0';
			tabsText.text = 'NO SCREEN SELECTED';
			elementsText.text = 'Create a screen to begin building a custom menu.';
		}
		else
		{
			var elements:Array<Dynamic> = selected.elements == null ? [] : cast selected.elements;
			var elementSize:Int = elementPageSize();
			var lastElementStart:Int = elements.length == 0 ? 0 : Std.int((elements.length - 1) / elementSize) * elementSize;
			elementOffset = Std.int(Math.max(0, Math.min(elementOffset, lastElementStart)));
			elementPageText.text = elements.length == 0 ? '0 / 0' : (Std.int(elementOffset / elementSize) + 1) + ' / ' + Std.int(Math.ceil(elements.length / elementSize));
			tabsText.text = selected.name;
			elementsText.text = elements.length + ' ELEMENTS  /  Select an element below to edit its name, type or content.';
			var rowY:Int = 392;
			var centerLeft:Int = SIDEBAR_WIDTH + 60;
			var centerListWidth:Int = FlxG.width - SIDEBAR_WIDTH - RIGHT_WIDTH - 110;
			var elementEnd:Int = Std.int(Math.min(elements.length, elementOffset + elementSize));
			for(i in elementOffset...elementEnd)
			{
				var element:Dynamic = elements[i];
				var rowBg:FlxSprite = new FlxSprite(centerLeft, rowY).makeGraphic(centerListWidth, 25, 0xFF24182F);
				rowBg.scrollFactor.set();
				add(rowBg);
				var rowText:FlxText = addText(centerLeft + 10, rowY + 5, centerListWidth - 20,
					Std.string(element.name) + '    [' + Std.string(element.type).toUpperCase() + ']    ' + Std.string(element.value), 11, 0xFFECE5F3, LEFT);
				elementRowBgs.push(rowBg);
				elementRowTexts.push(rowText);
				elementRowData.push(element);
				rowY += 30;
				if(rowY > FlxG.height - 280) break;
			}
		}
	}

	function closeWorkspace():Void
	{
		if(workspaceClosed) return;
		clearFocus();
		workspaceClosed = true;
		FlxG.mouse.visible = previousMouseVisible;
		close();
	}

	override function destroy():Void
	{
		if(!workspaceClosed)
			FlxG.mouse.visible = previousMouseVisible;
		workspaceClosed = true;
		super.destroy();
	}

	function hasFocusedInput():Bool
	{
		return (screenNameInput != null && screenNameInput.hasFocus) || (elementNameInput != null && elementNameInput.hasFocus) || (elementTypeInput != null && elementTypeInput.hasFocus) || (elementValueInput != null && elementValueInput.hasFocus);
	}

	function clearFocus():Void
	{
		if(screenNameInput != null) screenNameInput.hasFocus = false;
		if(elementNameInput != null) elementNameInput.hasFocus = false;
		if(elementTypeInput != null) elementTypeInput.hasFocus = false;
		if(elementValueInput != null) elementValueInput.hasFocus = false;
	}
}
