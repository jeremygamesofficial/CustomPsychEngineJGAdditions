package objects;

class HealthIcon extends FlxSprite
{
	public var sprTracker:FlxSprite;
	private var isOldIcon:Bool = false;
	private var isPlayer:Bool = false;
	private var char:String = '';
	private var hasAtlasIcon:Bool = false;
	private var normalIconAnimation:String = 'iconNormal';
	private var losingIconAnimation:String = 'iconLosing';

	public function new(char:String = 'bf', isPlayer:Bool = false, ?allowGPU:Bool = true)
	{
		super();
		isOldIcon = (char == 'bf-old');
		this.isPlayer = isPlayer;
		changeIcon(char, allowGPU);
		scrollFactor.set();
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		if (sprTracker != null)
			setPosition(sprTracker.x + sprTracker.width + 12, sprTracker.y - 30);
	}

	private var iconOffsets:Array<Float> = [0, 0];
	public function changeIcon(char:String, ?allowGPU:Bool = true) {
		if(this.char != char) {
			hasAtlasIcon = false;
			var name:String = 'icons/' + char;
			if(!Paths.fileExists('images/' + name + '.png', IMAGE)) name = 'icons/icon-' + char; //Older versions of psych engine's support
			if(!Paths.fileExists('images/' + name + '.png', IMAGE)) name = 'icons/icon-face'; //Prevents crash from missing icon
			
			if(Paths.fileExists('images/' + name + '.xml', TEXT))
			{
				var atlasXML:String = Paths.getTextFromFile('images/' + name + '.xml');
				var animationPrefixes:Array<String> = [];
				if(atlasXML != null)
				{
					try
					{
						var atlas:Xml = Xml.parse(atlasXML).firstElement();
						for(frame in atlas.elementsNamed('SubTexture'))
						{
							var frameName:String = frame.get('name');
							if(frameName == null) continue;

							var prefix:String = ~/\d+$/.replace(frameName, '');
							while(StringTools.endsWith(prefix, '_') || StringTools.endsWith(prefix, '-'))
								prefix = prefix.substr(0, prefix.length - 1);
							if(prefix.length > 0 && !animationPrefixes.contains(prefix))
								animationPrefixes.push(prefix);
						}
					}
					catch(error:Dynamic)
					{
						trace('Could not parse icon atlas XML for "$char": ' + Std.string(error));
					}
				}

				if(animationPrefixes.length > 0)
				{
					try
					{
						frames = Paths.getSparrowAtlas(name, null, allowGPU);
						var normalPrefix:String = animationPrefixes.contains('normal') ? 'normal'
							: (animationPrefixes.contains('idle') ? 'idle' : animationPrefixes[0]);
						var losingPrefix:String = animationPrefixes.contains('losing') ? 'losing'
							: (animationPrefixes.contains('lose') ? 'lose' : normalPrefix);
						if(losingPrefix == normalPrefix && animationPrefixes.length > 1)
						{
							for(prefix in animationPrefixes)
							{
								if(prefix != normalPrefix)
								{
									losingPrefix = prefix;
									break;
								}
							}
						}

						animation.addByPrefix(normalIconAnimation, normalPrefix, 24, true, isPlayer);
						animation.addByPrefix(losingIconAnimation, losingPrefix, 24, true, isPlayer);
						hasAtlasIcon = true;
						animation.play(normalIconAnimation);
					}
					catch(error:Dynamic)
					{
						trace('Could not load icon atlas for "$char"; using the legacy icon image: ' + Std.string(error));
					}
				}
			}

			if(!hasAtlasIcon)
			{
				var graphic = Paths.image(name, allowGPU);
				loadGraphic(graphic, true, Math.floor(graphic.width / 2), Math.floor(graphic.height));
				animation.add(char, [0, 1], 0, false, isPlayer);
				animation.play(char);
			}
			iconOffsets[0] = (width - 150) / 2;
			iconOffsets[1] = (height - 150) / 2;
			updateHitbox();
			this.char = char;

			if(char.endsWith('-pixel'))
				antialiasing = false;
			else
				antialiasing = ClientPrefs.data.antialiasing;
		}
	}

	public function setLosingIcon(losing:Bool):Void
	{
		if(hasAtlasIcon)
		{
			var targetAnimation:String = losing ? losingIconAnimation : normalIconAnimation;
			if(animation.curAnim == null || animation.curAnim.name != targetAnimation)
				animation.play(targetAnimation);
		}
		else if(animation.curAnim != null)
		{
			animation.curAnim.curFrame = losing ? 1 : 0;
		}
	}

	override function updateHitbox()
	{
		super.updateHitbox();
		offset.x = iconOffsets[0];
		offset.y = iconOffsets[1];
	}

	public function getCharacter():String {
		return char;
	}
}
