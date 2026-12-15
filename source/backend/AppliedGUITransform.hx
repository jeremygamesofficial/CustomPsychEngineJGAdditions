package backend;

import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.text.FlxText.FlxTextBorderStyle;
import flixel.util.FlxColor;

class AppliedGUITransform
{
	public var baseX:Float;
	public var baseY:Float;
	public var baseScaleX:Float;
	public var baseScaleY:Float;
	public var baseAlpha:Float;
	public var outputX:Float;
	public var outputY:Float;
	public var outputScaleX:Float;
	public var outputScaleY:Float;
	public var outputAlpha:Float;
	public var baseRotation:Float;
	public var outputRotation:Float;
	public var baseVisible:Bool;
	public var outputVisible:Bool;
	public var baseText:String;
	public var outputText:String;
	public var baseFont:String;
	public var baseTextSize:Int;
	public var baseTextColor:FlxColor;
	public var baseBorderColor:FlxColor;
	public var baseBorderSize:Float;
	public var baseAlignment:Dynamic;
	public var baseBorderStyle:FlxTextBorderStyle;

	public function new(sprite:FlxSprite, x:Float, y:Float, baseText:String)
	{
		baseX = x;
		baseY = y;
		baseScaleX = sprite.scale.x;
		baseScaleY = sprite.scale.y;
		baseAlpha = sprite.alpha;
		outputX = x;
		outputY = y;
		outputScaleX = sprite.scale.x;
		outputScaleY = sprite.scale.y;
		outputAlpha = sprite.alpha;
		baseRotation = sprite.angle;
		outputRotation = sprite.angle;
		baseVisible = sprite.visible;
		outputVisible = sprite.visible;
		this.baseText = baseText;
		outputText = baseText;
		if(Std.isOfType(sprite, FlxText))
		{
			var text:FlxText = cast sprite;
			baseFont = text.font;
			baseTextSize = text.size;
			baseTextColor = text.color;
			baseBorderColor = text.borderColor;
			baseBorderSize = text.borderSize;
			baseAlignment = text.alignment;
			baseBorderStyle = text.borderStyle;
		}
	}
}
