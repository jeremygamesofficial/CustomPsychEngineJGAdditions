package objects;

import backend.animation.PsychAnimationController;

import shaders.RGBPalette;

import flixel.system.FlxAssets.FlxShader;
import flixel.graphics.frames.FlxFrame;

typedef NoteSplashConfig = {
	var anim:String;
	var minFps:Int;
	var maxFps:Int;
	var offsets:Array<Array<Float>>;
	@:optional var animations:Map<String, NoteSplashAnim>;
	@:optional var scale:Float;
	@:optional var allowRGB:Bool;
	@:optional var allowPixel:Bool;
	@:optional var rgb:Array<Null<NoteSplashRGB>>;
}

typedef NoteSplashAnim = {
	var name:String;
	var noteData:Int;
	var prefix:String;
	var indices:Array<Int>;
	var offsets:Array<Float>;
	var fps:Array<Int>;
}

typedef NoteSplashRGB = {
	var r:Null<Int>;
	var g:Null<Int>;
	var b:Null<Int>;
}

class NoteSplash extends FlxSprite
{
	public var rgbShader:PixelSplashShaderRef;
	private var idleAnim:String;
	private var _textureLoaded:String = null;
	private var _configLoaded:String = null;

	public static var defaultNoteSplash(default, never):String = 'noteSplashes/noteSplashes';
	public static var configs:Map<String, NoteSplashConfig> = new Map<String, NoteSplashConfig>();

	public function new(x:Float = 0, y:Float = 0) {
		super(x, y);

		animation = new PsychAnimationController(this);

		var skin:String = null;
		if(PlayState.SONG.splashSkin != null && PlayState.SONG.splashSkin.length > 0) skin = PlayState.SONG.splashSkin;
		else skin = defaultNoteSplash + getSplashSkinPostfix();
		
		rgbShader = new PixelSplashShaderRef();
		shader = rgbShader.shader;
		precacheConfig(skin);
		_configLoaded = skin;
		scrollFactor.set();
		//setupNoteSplash(x, y, 0);
	}

	override function destroy()
	{
		configs.clear();
		super.destroy();
	}

	var maxAnims:Int = 2;
	public function setupNoteSplash(x:Float, y:Float, direction:Int = 0, ?note:Note = null) {
		setPosition(x - Note.swagWidth * 0.95, y - Note.swagWidth);
		aliveTime = 0;

		var texture:String = null;
		if(note != null && note.noteSplashData.texture != null) texture = note.noteSplashData.texture;
		else if(PlayState.SONG.splashSkin != null && PlayState.SONG.splashSkin.length > 0) texture = PlayState.SONG.splashSkin;
		else texture = defaultNoteSplash + getSplashSkinPostfix();
		
		var config:NoteSplashConfig = null;
		if(_textureLoaded != texture)
			config = loadAnims(texture);
		else
			config = precacheConfig(_configLoaded);

		var tempShader:RGBPalette = null;
		if((note == null || note.noteSplashData.useRGBShader) && (PlayState.SONG == null || !PlayState.SONG.disableNoteRGB))
		{
			// If Note RGB is enabled:
			if(note != null && !note.noteSplashData.useGlobalShader)
			{
				
				if(note.noteSplashData.r != -1) note.rgbShader.r = note.noteSplashData.r;
				if(note.noteSplashData.g != -1) note.rgbShader.g = note.noteSplashData.g;
				if(note.noteSplashData.b != -1) note.rgbShader.b = note.noteSplashData.b;
				tempShader = note.rgbShader.parent;
			}
			else tempShader = Note.globalRgbShaders[direction];
		}
		if(tempShader != null && config != null && config.rgb != null)
		{
			var customShader:RGBPalette = new RGBPalette();
			customShader.r = tempShader.r;
			customShader.g = tempShader.g;
			customShader.b = tempShader.b;
			customShader.mult = tempShader.mult;
			var defaultColors:Array<FlxColor> = ClientPrefs.data.arrowRGB[direction];
			if(PlayState.isPixelStage)
				defaultColors = ClientPrefs.data.arrowRGBPixel[direction];
			var colorCount:Int = config.rgb.length < 3 ? config.rgb.length : 3;
			for(i in 0...colorCount)
			{
				var rgb = config.rgb[i];
				if(rgb == null)
				{
					if(i == 0) customShader.r = defaultColors[0];
					else if(i == 1) customShader.g = defaultColors[1];
					else customShader.b = defaultColors[2];
					continue;
				}
				var color:FlxColor = FlxColor.fromRGB(
					rgb.r != null && rgb.r >= 0 ? rgb.r : defaultColors[0].red,
					rgb.g != null && rgb.g >= 0 ? rgb.g : defaultColors[1].green,
					rgb.b != null && rgb.b >= 0 ? rgb.b : defaultColors[2].blue
				);
				switch(i)
				{
					case 0: customShader.r = color;
					case 1: customShader.g = color;
					case 2: customShader.b = color;
				}
			}
			if(note != null)
			{
				if(note.noteSplashData.r != -1) customShader.r = note.noteSplashData.r;
				if(note.noteSplashData.g != -1) customShader.g = note.noteSplashData.g;
				if(note.noteSplashData.b != -1) customShader.b = note.noteSplashData.b;
			}
			tempShader = customShader;
		}

		alpha = ClientPrefs.data.splashAlpha;
		if(note != null) alpha = note.noteSplashData.a;
		rgbShader.copyValues(tempShader);
		if(config != null && config.allowRGB == false)
			rgbShader.copyValues(null);
		var pixelSize:Float = 1;
		if(PlayState.isPixelStage && (config == null || config.allowPixel != false))
			pixelSize = PlayState.daPixelZoom;
		rgbShader.shader.uBlocksize.value = [pixelSize, pixelSize];

		if(note != null) antialiasing = note.noteSplashData.antialiasing;
		if((PlayState.isPixelStage && (config == null || config.allowPixel != false)) || !ClientPrefs.data.antialiasing)
			antialiasing = false;

		_textureLoaded = texture;
		offset.set(10, 10);

		if(config != null && config.animations != null && countAnimations(config.animations) > 0)
		{
			var variants:Array<NoteSplashAnim> = [];
			for(anim in config.animations)
			{
				if(anim != null && anim.noteData % Note.colArray.length == direction && animation.exists(anim.name))
					variants.push(anim);
			}

			if(variants.length < 1 && texture != defaultNoteSplash + getSplashSkinPostfix())
			{
				texture = defaultNoteSplash + getSplashSkinPostfix();
				config = loadAnims(texture);
				if(config != null && config.animations != null)
				{
					for(anim in config.animations)
						if(anim != null && anim.noteData % Note.colArray.length == direction && animation.exists(anim.name))
							variants.push(anim);
				}
			}

			if(variants.length > 0)
			{
				var selected:NoteSplashAnim = variants[FlxG.random.int(0, variants.length - 1)];
				animation.play(selected.name, true);

				var animOffset:Array<Float> = selected.offsets;
				if(animOffset != null)
				{
					if(animOffset.length > 0 && !Math.isNaN(animOffset[0])) offset.x += animOffset[0];
					if(animOffset.length > 1 && !Math.isNaN(animOffset[1])) offset.y += animOffset[1];
				}

				var minFps:Int = selected.fps != null && selected.fps.length > 0 ? selected.fps[0] : 22;
				var maxFps:Int = selected.fps != null && selected.fps.length > 1 ? selected.fps[1] : 26;
				if(minFps < 1) minFps = 22;
				if(maxFps < minFps) maxFps = minFps;
				if(config.scale != null && !Math.isNaN(config.scale))
				{
					scale.set(config.scale, config.scale);
					updateHitbox();
				}
				if(animation.curAnim != null)
					animation.curAnim.frameRate = FlxG.random.int(minFps, maxFps);
				return;
			}
		}

		if(maxAnims < 1)
		{
			kill();
			return;
		}

		scale.set(1, 1);
		updateHitbox();
		var animNum:Int = FlxG.random.int(1, maxAnims);
		animation.play('note' + direction + '-' + animNum, true);
		
		var minFps:Int = 22;
		var maxFps:Int = 26;
		if(config != null)
		{
			var animID:Int = direction + ((animNum - 1) * Note.colArray.length);
			//trace('anim: ${animation.curAnim.name}, $animID');
			var offs:Array<Float> = config.offsets[FlxMath.wrap(animID, 0, config.offsets.length-1)];
			offset.x += offs[0];
			offset.y += offs[1];
			minFps = config.minFps;
			maxFps = config.maxFps;
		}
		else
		{
			offset.x += -58;
			offset.y += -55;
		}

		if(animation.curAnim != null)
			animation.curAnim.frameRate = FlxG.random.int(minFps, maxFps);
	}

	public static function getSplashSkinPostfix()
	{
		var skin:String = '';
		if(ClientPrefs.data.splashSkin != ClientPrefs.defaultData.splashSkin)
			skin = '-' + ClientPrefs.data.splashSkin.trim().toLowerCase().replace(' ', '_');
		return skin;
	}

	function loadAnims(skin:String, ?animName:String = null):NoteSplashConfig {
		maxAnims = 0;
		animation.destroyAnimations();
		frames = Paths.getSparrowAtlas(skin);
		var config:NoteSplashConfig = null;
		if(frames == null)
		{
			skin = defaultNoteSplash + getSplashSkinPostfix();
			frames = Paths.getSparrowAtlas(skin);
			if(frames == null) //if you really need this, you really fucked something up
			{
				skin = defaultNoteSplash;
				frames = Paths.getSparrowAtlas(skin);
			}
		}
		config = precacheConfig(skin);
		_configLoaded = skin;

		if(config != null && config.animations != null)
		{
			for(anim in config.animations)
			{
				if(anim == null || anim.name == null || anim.name.length < 1 || anim.prefix == null || anim.prefix.length < 1)
					continue;

				var animFrames:Array<FlxFrame> = [];
				@:privateAccess
				animation.findByPrefix(animFrames, anim.prefix);
				if(animFrames.length < 1)
					continue;

				var fps:Int = anim.fps != null && anim.fps.length > 1 && anim.fps[1] > 0 ? anim.fps[1] : 24;
				if(anim.indices != null && anim.indices.length > 0)
					animation.addByIndices(anim.name, anim.prefix, anim.indices, "", fps, false);
				else
					animation.addByPrefix(anim.name, anim.prefix, fps, false);
			}
			return config;
		}

		if(animName == null)
			animName = config != null ? config.anim : 'note splash';

		while(true) {
			var animID:Int = maxAnims + 1;
			for (i in 0...Note.colArray.length) {
				if (!addAnimAndCheck('note$i-$animID', '$animName ${Note.colArray[i]} $animID', 24, false)) {
					//trace('maxAnims: $maxAnims');
					return config;
				}
			}
			maxAnims++;
			//trace('currently: $maxAnims');
		}
	}

	public static function precacheConfig(skin:String)
	{
		if(skin == null || skin.trim().length < 1) return null;
		if(configs.exists(skin)) return configs.get(skin);

		var jsonPath:String = 'images/$skin.json';
		if(Paths.fileExists(jsonPath, TEXT))
		{
			try
			{
				var json:Dynamic = haxe.Json.parse(Paths.getTextFromFile(jsonPath));
				var jsonAnimations:Dynamic = Reflect.field(json, "animations");
				var animations:Map<String, NoteSplashAnim> = new Map<String, NoteSplashAnim>();
				if(jsonAnimations != null)
				{
					for(name in Reflect.fields(jsonAnimations))
					{
						var raw:Dynamic = Reflect.field(jsonAnimations, name);
						var prefix:String = stringValue(Reflect.field(raw, "prefix"));
						if(prefix.length < 1)
							continue;

						var noteData:Int = intValue(Reflect.field(raw, "noteData"), 0);
						if(noteData < 0)
							continue;
						var offsets:Array<Float> = floatArray(Reflect.field(raw, "offsets"), [0, 0]);
						if(offsets.length < 2) offsets = [0, 0];
						var fps:Array<Int> = intArray(Reflect.field(raw, "fps"), [22, 26]);
						if(fps.length < 2) fps = [22, 26];
						if(fps[0] < 1) fps[0] = 22;
						if(fps[1] < fps[0]) fps[1] = fps[0];

						animations.set(name, {
							name: stringValue(Reflect.field(raw, "name"), name),
							noteData: noteData,
							prefix: prefix,
							indices: intArray(Reflect.field(raw, "indices"), []),
							offsets: offsets,
							fps: fps
						});
					}
				}

				if(countAnimations(animations) > 0)
				{
					var scale:Float = floatValue(Reflect.field(json, "scale"), 1);
					if(scale <= 0) scale = 1;
					var jsonConfig:NoteSplashConfig = {
						anim: "",
						minFps: 22,
						maxFps: 26,
						offsets: [[0, 0]],
						animations: animations,
						scale: scale,
						allowRGB: boolValue(Reflect.field(json, "allowRGB"), true),
						allowPixel: boolValue(Reflect.field(json, "allowPixel"), true),
						rgb: parseRGB(Reflect.field(json, "rgb"))
					};
					configs.set(skin, jsonConfig);
					return jsonConfig;
				}
			}
			catch(error:Dynamic)
			{
				trace('Invalid note splash JSON at "$jsonPath": ${Std.string(error)}. Trying legacy TXT config.');
			}
		}

		var path:String = Paths.getPath('images/$skin.txt', TEXT, true);
		var configFile:Array<String> = CoolUtil.coolTextFile(path);
		if(configFile == null || configFile.length < 2) return null;
		
		var anim:String = configFile[0].trim();
		if(anim.length < 1) return null;

		var minFps:Int = 22;
		var maxFps:Int = 26;
		var framerates:Array<String> = StringTools.replace(configFile[1].trim(), '\t', ' ').split(' ');
		while(framerates.remove('')) {}
		if(framerates.length >= 2)
		{
			var parsedMin:Null<Int> = Std.parseInt(framerates[0]);
			var parsedMax:Null<Int> = Std.parseInt(framerates[1]);
			if(parsedMin != null && parsedMin > 0) minFps = parsedMin;
			if(parsedMax != null && parsedMax > 0) maxFps = parsedMax;
		}
		if(maxFps < minFps) maxFps = minFps;

		var offs:Array<Array<Float>> = [];
		for (i in 2...configFile.length)
		{
			var line:String = configFile[i].trim();
			if(line.length < 1) continue;

			var animOffs:Array<String> = StringTools.replace(line, '\t', ' ').split(' ');
			while(animOffs.remove('')) {}
			var x:Float = animOffs.length > 0 ? Std.parseFloat(animOffs[0]) : 0;
			var y:Float = animOffs.length > 1 ? Std.parseFloat(animOffs[1]) : 0;
			if(Math.isNaN(x)) x = 0;
			if(Math.isNaN(y)) y = 0;
			offs.push([x, y]);
		}
		if(offs.length < 1) offs.push([0, 0]);

		var config:NoteSplashConfig = {
			anim: anim,
			minFps: minFps,
			maxFps: maxFps,
			offsets: offs,
			animations: null,
			scale: 1,
			allowRGB: true,
			allowPixel: true,
			rgb: null
		};
		configs.set(skin, config);
		return config;
	}

	static function countAnimations(animations:Map<String, NoteSplashAnim>):Int
	{
		var count:Int = 0;
		for(_ in animations) count++;
		return count;
	}

	static function stringValue(value:Dynamic, ?fallback:String = ""):String
	{
		return value == null ? fallback : Std.string(value);
	}

	static function intValue(value:Dynamic, fallback:Int):Int
	{
		var parsed:Null<Int> = Std.parseInt(Std.string(value));
		return parsed == null ? fallback : parsed;
	}

	static function floatValue(value:Dynamic, fallback:Float):Float
	{
		var parsed:Float = Std.parseFloat(Std.string(value));
		return Math.isNaN(parsed) ? fallback : parsed;
	}

	static function boolValue(value:Dynamic, fallback:Bool):Bool
	{
		return value == null ? fallback : value == true;
	}

	static function floatArray(value:Dynamic, fallback:Array<Float>):Array<Float>
	{
		if(!Std.isOfType(value, Array)) return fallback.copy();
		var result:Array<Float> = [];
		for(item in (cast value:Array<Dynamic>))
			result.push(floatValue(item, 0));
		return result;
	}

	static function intArray(value:Dynamic, fallback:Array<Int>):Array<Int>
	{
		if(!Std.isOfType(value, Array)) return fallback.copy();
		var result:Array<Int> = [];
		for(item in (cast value:Array<Dynamic>))
		{
			var parsed:Int = intValue(item, -1);
			if(parsed >= 0)
				result.push(parsed);
		}
		return result;
	}

	static function parseRGB(value:Dynamic):Array<Null<NoteSplashRGB>>
	{
		if(!Std.isOfType(value, Array)) return null;
		var result:Array<Null<NoteSplashRGB>> = [];
		for(item in (cast value:Array<Dynamic>))
		{
			if(item == null)
			{
				result.push(null);
				continue;
			}
			result.push({
				r: parseNullableInt(Reflect.field(item, "r")),
				g: parseNullableInt(Reflect.field(item, "g")),
				b: parseNullableInt(Reflect.field(item, "b"))
			});
		}
		return result;
	}

	static function parseNullableInt(value:Dynamic):Null<Int>
	{
		if(value == null) return null;
		var parsed:Null<Int> = Std.parseInt(Std.string(value));
		return parsed;
	}

	function addAnimAndCheck(name:String, anim:String, ?framerate:Int = 24, ?loop:Bool = false)
	{
		var animFrames = [];
		@:privateAccess
		animation.findByPrefix(animFrames, anim); // adds valid frames to animFrames

		if(animFrames.length < 1) return false;
	
		animation.addByPrefix(name, anim, framerate, loop);
		return true;
	}

	static var aliveTime:Float = 0;
	static var buggedKillTime:Float = 0.5; //automatically kills note splashes if they break to prevent it from flooding your HUD
	override function update(elapsed:Float) {
		aliveTime += elapsed;
		if((animation.curAnim != null && animation.curAnim.finished) ||
			(animation.curAnim == null && aliveTime >= buggedKillTime)) kill();

		super.update(elapsed);
	}
}

class PixelSplashShaderRef {
	public var shader:PixelSplashShader = new PixelSplashShader();

	public function copyValues(tempShader:RGBPalette)
	{
		var enabled:Bool = false;
		if(tempShader != null)
			enabled = true;

		if(enabled)
		{
			for (i in 0...3)
			{
				shader.r.value[i] = tempShader.shader.r.value[i];
				shader.g.value[i] = tempShader.shader.g.value[i];
				shader.b.value[i] = tempShader.shader.b.value[i];
			}
			shader.mult.value[0] = tempShader.shader.mult.value[0];
		}
		else shader.mult.value[0] = 0.0;
	}

	public function new()
	{
		shader.r.value = [0, 0, 0];
		shader.g.value = [0, 0, 0];
		shader.b.value = [0, 0, 0];
		shader.mult.value = [1];

		var pixel:Float = 1;
		if(PlayState.isPixelStage) pixel = PlayState.daPixelZoom;
		shader.uBlocksize.value = [pixel, pixel];
		//trace('Created shader ' + Conductor.songPosition);
	}
}

class PixelSplashShader extends FlxShader
{
	@:glFragmentHeader('
		#pragma header
		
		uniform vec3 r;
		uniform vec3 g;
		uniform vec3 b;
		uniform float mult;
		uniform vec2 uBlocksize;

		vec4 flixel_texture2DCustom(sampler2D bitmap, vec2 coord) {
			vec2 blocks = openfl_TextureSize / uBlocksize;
			vec4 color = flixel_texture2D(bitmap, floor(coord * blocks) / blocks);
			if (!hasTransform) {
				return color;
			}

			if(color.a == 0.0 || mult == 0.0) {
				return color * openfl_Alphav;
			}

			vec4 newColor = color;
			newColor.rgb = min(color.r * r + color.g * g + color.b * b, vec3(1.0));
			newColor.a = color.a;
			
			color = mix(color, newColor, mult);
			
			if(color.a > 0.0) {
				return vec4(color.rgb, color.a);
			}
			return vec4(0.0, 0.0, 0.0, 0.0);
		}')

	@:glFragmentSource('
		#pragma header

		void main() {
			gl_FragColor = flixel_texture2DCustom(bitmap, openfl_TextureCoordv);
		}')

	public function new()
	{
		super();
	}
}