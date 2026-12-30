package funkin.util.debug;

import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.group.FlxSpriteGroup;

typedef SceneEntry =
{
  var name:String;
  var sprite:FlxSprite;
  var area:Float;
}

class SceneReport
{
  public static function cameraName(camera:FlxCamera):String
  {
    final game:Null<funkin.play.PlayState> = funkin.play.PlayState.instance;
    if (game != null)
    {
      if (camera == game.camGame) return 'camGame';
      if (camera == game.camHUD) return 'camHUD';
      if (camera == game.camCutscene) return 'camOther';
    }
    return 'camera' + FlxG.cameras.list.indexOf(camera);
  }

  public static function cameras():String
  {
    final lines:Array<String> = [];
    for (camera in FlxG.cameras.list)
    {
      final bg:flixel.util.FlxColor = camera.bgColor;
      lines.push('${cameraName(camera)}: visible=${camera.visible} alpha=${round(camera.alpha)} zoom=${round(camera.zoom)} scroll=${round(camera.scroll.x)},${round(camera.scroll.y)}'
        + ' angle=${round(camera.angle)} bg=${bg.toHexString(true, false)} filters=${camera.filters?.length ?? 0}');
    }
    return lines.join('\n');
  }

  public static function objects(?cameraFilter:String, limit:Int = 15):String
  {
    final names:Map<FlxSprite, String> = spriteNames();
    final entries:Array<SceneEntry> = [];
    collect(FlxG.state, names, entries, cameraFilter == null ? null : cameraFilter.toLowerCase());
    entries.sort((a, b) -> a.area > b.area ? -1 : (a.area < b.area ? 1 : 0));
    final lines:Array<String> = ['${entries.length} visible sprites, largest first:'];
    for (entry in entries.slice(0, limit))
    {
      final sprite:FlxSprite = entry.sprite;
      final cameraNames:String = [for (camera in sprite.getCameras()) cameraName(camera)].join('+');
      lines.push('  ${entry.name} [$cameraNames] pos=${round(sprite.x)},${round(sprite.y)} size=${round(sprite.width)}x${round(sprite.height)} alpha=${round(sprite.alpha)}'
        + ' blend=${sprite.blend == null ? 'normal' : Std.string(sprite.blend)} color=${sprite.color.toHexString(false, false)} scroll=${round(sprite.scrollFactor.x)},${round(sprite.scrollFactor.y)}'
        + ' graphic=${sprite.graphic?.key ?? 'none'}');
    }
    return lines.join('\n');
  }

  static function collect(basic:Null<FlxBasic>, names:Map<FlxSprite, String>, entries:Array<SceneEntry>, cameraFilter:Null<String>):Void
  {
    if (basic == null || !basic.exists || !basic.visible) return;
    if (basic is FlxSpriteGroup)
    {
      final group:FlxSpriteGroup = cast basic;
      for (member in group.members)
        collect(member, names, entries, cameraFilter);
      return;
    }
    if (basic is FlxTypedGroup)
    {
      final group:FlxTypedGroup<FlxBasic> = cast basic;
      for (member in group.members)
        collect(member, names, entries, cameraFilter);
      return;
    }
    if (!(basic is FlxSprite)) return;
    final sprite:FlxSprite = cast basic;
    if (sprite.alpha <= 0) return;
    if (cameraFilter != null)
    {
      var matches:Bool = false;
      for (camera in sprite.getCameras())
        if (cameraName(camera).toLowerCase().indexOf(cameraFilter) >= 0) matches = true;
      if (!matches) return;
    }
    entries.push({name: names.get(sprite) ?? Type.getClassName(Type.getClass(sprite)).split('.').pop(), sprite: sprite, area: Math.abs(sprite.width * sprite.height)});
  }

  static function spriteNames():Map<FlxSprite, String>
  {
    final result:Map<FlxSprite, String> = [];
    final game:Null<funkin.play.PlayState> = funkin.play.PlayState.instance;
    if (game == null) return result;
    #if FEATURE_LUA
    final manager:Null<funkin.modding.lua.LuaScriptManager> = game.luaScripts;
    if (manager != null) for (tag => sprite in manager.sprites)
      result.set(sprite, 'lua:' + tag);
    #end
    if (game.currentStage != null)
    {
      if (game.currentStage.getBoyfriend() != null) result.set(game.currentStage.getBoyfriend(), 'boyfriend');
      if (game.currentStage.getDad() != null) result.set(game.currentStage.getDad(), 'dad');
      if (game.currentStage.getGirlfriend() != null) result.set(game.currentStage.getGirlfriend(), 'gf');
    }
    return result;
  }

  static inline function round(value:Float):Float
  {
    return Math.round(value * 100) / 100;
  }
}
