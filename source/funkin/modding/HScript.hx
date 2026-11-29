package funkin.modding;

import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxObject;
import flixel.FlxState;
import flixel.input.keyboard.FlxKey;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import flixel.util.FlxTimer;
import funkin.audio.AudioEngine;
import funkin.audio.FunkinSound;
import funkin.graphics.FunkinSprite;
import funkin.play.PlayState;
import funkin.play.character.BaseCharacter;
import funkin.play.stage.Stage;

using StringTools;

typedef HScriptAnimation =
{
  var name:String;
  var prefix:String;
  @:optional var fps:Float;
  @:optional var loop:Bool;
  @:optional var indices:Array<Int>;
  @:optional var offsets:Array<Float>;
}

class HScript
{
  public static function game():Null<PlayState>
  {
    return PlayState.instance;
  }

  public static function state():FlxState
  {
    return FlxG.state;
  }

  public static function inGame():Bool
  {
    return PlayState.instance != null && FlxG.state == PlayState.instance;
  }

  public static function stage():Null<Stage>
  {
    return PlayState.instance?.currentStage;
  }

  public static function bf():Null<BaseCharacter>
  {
    return stage()?.getBoyfriend();
  }

  public static function dad():Null<BaseCharacter>
  {
    return stage()?.getDad();
  }

  public static function gf():Null<BaseCharacter>
  {
    return stage()?.getGirlfriend();
  }

  public static function camGame():FlxCamera
  {
    final play:Null<PlayState> = PlayState.instance;
    return play != null ? play.camGame : FlxG.camera;
  }

  public static function camHUD():FlxCamera
  {
    final play:Null<PlayState> = PlayState.instance;
    return play != null ? play.camHUD : FlxG.camera;
  }

  public static function songPosition():Float
  {
    return Conductor.instance.songPosition;
  }

  public static function curBeat():Int
  {
    return Conductor.instance.currentBeat;
  }

  public static function curStep():Int
  {
    return Conductor.instance.currentStep;
  }

  public static function bpm():Float
  {
    return Conductor.instance.bpm;
  }

  public static function sprite(x:Float = 0, y:Float = 0, ?image:String):FunkinSprite
  {
    if (image == null || image.length == 0) return new FunkinSprite(x, y);
    final key:String = funkin.Paths.imageExists(image) ? image : 'images/$image';
    final result:FunkinSprite = new FunkinSprite(x, y);
    try
    {
      result.loadAnyAtlas(key);
    }
    catch (e:Dynamic)
    {
      return FunkinSprite.create(x, y, image);
    }
    return result;
  }

  public static function animated(x:Float, y:Float, atlas:String, ?animations:Array<HScriptAnimation>, ?play:String):FunkinSprite
  {
    final result:FunkinSprite = new FunkinSprite(x, y);
    result.loadAnyAtlas(atlas);
    if (animations != null)
    {
      for (animation in animations)
        addAnimation(result, animation);
    }
    if (play != null) result.animation.play(play);
    else if (animations != null && animations.length > 0) result.animation.play(animations[0].name);
    return result;
  }

  public static function addAnimation(target:FunkinSprite, animation:HScriptAnimation):Void
  {
    final fps:Float = animation.fps ?? 24;
    final loop:Bool = animation.loop ?? false;
    if (animation.indices != null && animation.indices.length > 0) target.animation.addByIndices(animation.name, animation.prefix, animation.indices, '', fps, loop);
    else
      target.animation.addByPrefix(animation.name, animation.prefix, fps, loop);
  }

  public static function rect(x:Float, y:Float, width:Int, height:Int, color:Int = 0xFFFFFFFF):FunkinSprite
  {
    return new FunkinSprite(x, y).makeSolidColor(width, height, color);
  }

  public static function text(x:Float, y:Float, content:String, size:Int = 24, width:Float = 0, ?font:String):FlxText
  {
    final result:FlxText = new FlxText(x, y, width, content, size);
    if (font != null)
    {
      final path:String = funkin.Paths.font(font);
      result.font = path;
    }
    return result;
  }

  public static function add(object:FlxBasic, ?zIndex:Int):FlxBasic
  {
    final currentStage:Null<Stage> = stage();
    if (zIndex != null && currentStage != null && inGame() && Std.isOfType(object, flixel.FlxSprite))
    {
      final spriteObject:flixel.FlxSprite = cast object;
      if (Std.isOfType(object, FunkinSprite)) cast(object, FunkinSprite).zIndex = zIndex;
      currentStage.add(spriteObject);
      currentStage.refresh();
      return object;
    }
    return FlxG.state.add(object);
  }

  public static function remove(object:FlxBasic, destroy:Bool = false):Void
  {
    final currentStage:Null<Stage> = stage();
    if (currentStage != null && Std.isOfType(object, flixel.FlxSprite) && currentStage.members.contains(cast object)) currentStage.remove(cast object, true);
    else
      FlxG.state.remove(object, true);
    if (destroy) object.destroy();
  }

  public static function center(object:FlxObject, axis:String = 'xy'):FlxObject
  {
    switch (axis.toLowerCase())
    {
      case 'x':
        object.screenCenter(X);
      case 'y':
        object.screenCenter(Y);
      default:
        object.screenCenter(XY);
    }
    return object;
  }

  public static function ease(name:String):Float->Float
  {
    if (name == null || name.length == 0) return FlxEase.linear;
    final value:Dynamic = Reflect.field(FlxEase, name);
    if (value != null && Reflect.isFunction(value)) return value;
    final lower:String = name.toLowerCase();
    for (field in Type.getClassFields(FlxEase))
    {
      if (field.toLowerCase() == lower)
      {
        final found:Dynamic = Reflect.field(FlxEase, field);
        if (found != null && Reflect.isFunction(found)) return found;
      }
    }
    return FlxEase.linear;
  }

  public static function tween(target:Dynamic, values:Dynamic, duration:Float, ?easeName:String, ?onComplete:Void->Void, delay:Float = 0):FlxTween
  {
    return FlxTween.tween(target, values, duration,
      {
        ease: ease(easeName ?? 'linear'),
        startDelay: delay,
        onComplete: (_) -> if (onComplete != null) onComplete()
      });
  }

  public static function tweenColor(target:flixel.FlxSprite, duration:Float, from:Int, to:Int, ?easeName:String, ?onComplete:Void->Void):FlxTween
  {
    return FlxTween.color(target, duration, from, to,
      {
        ease: ease(easeName ?? 'linear'),
        onComplete: (_) -> if (onComplete != null) onComplete()
      });
  }

  public static function cancelTweens(target:Dynamic):Void
  {
    FlxTween.cancelTweensOf(target);
  }

  public static function wait(seconds:Float, callback:Void->Void):FlxTimer
  {
    return new FlxTimer().start(seconds, (_) -> callback());
  }

  public static function every(seconds:Float, callback:Int->Void, loops:Int = 0):FlxTimer
  {
    return new FlxTimer().start(seconds, (timer:FlxTimer) -> callback(timer.elapsedLoops), loops);
  }

  public static function sound(key:String, volume:Float = 1.0):Null<FunkinSound>
  {
    return AudioEngine.play(key, {volume: volume});
  }

  public static function music(key:String, volume:Float = 1.0, loop:Bool = true):Bool
  {
    return AudioEngine.playMusic(key, {volume: volume, loop: loop, restart: true});
  }

  public static function shake(intensity:Float = 0.01, duration:Float = 0.2, ?camera:FlxCamera):Void
  {
    (camera ?? camGame()).shake(intensity, duration);
  }

  public static function flash(color:Int = 0xFFFFFFFF, duration:Float = 0.5, ?camera:FlxCamera):Void
  {
    (camera ?? camGame()).flash(color, duration, null, true);
  }

  public static function fade(color:Int = 0xFF000000, duration:Float = 0.5, fadeIn:Bool = false, ?camera:FlxCamera):Void
  {
    (camera ?? camGame()).fade(color, duration, fadeIn, null, true);
  }

  public static function zoom(value:Float, duration:Float = 0, ?easeName:String, ?camera:FlxCamera):Void
  {
    final target:FlxCamera = camera ?? camGame();
    final play:Null<PlayState> = PlayState.instance;
    if (play != null && target == play.camGame)
    {
      if (duration <= 0) play.currentCameraZoom = value;
      else
        tween(play, {currentCameraZoom: value}, duration, easeName);
      return;
    }
    if (duration <= 0) target.zoom = value;
    else
      tween(target, {zoom: value}, duration, easeName);
  }

  public static function color(value:String):Int
  {
    final parsed:Null<FlxColor> = FlxColor.fromString(value);
    return parsed == null ? FlxColor.WHITE : parsed;
  }

  public static function rgb(red:Int, green:Int, blue:Int, alpha:Int = 255):Int
  {
    return FlxColor.fromRGB(red, green, blue, alpha);
  }

  public static function random(min:Float = 0, max:Float = 1):Float
  {
    return FlxG.random.float(min, max);
  }

  public static function randomInt(min:Int, max:Int):Int
  {
    return FlxG.random.int(min, max);
  }

  public static function chance(percent:Float = 50):Bool
  {
    return FlxG.random.bool(percent);
  }

  public static function pick(items:Array<Dynamic>):Dynamic
  {
    if (items == null || items.length == 0) return null;
    return items[FlxG.random.int(0, items.length - 1)];
  }

  public static function lerp(from:Float, to:Float, ratio:Float):Float
  {
    return from + (to - from) * ratio;
  }

  public static function clamp(value:Float, min:Float, max:Float):Float
  {
    return value < min ? min : (value > max ? max : value);
  }

  public static function keyPressed(key:String):Bool
  {
    return FlxG.keys.checkStatus(FlxKey.fromString(key.toUpperCase()), PRESSED);
  }

  public static function keyJustPressed(key:String):Bool
  {
    return FlxG.keys.checkStatus(FlxKey.fromString(key.toUpperCase()), JUST_PRESSED);
  }

  public static function keyJustReleased(key:String):Bool
  {
    return FlxG.keys.checkStatus(FlxKey.fromString(key.toUpperCase()), JUST_RELEASED);
  }

  public static function readText(key:String):Null<String>
  {
    return funkin.Paths.getText(key);
  }

  public static function readJson(key:String):Dynamic
  {
    return funkin.Paths.getJson(key.endsWith('.json') ? key.substr(0, key.length - 5) : key);
  }

  public static function exists(key:String):Bool
  {
    return funkin.Paths.exists(key);
  }

  public static function print(value:Dynamic):Void
  {
    lime.utils.Log.info(Std.string(value));
  }

  public static function setVar(name:String, value:Dynamic):Void
  {
    MultiSlice.setGlobal(name, value);
  }

  public static function getVar(name:String, ?fallback:Dynamic):Dynamic
  {
    return MultiSlice.getGlobal(name, fallback);
  }
}
