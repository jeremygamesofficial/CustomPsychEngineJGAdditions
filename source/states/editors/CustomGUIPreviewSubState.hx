package states.editors;

import backend.CustomGUITabs;
import backend.GUITransformManager;
import backend.MusicBeatSubstate;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.text.FlxText.FlxTextBorderStyle;
import flixel.util.FlxColor;

/**
 * Previews a saved custom GUI screen inside the integrated GUI Editor.
 * Closing the preview reveals the screen library; it never switches game states.
 */
class CustomGUIPreviewSubState extends MusicBeatSubstate
{
	public var guiLayoutId:String;
	public var guiLayoutClass:String = 'states.CustomGUIState';
	var tabName:String;
	var onReturn:Void->Void;
	var returned:Bool = false;
	var editButton:FlxSprite;
	var editButtonLabel:FlxText;
	var footerText:FlxText;
	var errorText:FlxText;

	public function new(tabName:String, onReturn:Void->Void = null)
	{
		super();
		this.tabName = tabName;
		this.guiLayoutId = tabName;
		this.onReturn = onReturn;
	}

	override function create():Void
	{
		FlxG.mouse.visible = true;
		var tab:Dynamic = CustomGUITabs.find(tabName);
		if(tab == null)
		{
			addMessage('SCREEN NOT FOUND', 'This screen may have been deleted or renamed. Press ESC to return to the screen library.');
			super.create();
			return;
		}

		var elements:Array<Dynamic> = tab.elements == null ? [] : cast tab.elements;
		var customBackground:Dynamic = null;
		for(element in elements)
		{
			if(element == null) continue;
			var elementType:String = Std.string(Reflect.field(element, 'type')).toLowerCase();
			if((elementType == 'image' || elementType == 'animated')
				&& StringTools.trim(Std.string(Reflect.field(element, 'name'))).toLowerCase() == 'background')
			{
				customBackground = element;
				break;
			}
		}

		var bg:FlxSprite;
		if(customBackground == null)
		{
			bg = GUITransformManager.createVisualElement('image', 'menuDesat');
			GUITransformManager.setStableName(this, bg, 'screen-background');
			bg.alpha = 0.6;
		}
		else
		{
			bg = safeCreateVisual(Std.string(Reflect.field(customBackground, 'type')).toLowerCase(),
				Std.string(Reflect.field(customBackground, 'value')));
			GUITransformManager.setStableName(this, bg, 'custom-background');
		}
		if(bg != null)
		{
			bg.setGraphicSize(FlxG.width, FlxG.height);
			bg.updateHitbox();
			bg.screenCenter();
			add(bg);
		}

		var title:FlxText = new FlxText(0, 100, FlxG.width, Std.string(tab.name), 48);
		GUITransformManager.setStableName(this, title, 'screen-title');
		title.setFormat(Paths.font('vcr.ttf'), 48, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(title);

		if(elements.length > 0)
		{
			var y:Float = 220;
			for(element in elements)
			{
				if(element == null) continue;
				var elementName:String = Std.string(Reflect.field(element, 'name'));
				var elementType:String = Std.string(Reflect.field(element, 'type')).toLowerCase();
				var elementValue:Dynamic = Reflect.field(element, 'value');
				if(elementName == 'null' || elementName.length == 0) elementName = 'Element';
				if((elementType == 'image' || elementType == 'animated') && elementName.toLowerCase() == 'background')
					continue;
				if(elementType == 'text')
				{
					var text:FlxText = new FlxText(80, y, FlxG.width - 160, Std.string(elementValue), 28);
					GUITransformManager.setStableName(this, text, 'element:' + elementName);
					text.setFormat(Paths.font('vcr.ttf'), 28, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
					add(text);
					y += text.height + 16;
				}
				else
				{
					var visual:FlxSprite = safeCreateVisual(elementType, elementValue == null ? '' : Std.string(elementValue));
					if(visual == null) continue;
					GUITransformManager.setStableName(this, visual, 'element:' + elementName);
					visual.screenCenter(X);
					visual.y = y;
					add(visual);
					y += visual.height + 16;
				}
			}
		}
		else if(Reflect.field(tab, 'text') != null && Std.string(Reflect.field(tab, 'text')).length > 0)
		{
			var content:FlxText = new FlxText(80, 220, FlxG.width - 160, Std.string(Reflect.field(tab, 'text')), 28);
			GUITransformManager.setStableName(this, content, 'screen-content');
			content.setFormat(Paths.font('vcr.ttf'), 28, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			add(content);
		}

		var footer:FlxSprite = new FlxSprite(0, FlxG.height - 58).makeGraphic(FlxG.width, 58, 0xEE100A19);
		footer.scrollFactor.set();
		Reflect.setField(footer, 'guiEditorIgnore', true);
		add(footer);
		footerText = addText(18, FlxG.height - 39, FlxG.width - 250, 'PREVIEW  /  F2 OR EDIT SCREEN TO VISUALLY EDIT  /  ESC RETURNS TO SCREEN LIBRARY', 12);
		Reflect.setField(footerText, 'guiEditorIgnore', true);
		editButton = new FlxSprite(FlxG.width - 212, FlxG.height - 49).makeGraphic(194, 36, 0xFF59249A);
		editButton.scrollFactor.set();
		Reflect.setField(editButton, 'guiEditorIgnore', true);
		add(editButton);
		editButtonLabel = addText(FlxG.width - 208, FlxG.height - 39, 186, 'EDIT SCREEN', 14);
		Reflect.setField(editButtonLabel, 'guiEditorIgnore', true);
		super.create();
	}

	function safeCreateVisual(kind:String, value:String):FlxSprite
	{
		try
		{
			return GUITransformManager.createVisualElement(kind, value);
		}
		catch(error:Dynamic)
		{
			trace('Custom GUI preview could not create ' + kind + ' element: ' + Std.string(error));
			return new FlxSprite().makeGraphic(64, 64, 0xFFFF00FF);
		}
	}

	function addMessage(heading:String, message:String):Void
	{
		var bg:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xFF100A19);
		add(bg);
		addText(0, FlxG.height * 0.36, FlxG.width, heading, 32);
		addText(80, FlxG.height * 0.46, FlxG.width - 160, message, 18);
	}

	function addText(x:Float, y:Float, width:Float, value:String, size:Int):FlxText
	{
		var text:FlxText = new FlxText(x, y, width, value, size);
		text.setFormat(Paths.font('vcr.ttf'), size, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		text.scrollFactor.set();
		add(text);
		return text;
	}

	override function update(elapsed:Float):Void
	{
		if(controls.BACK || FlxG.keys.justPressed.ESCAPE)
		{
			closePreview();
			return;
		}
		if(FlxG.keys.justPressed.F2 || (editButton != null && FlxG.mouse.justPressed && FlxG.mouse.overlaps(editButton)))
		{
			openVisualEditor();
			return;
		}
		if(editButton != null)
		{
			var hovered:Bool = FlxG.mouse.overlaps(editButton);
			editButton.alpha = hovered ? 1 : 0.88;
			editButtonLabel.alpha = hovered ? 1 : 0.8;
		}
		super.update(elapsed);
	}

	function openVisualEditor():Void
	{
		if(subState != null || editButton == null) return;
		GUITransformManager.editorOpen = true;
		FlxG.mouse.visible = true;
		try
		{
			openSubState(new GUIEditorSubState(this, function()
			{
				FlxG.mouse.visible = true;
			}));
			if(footerText != null) footerText.text = 'VISUAL EDITOR OPEN  /  SAVE YOUR CHANGES, THEN EXIT TO RETURN HERE';
		}
		catch(error:Dynamic)
		{
			GUITransformManager.editorOpen = false;
			if(errorText == null)
			{
				errorText = addText(20, FlxG.height - 94, FlxG.width - 40, 'EDITOR OPEN FAILED  /  ' + Std.string(error), 12);
				Reflect.setField(errorText, 'guiEditorIgnore', true);
			}
			trace('Could not open visual editor for custom screen: ' + Std.string(error));
		}
	}

	function closePreview():Void
	{
		if(returned) return;
		returned = true;
		if(onReturn != null)
		{
			try onReturn() catch(error:Dynamic) trace('GUI preview return callback failed: ' + Std.string(error));
		}
		close();
	}
}
