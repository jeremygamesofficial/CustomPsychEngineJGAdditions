package backend;

import openfl.utils.Assets;
import haxe.Json;
import backend.ClientPrefs;
import backend.Song;
import psychlua.ModchartSprite;
import states.PlayState;

typedef StageFile = {
	var directory:String;
	var defaultZoom:Float;
	@:optional var isPixelStage:Null<Bool>;
	var stageUI:String;

	var boyfriend:Array<Dynamic>;
	var girlfriend:Array<Dynamic>;
	var opponent:Array<Dynamic>;
	@:optional var hide_girlfriend:Null<Bool>;

	var camera_boyfriend:Array<Float>;
	var camera_opponent:Array<Float>;
	var camera_girlfriend:Array<Float>;
	var camera_speed:Null<Float>;

	@:optional var objects:Array<Dynamic>;
	@:optional var _editorMeta:Dynamic;
}

class StageData {
	public static inline var LOW_QUALITY:Int = 1;
	public static inline var HIGH_QUALITY:Int = 2;
	public static inline var STORY_MODE:Int = 4;
	public static inline var FREEPLAY:Int = 8;
	public static var reservedNames:Array<String> = ['gf', 'gfGroup', 'dad', 'dadGroup', 'boyfriend', 'boyfriendGroup'];

	public static function dummy():StageFile
	{
		return {
			directory: "",
			defaultZoom: 0.9,
			isPixelStage: false,
			stageUI: "normal",

			boyfriend: [770, 100],
			girlfriend: [400, 130],
			opponent: [100, 100],
			hide_girlfriend: false,

			camera_boyfriend: [0, 0],
			camera_opponent: [0, 0],
			camera_girlfriend: [0, 0],
			camera_speed: 1
		};
	}

	public static var forceNextDirectory:String = null;
	public static function loadDirectory(SONG:SwagSong) {
		var stage:String = '';
		if(SONG.stage != null) {
			stage = SONG.stage;
		} else if(SONG.song != null) {
			switch (SONG.song.toLowerCase().replace(' ', '-'))
			{
				case 'spookeez' | 'south' | 'monster':
					stage = 'spooky';
				case 'pico' | 'blammed' | 'philly' | 'philly-nice':
					stage = 'philly';
				case 'milf' | 'satin-panties' | 'high':
					stage = 'limo';
				case 'cocoa' | 'eggnog':
					stage = 'mall';
				case 'winter-horrorland':
					stage = 'mallEvil';
				case 'senpai' | 'roses':
					stage = 'school';
				case 'thorns':
					stage = 'schoolEvil';
				case 'ugh' | 'guns' | 'stress':
					stage = 'tank';
				default:
					stage = 'stage';
			}
		} else {
			stage = 'stage';
		}

		var stageFile:StageFile = getStageFile(stage);
		if(stageFile == null) { //preventing crashes
			forceNextDirectory = '';
		} else {
			forceNextDirectory = stageFile.directory;
		}
	}

	public static function getStageFile(stage:String):StageFile {
		var rawJson:String = null;
		var path:String = Paths.getSharedPath('stages/' + stage + '.json');

		#if MODS_ALLOWED
		var modPath:String = Paths.modFolders('stages/' + stage + '.json');
		if(FileSystem.exists(modPath)) {
			rawJson = File.getContent(modPath);
		} else if(FileSystem.exists(path)) {
			rawJson = File.getContent(path);
		}
		#else
		if(Assets.exists(path)) {
			rawJson = Assets.getText(path);
		}
		#end
		else
		{
			return null;
		}
		try
		{
			return cast tjson.TJSON.parse(rawJson);
		}
		catch (error:Dynamic)
		{
			FlxG.log.error('Failed to parse stage "$stage": ${Std.string(error)}');
			return null;
		}
	}

	public static function addObjectsToState(objectList:Array<Dynamic>, gf:FlxSprite, dad:FlxSprite, boyfriend:FlxSprite,
		?group:Dynamic = null, ?ignoreFilters:Bool = false):Map<String, FlxSprite>
	{
		var addedObjects:Map<String, FlxSprite> = [];
		if(objectList == null) return addedObjects;

		for (index => data in objectList)
		{
			if(data == null || data.type == null)
			{
				FlxG.log.warn('Ignoring stage object at index $index: missing object type.');
				continue;
			}

			var character:FlxSprite = null;
			var characterName:String = null;
			switch(data.type)
			{
				case 'gf', 'gfGroup':
					character = gf;
					characterName = 'gf';
				case 'dad', 'dadGroup':
					character = dad;
					characterName = 'dad';
				case 'boyfriend', 'boyfriendGroup':
					character = boyfriend;
					characterName = 'boyfriend';
			}
			if(characterName != null)
			{
				if(character != null && !addedObjects.exists(characterName))
				{
					character.ID = index;
					if(group != null) group.add(character);
					addedObjects.set(characterName, character);
				}
				continue;
			}

			switch(data.type)
			{
				case 'square', 'sprite', 'animatedSprite':
					var filters:Int = LOW_QUALITY | HIGH_QUALITY;
					if(Std.isOfType(data.filters, Int) || Std.isOfType(data.filters, Float))
						filters = Std.int(data.filters);
					if(!ignoreFilters && !validateVisibility(filters)) continue;

					var x:Float = numberOr(data.x, 0);
					var y:Float = numberOr(data.y, 0);
					var sprite:ModchartSprite = new ModchartSprite(x, y);
					sprite.ID = index;

					try
					{
						if(data.type == 'square')
						{
							sprite.makeGraphic(1, 1, FlxColor.WHITE);
							sprite.antialiasing = false;
						}
						else
						{
							if(data.image == null || Std.string(data.image).length == 0)
								throw 'missing image path';
							if(data.type == 'sprite')
								sprite.loadGraphic(Paths.image(data.image));
							else
							{
								sprite.frames = Paths.getAtlas(data.image);
								if(sprite.frames == null) throw 'atlas was not found';
							}
						}
					}
					catch (error:Dynamic)
					{
						sprite.destroy();
						FlxG.log.warn('Ignoring stage object "${data.name}": could not load its graphic (${Std.string(error)}).');
						continue;
					}

					if(data.type == 'animatedSprite' && Std.isOfType(data.animations, Array))
					{
						try
						{
							var animations:Array<objects.Character.AnimArray> = cast data.animations;
							for (animation in animations)
							{
								if(animation == null || animation.anim == null || animation.name == null) continue;
								if(animation.indices == null || animation.indices.length == 0)
									sprite.animation.addByPrefix(animation.anim, animation.name, animation.fps, animation.loop);
								else
									sprite.animation.addByIndices(animation.anim, animation.name, animation.indices, '', animation.fps, animation.loop);

								if(animation.offsets != null && animation.offsets.length >= 2)
									sprite.addOffset(animation.anim, numberOr(animation.offsets[0], 0), numberOr(animation.offsets[1], 0));

								if(sprite.animation.curAnim == null || data.firstAnimation == animation.anim)
									sprite.playAnim(animation.anim, true);
							}
						}
						catch (error:Dynamic)
						{
							FlxG.log.warn('Stage object "${data.name}" has invalid animation data: ${Std.string(error)}.');
						}
					}

					if(Std.isOfType(data.scale, Array) && data.scale.length >= 2)
					{
						sprite.scale.set(numberOr(data.scale[0], 1), numberOr(data.scale[1], 1));
						sprite.updateHitbox();
					}
					var scrollX:Float = Std.isOfType(data.scroll, Array) && data.scroll.length >= 2 ? numberOr(data.scroll[0], 1) : 1;
					var scrollY:Float = Std.isOfType(data.scroll, Array) && data.scroll.length >= 2 ? numberOr(data.scroll[1], 1) : 1;
					sprite.scrollFactor.set(scrollX, scrollY);
					sprite.color = data.color == null ? FlxColor.WHITE : CoolUtil.colorFromString(Std.string(data.color));
					if(data.alpha != null) sprite.alpha = numberOr(data.alpha, 1);
					if(data.angle != null) sprite.angle = numberOr(data.angle, 0);

					for (property in ['antialiasing', 'flipX', 'flipY'])
					{
						var value:Dynamic = Reflect.field(data, property);
						if(value != null) Reflect.setProperty(sprite, property, value);
					}
					if(!ClientPrefs.data.antialiasing) sprite.antialiasing = false;

					if(group != null) group.add(sprite);
					if(data.name != null && Std.string(data.name).length > 0)
					{
						var name:String = Std.string(data.name);
						if(reservedNames.contains(name))
							FlxG.log.warn('Stage object name "$name" is reserved for a character and will not be exposed to scripts.');
						else if(addedObjects.exists(name))
							FlxG.log.warn('Duplicate stage object name "$name"; only the first object will be exposed to scripts.');
						else
							addedObjects.set(name, sprite);
					}

				default:
					FlxG.log.warn('Ignoring stage object at index $index: unknown type "${data.type}".');
			}
		}
		return addedObjects;
	}

	public static function validateVisibility(filters:Int):Bool
	{
		if(filters < 0) return true;
		if((filters & STORY_MODE) == STORY_MODE)
		{
			if(!PlayState.isStoryMode) return false;
		}
		else if((filters & FREEPLAY) == FREEPLAY && PlayState.isStoryMode)
			return false;

		return ClientPrefs.data.lowQuality
			? (filters & LOW_QUALITY) != 0
			: (filters & HIGH_QUALITY) != 0;
	}

	static function numberOr(value:Dynamic, fallback:Float):Float
	{
		if(value == null) return fallback;
		var number:Float = Std.parseFloat(Std.string(value));
		return Math.isNaN(number) ? fallback : number;
	}

	public static function vanillaSongStage(songName):String
	{
		switch (songName)
		{
			case 'spookeez' | 'south' | 'monster':
				return 'spooky';
			case 'pico' | 'blammed' | 'philly' | 'philly-nice':
				return 'philly';
			case 'milf' | 'satin-panties' | 'high':
				return 'limo';
			case 'cocoa' | 'eggnog':
				return 'mall';
			case 'winter-horrorland':
				return 'mallEvil';
			case 'senpai' | 'roses':
				return 'school';
			case 'thorns':
				return 'schoolEvil';
			case 'ugh' | 'guns' | 'stress':
				return 'tank';
		}
		return 'stage';
	}
}
