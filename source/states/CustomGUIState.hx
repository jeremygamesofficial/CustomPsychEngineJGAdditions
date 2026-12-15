package states;

import backend.CustomGUITabs;
import backend.GUITransformManager;

class CustomGUIState extends MusicBeatState
{
	public var tabName:String;
	public var guiLayoutId:String;
	var tab:Dynamic;
	var title:FlxText;

	public function new(tabName:String)
	{
		super();
		var resolvedTab:Dynamic = CustomGUITabs.find(tabName);
		this.tabName = resolvedTab == null ? tabName : Std.string(resolvedTab.name);
		guiLayoutId = this.tabName;
	}

	override function create():Void
	{
		tab = CustomGUITabs.find(tabName);
		if(tab == null)
		{
			MusicBeatState.switchState(new MainMenuState());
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

		// A custom background replaces the fallback. Drawing both stacked full-screen
		// images wastes a draw call and unintentionally dims/transforms the custom one.
		var bg:FlxSprite;
		if(customBackground == null)
		{
			bg = GUITransformManager.createVisualElement('image', 'menuDesat');
			GUITransformManager.setStableName(this, bg, 'screen-background');
			bg.alpha = 0.6;
		}
		else
		{
			var backgroundValue:Dynamic = Reflect.field(customBackground, 'value');
			bg = createVisualElement(Std.string(Reflect.field(customBackground, 'type')).toLowerCase(), backgroundValue == null ? '' : Std.string(backgroundValue));
			GUITransformManager.setStableName(this, bg, 'custom-background');
		}
		bg.setGraphicSize(FlxG.width, FlxG.height);
		bg.updateHitbox();
		bg.screenCenter();
		add(bg);

		title = new FlxText(0, 100, FlxG.width, tab.name, 48);
		GUITransformManager.setStableName(this, title, 'screen-title');
		title.setFormat(Paths.font('vcr.ttf'), 48, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(title);

		if(elements.length > 0)
		{
			var y:Float = 220;
			for(element in elements)
			{
				if(element == null) continue;
				var elementType:String = Std.string(Reflect.field(element, 'type')).toLowerCase();
				if((elementType == 'image' || elementType == 'animated') && StringTools.trim(Std.string(Reflect.field(element, 'name'))).toLowerCase() == 'background')
					continue;
				if(elementType == 'text')
				{
					var text:FlxText = new FlxText(80, y, FlxG.width - 160, Reflect.field(element, 'value') == null ? '' : Std.string(Reflect.field(element, 'value')), 28);
					GUITransformManager.setStableName(this, text, 'element:' + Std.string(Reflect.field(element, 'name')));
					text.setFormat(Paths.font('vcr.ttf'), 28, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
					add(text);
					y += text.height + 16;
				}
				else
				{
					var visual:FlxSprite;
					try
					{
						visual = createVisualElement(elementType, Reflect.field(element, 'value') == null ? '' : Std.string(Reflect.field(element, 'value')));
					}
					catch(error:Dynamic)
					{
						trace('Custom GUI element ' + Std.string(Reflect.field(element, 'name')) + ' could not be loaded: ' + Std.string(error));
						visual = new FlxSprite().makeGraphic(64, 64, 0xFFFF00FF);
					}
					GUITransformManager.setStableName(this, visual, 'element:' + Std.string(Reflect.field(element, 'name')));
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

		var help:FlxText = new FlxText(0, FlxG.height - 48, FlxG.width, 'Press ESC to return', 18);
		GUITransformManager.setStableName(this, help, 'screen-help');
		help.setFormat(Paths.font('vcr.ttf'), 18, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(help);
		super.create();
	}

	function createVisualElement(elementType:String, value:String):FlxSprite
	{
		return GUITransformManager.createVisualElement(elementType, value);
	}

	override function update(elapsed:Float):Void
	{
		if(controls.BACK || FlxG.keys.justPressed.ESCAPE)
		{
			GUITransformManager.pendingEditorOpen = false;
			MusicBeatState.switchState(new MainMenuState());
			return;
		}
		super.update(elapsed);
	}

}
