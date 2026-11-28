package funkin.ui.debug.charting.components;

#if FEATURE_CHART_EDITOR
import flixel.FlxG;
import flixel.math.FlxRect;
import flixel.util.FlxColor;
import funkin.data.stage.StageData;
import funkin.data.stage.StageRegistry;
import funkin.graphics.FunkinSprite;
import funkin.play.character.BaseCharacter;
import funkin.play.character.BaseCharacter.CharacterType;
import funkin.ui.haxeui.components.CharacterPlayer;
import funkin.util.assets.FlxAnimationUtil;

class ChartEditorStageBackdrop
{
  public final stageId:String;

  final characterType:CharacterType;

  final props:Array<{sprite:FunkinSprite, zIndex:Int}> = [];

  var characterData:Null<StageDataCharacter> = null;

  var lastUpdateTicks:Float = -1;

  final clip:FlxRect = FlxRect.get();

  public var enabled:Bool = true;

  public var cameraZoom(default, null):Float = 1.0;

  public function new(stageId:String, characterType:CharacterType)
  {
    this.stageId = stageId;
    this.characterType = characterType;
    build();
  }

  function build():Void
  {
    var data:Null<StageData> = null;
    try
    {
      data = StageRegistry.instance.parseEntryData(stageId);
    }
    catch (e:Dynamic)
    {
      data = null;
    }
    if (data == null) return;

    cameraZoom = (data.cameraZoom == null || data.cameraZoom <= 0) ? 1.0 : data.cameraZoom;

    characterData = switch (characterType)
    {
      case BF: data.characters?.bf;
      case DAD: data.characters?.dad;
      case GF: data.characters?.gf;
      default: null;
    };

    for (dataProp in data.props)
    {
      final sprite:Null<FunkinSprite> = buildProp(dataProp);
      if (sprite != null) props.push({sprite: sprite, zIndex: dataProp.zIndex});
    }

    props.sort((a, b) -> a.zIndex - b.zIndex);
  }

  function buildProp(dataProp:StageDataProp):Null<FunkinSprite>
  {
    final assetPath:String = dataProp.assetPath ?? '';
    if (assetPath.length == 0) return null;
    final isSolidColor:Bool = assetPath.startsWith('#');
    final isGif:Bool = dataProp.animType == 'gif' || assetPath.toLowerCase().endsWith('.gif');
    if (isGif || dataProp.animType == 'animateatlas') return null;
    final blendName:String = (dataProp.blend ?? '').toLowerCase();
    if (blendName != '' && blendName != 'normal') return null;

    final sprite:FunkinSprite = new FunkinSprite();
    try
    {
      if (isSolidColor)
      {
        var width:Int = 1;
        var height:Int = 1;
        switch (dataProp.scale)
        {
          case Left(value):
            width = Std.int(value);
            height = Std.int(value);
          case Right(values):
            width = Std.int(values[0]);
            height = Std.int(values[1]);
        }
        sprite.makeSolidColor(width, height, FlxColor.fromString(assetPath));
      }
      else if (dataProp.animations != null && dataProp.animations.length > 0)
      {
        final path:String = funkin.assets.Paths.formatRelative(assetPath, 'gameplay/stages/$stageId', Constants.EXT_IMAGE);
        if (dataProp.animType == 'packer') sprite.loadPacker(path);
        else
          sprite.loadSparrow(path);
        if (dataProp.animType != 'packer') FlxAnimationUtil.addAtlasAnimations(sprite, dataProp.animations);
        else
          for (anim in dataProp.animations) sprite.animation.add(anim.name, anim.frameIndices);
        final startAnim:Null<String> = dataProp.startingAnimation ?? dataProp.animations[0].name;
        if (startAnim != null && sprite.animation.exists(startAnim)) sprite.animation.play(startAnim, true);
      }
      else
      {
        sprite.loadTexture(funkin.assets.Paths.formatRelative(assetPath, 'gameplay/stages/$stageId', 'png'));
      }
    }
    catch (e:Dynamic)
    {
      sprite.destroy();
      return null;
    }

    if (sprite.frames == null || sprite.frames.numFrames == 0)
    {
      sprite.destroy();
      return null;
    }

    if (!isSolidColor)
    {
      switch (dataProp.scale)
      {
        case Left(value):
          sprite.scale.set(value, value);
        case Right(values):
          sprite.scale.set(values[0], values[1]);
      }
    }
    sprite.updateHitbox();
    sprite.x = dataProp.position[0];
    sprite.y = dataProp.position[1];
    sprite.alpha = dataProp.alpha;
    sprite.antialiasing = !dataProp.isPixel;
    sprite.scrollFactor.set(dataProp.scroll[0], dataProp.scroll[1]);
    sprite.angle = dataProp.angle;
    if (!isSolidColor && dataProp.color != null) sprite.color = FlxColor.fromString(dataProp.color);
    @:privateAccess sprite.blend = openfl.display.BlendMode.fromString(dataProp.blend);
    sprite.flipX = dataProp.flipX;
    sprite.flipY = dataProp.flipY;
    return sprite;
  }

  public function draw(player:CharacterPlayer, behind:Bool):Void
  {
    if (!enabled || characterData == null || props.length == 0) return;
    final character:Null<BaseCharacter> = player.character;
    if (character == null || !character.visible) return;

    if (lastUpdateTicks != FlxG.game.ticks)
    {
      lastUpdateTicks = FlxG.game.ticks;
      for (prop in props)
      {
        if (prop.sprite.animation.curAnim != null) prop.sprite.animation.update(FlxG.elapsed);
      }
    }

    final stageScale:Float = characterData.scale ?? 1.0;
    final worldScale:Float = character.getBaseScale() * stageScale;
    if (worldScale == 0) return;
    final k:Float = character.scale.x / worldScale;

    final previewFeetX:Float = character.x + character.characterOrigin.x - character.globalOffsets[0];
    final previewFeetY:Float = character.y + character.characterOrigin.y - character.globalOffsets[1];
    final worldFeetX:Float = characterData.position[0];
    final worldFeetY:Float = characterData.position[1];

    final cameraOffsetX:Float = characterData.cameraOffsets != null ? characterData.cameraOffsets[0] : 0;
    final cameraOffsetY:Float = characterData.cameraOffsets != null ? characterData.cameraOffsets[1] : 0;
    final focusX:Float = worldFeetX + cameraOffsetX;
    final focusY:Float = worldFeetY - (character.height / k) / 2 + cameraOffsetY;
    final scrollX:Float = focusX - FlxG.width / 2;
    final scrollY:Float = focusY - FlxG.height / 2;

    clip.copyFrom(player.clipArea);
    final zoom:Float = player.getEffectiveZoom();

    final characterZ:Int = characterData.zIndex;

    for (prop in props)
    {
      if (behind != (prop.zIndex <= characterZ)) continue;
      drawProp(prop.sprite, player, k, zoom, previewFeetX, previewFeetY, worldFeetX, worldFeetY, scrollX, scrollY);
    }
  }

  function drawProp(sprite:FunkinSprite, player:CharacterPlayer, k:Float, zoom:Float, previewFeetX:Float, previewFeetY:Float, worldFeetX:Float, worldFeetY:Float,
      scrollX:Float, scrollY:Float):Void
  {
    final oldX:Float = sprite.x;
    final oldY:Float = sprite.y;
    final oldScaleX:Float = sprite.scale.x;
    final oldScaleY:Float = sprite.scale.y;
    final oldScrollX:Float = sprite.scrollFactor.x;
    final oldScrollY:Float = sprite.scrollFactor.y;

    final worldLeft:Float = oldX - sprite.offset.x + sprite.origin.x * (1 - oldScaleX) + scrollX * (1 - oldScrollX);
    final worldTop:Float = oldY - sprite.offset.y + sprite.origin.y * (1 - oldScaleY) + scrollY * (1 - oldScrollY);

    final centerX:Float = clip.x + clip.width / 2;
    final centerY:Float = clip.y + clip.height / 2;
    final newScaleX:Float = oldScaleX * k * zoom;
    final newScaleY:Float = oldScaleY * k * zoom;
    final previewLeft:Float = centerX + (previewFeetX + (worldLeft - worldFeetX) * k - centerX) * zoom;
    final previewTop:Float = centerY + (previewFeetY + (worldTop - worldFeetY) * k - centerY) * zoom;
    final previewWidth:Float = sprite.frameWidth * Math.abs(newScaleX);
    final previewHeight:Float = sprite.frameHeight * Math.abs(newScaleY);

    if (previewLeft > clip.right || previewTop > clip.bottom || previewLeft + previewWidth < clip.left || previewTop + previewHeight < clip.top) return;

    sprite.scale.set(newScaleX, newScaleY);
    sprite.scrollFactor.set(0, 0);
    sprite.x = previewLeft + sprite.offset.x - sprite.origin.x * (1 - newScaleX);
    sprite.y = previewTop + sprite.offset.y - sprite.origin.y * (1 - newScaleY);
    sprite.cameras = player.character.cameras;

    if (sprite.angle == 0 && newScaleX != 0 && newScaleY != 0 && !usesRenderTexture(sprite))
    {
      final localLeft:Float = Math.max(0, (clip.left - previewLeft) / Math.abs(newScaleX));
      final localTop:Float = Math.max(0, (clip.top - previewTop) / Math.abs(newScaleY));
      final localRight:Float = Math.min(sprite.frameWidth, (clip.right - previewLeft) / Math.abs(newScaleX));
      final localBottom:Float = Math.min(sprite.frameHeight, (clip.bottom - previewTop) / Math.abs(newScaleY));
      final rectX:Float = sprite.flipX ? sprite.frameWidth - localRight : localLeft;
      final rectY:Float = sprite.flipY ? sprite.frameHeight - localBottom : localTop;
      final rectWidth:Float = Math.max(0, localRight - localLeft);
      final rectHeight:Float = Math.max(0, localBottom - localTop);
      if (rectWidth < 1 || rectHeight < 1)
      {
        restore(sprite, oldX, oldY, oldScaleX, oldScaleY, oldScrollX, oldScrollY);
        return;
      }
      final rect:FlxRect = sprite.clipRect ?? FlxRect.get();
      rect.set(rectX, rectY, rectWidth, rectHeight);
      sprite.clipRect = rect;
      @:privateAccess sprite._lastClipRect.set(Math.NaN);
      sprite.draw();
    }

    restore(sprite, oldX, oldY, oldScaleX, oldScaleY, oldScrollX, oldScrollY);
  }

  static function usesRenderTexture(sprite:FunkinSprite):Bool
  {
    if (sprite.blend != null && sprite.blend != openfl.display.BlendMode.NORMAL) return true;
    if (sprite.shader != null) return true;
    @:privateAccess return sprite.checkRenderTexture();
  }

  function restore(sprite:FunkinSprite, x:Float, y:Float, scaleX:Float, scaleY:Float, scrollX:Float, scrollY:Float):Void
  {
    sprite.scale.set(scaleX, scaleY);
    sprite.scrollFactor.set(scrollX, scrollY);
    sprite.x = x;
    sprite.y = y;
  }

  public function destroy():Void
  {
    for (prop in props) prop.sprite.destroy();
    props.resize(0);
    clip.put();
  }
}
#end
