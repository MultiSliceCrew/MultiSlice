package funkin.modding.lua;

#if FEATURE_LUA
import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.text.FlxText;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import flixel.util.FlxTimer;
import funkin.audio.FunkinSound;
import funkin.graphics.FunkinSprite;
import funkin.modding.psych.PsychClass;
import funkin.modding.psych.PsychFiles;
import funkin.play.PlayState;
import funkin.play.character.BaseCharacter;

using StringTools;

typedef PsychTweenSettings =
{
  var ?ease:Dynamic;
  var ?type:String;
  var ?startDelay:Float;
  var ?loopDelay:Float;
  var ?onStart:Void->Void;
  var ?onUpdate:Void->Void;
  var ?onComplete:Void->Void;
}

@:access(funkin.modding.lua.LuaFunctions)
@:access(funkin.modding.lua.PsychLuaFunctions)
@:access(funkin.modding.lua.PsychExtraFunctions)
@:access(funkin.play.PlayState)
class PsychApi
{
  static final MAX_INT:Int = 2147483647;

  static inline function str(value:Dynamic, fallback:String = ''):String
  {
    return value == null ? fallback : Std.string(value);
  }

  static function strings(value:Dynamic):Null<Array<String>>
  {
    return Std.isOfType(value, Array) ? [for (item in (value : Array<Dynamic>)) str(item)] : null;
  }

  static function list(value:Dynamic):Null<Array<Dynamic>>
  {
    return Std.isOfType(value, Array) ? value : null;
  }

  static function spriteTag(value:Dynamic):String
  {
    return str(value).replace('.', '');
  }

  static function isMissing(object:Dynamic):Bool
  {
    return object == null;
  }

  public static function register(script:LuaScript, manager:LuaScriptManager):Void
  {
    registerVariables(script, manager);
    registerSprites(script, manager);
    registerTexts(script, manager);
    registerTweens(script, manager);
    registerSounds(script, manager);
    registerScripts(script, manager);
    registerFiles(script, manager);
    registerScenes(script, manager);
  }

  static function classOf(script:LuaScript, manager:LuaScriptManager, name:String):Null<PsychClass>
  {
    return script.isPsych ? PsychClasses.of(manager, script.ownerMod).find(name) : null;
  }

  static function registerVariables(script:LuaScript, manager:LuaScriptManager):Void
  {
    script.addCallback('setVar', function(args:Array<Dynamic>):Dynamic
    {
      final value:Dynamic = PsychLuaFunctions.resolveInstances(manager, args[1]);
      MultiSlice.setGlobal('lua:${str(args[0])}', value);
      return args[1];
    });
    script.addCallback('getVar', args -> manager.variable(str(args[0])) ?? args[1]);
    script.addCallback('getProperty', args -> LuaFunctions.getPath(manager, str(args[0])));
    script.addCallback('setProperty', function(args:Array<Dynamic>):Dynamic
    {
      LuaFunctions.setPath(manager, str(args[0]), PsychLuaFunctions.resolveInstances(manager, args[1]));
      return args[1];
    });
    script.addCallback('getPropertyFromClass', function(args:Array<Dynamic>):Dynamic
    {
      final emulated:Dynamic = PsychLuaFunctions.emulatedClassProperty(manager, str(args[0]), str(args[1]));
      if (emulated != PsychLuaFunctions.NOT_FOUND) return emulated;
      final psychClass:Null<PsychClass> = classOf(script, manager, str(args[0]));
      if (psychClass != null) return LuaFunctions.getChain(psychClass, str(args[1]));
      final cls:Null<Class<Dynamic>> = LuaFunctions.resolveClass(str(args[0]));
      if (cls != null) return LuaFunctions.getChain(cls, str(args[1]));
      script.reportError('getPropertyFromClass: Class ${args[0]} not found');
      return null;
    });
    script.addCallback('setPropertyFromClass', function(args:Array<Dynamic>):Dynamic
    {
      final value:Dynamic = PsychLuaFunctions.resolveInstances(manager, args[2]);
      if (PsychLuaFunctions.setEmulatedClassProperty(manager, str(args[0]), str(args[1]), value)) return args[2];
      final psychClass:Null<PsychClass> = classOf(script, manager, str(args[0]));
      if (psychClass != null)
      {
        LuaFunctions.setChain(psychClass, str(args[1]), value);
        return args[2];
      }
      final cls:Null<Class<Dynamic>> = LuaFunctions.resolveClass(str(args[0]));
      if (cls == null)
      {
        script.reportError('setPropertyFromClass: Class ${args[0]} not found');
        return null;
      }
      LuaFunctions.setChain(cls, str(args[1]), value);
      return args[2];
    });
    script.addCallback('callMethod', function(args:Array<Dynamic>):Dynamic
    {
      final path:String = str(args[0]);
      final dot:Int = path.lastIndexOf('.');
      final callArgs:Dynamic = PsychLuaFunctions.resolveInstances(manager, args[1]);
      if (dot >= 0) return LuaFunctions.invoke(LuaFunctions.getPath(manager, path.substr(0, dot)), path.substr(dot + 1), callArgs);
      final stored:Dynamic = manager.variable(path);
      if (Reflect.isFunction(stored)) return Reflect.callMethod(null, stored, list(callArgs) ?? []);
      if (!LuaFunctions.gameHasField(manager.game, path))
      {
        final method:Dynamic = PsychGameMethods.find(manager, path);
        if (method != null) return Reflect.callMethod(null, method, list(callArgs) ?? []);
      }
      return LuaFunctions.invoke(manager.game, path, callArgs);
    });
    script.addCallback('createInstance', function(args:Array<Dynamic>):Dynamic
    {
      final name:String = spriteTag(str(args[0]).trim());
      if (manager.variable(name) != null)
      {
        script.reportError('createInstance: Variable $name is already being used and cannot be replaced!');
        return false;
      }
      final className:String = str(args[1]);
      final callArgs:Array<Dynamic> = list(PsychLuaFunctions.resolveInstances(manager, args[2])) ?? [];
      final emulated:Null<PsychClass> = PsychClasses.of(manager, script.ownerMod).find(className);
      if (emulated != null && emulated.canCreate())
      {
        MultiSlice.setGlobal('lua:$name', emulated.create(callArgs));
        return true;
      }
      final cls:Null<Class<Dynamic>> = LuaFunctions.resolveClass(className);
      if (cls == null)
      {
        script.reportError('createInstance: Class $className not found');
        return false;
      }
      try
      {
        final instance:Dynamic = cls == BaseCharacter ? PsychLuaFunctions.psychCharacter(LuaFunctions.toFloat(callArgs[0]), LuaFunctions.toFloat(callArgs[1]),
          str(callArgs[2], 'bf'), callArgs[3] == true) : Type.createInstance(cls, callArgs);
        if (instance == null) return false;
        MultiSlice.setGlobal('lua:$name', instance);
        return true;
      }
      catch (e:Dynamic)
      {
        script.reportError('createInstance: Failed to create $name, arguments are possibly wrong. $e');
        return false;
      }
    });
    script.addCallback('addInstance', function(args:Array<Dynamic>):Dynamic
    {
      final object:Dynamic = manager.variable(str(args[0])) ?? LuaFunctions.getPath(manager, str(args[0]));
      if (!Std.isOfType(object, FlxBasic))
      {
        script.reportError("addInstance: Can't add what doesn't exist~ (" + str(args[0]) + ')');
        return false;
      }
      addObject(manager, object, args[1] == true);
      return true;
    });
  }

  static function addObject(manager:LuaScriptManager, object:FlxBasic, inFront:Bool):Void
  {
    final gameOver:Null<funkin.play.GameOverSubState> = funkin.play.GameOverSubState.instance;
    if (gameOver != null && gameOver.exists)
    {
      if (inFront) gameOver.add(object);
      else
        gameOver.insert(0, object);
      return;
    }
    if (Std.isOfType(object, FlxSprite)) LuaFunctions.addToGame(manager.game, cast object, inFront);
    else
      manager.addInFront(object);
  }

  static function basePath(key:String):String
  {
    final path:String = funkin.assets.Paths.image(key, false).toString();
    return path.endsWith('.png') ? path.substr(0, path.length - 4) : path;
  }

  static function atlasKind(key:String, wanted:String):String
  {
    final type:String = wanted.toLowerCase().replace(' ', '');
    switch (type)
    {
      case 'aseprite' | 'ase' | 'json' | 'jsoni8':
        return 'aseprite';
      case 'packer' | 'packeratlas' | 'pac':
        return 'packer';
      case 'sparrow' | 'sparrowatlas' | 'sparrowv2':
        return 'sparrow';
      default:
    }
    final base:String = basePath(key);
    if (openfl.utils.Assets.exists('$base.xml')) return 'sparrow';
    if (openfl.utils.Assets.exists('$base.json')) return 'aseprite';
    if (openfl.utils.Assets.exists('$base.txt')) return 'packer';
    if (openfl.utils.Assets.exists('$base/Animation.json')) return 'animate';
    return 'sparrow';
  }

  static inline function loadFrames(script:LuaScript, manager:LuaScriptManager, sprite:FlxSprite, image:String, type:String):Bool
  {
    return loadFramesOf(script.ownerMod, message -> script.reportError(message), manager, sprite, image, type);
  }

  static function mergeFrames(owner:Null<String>, report:String->Void, manager:LuaScriptManager, images:Array<Dynamic>):Null<FlxAtlasFrames>
  {
    var frames:Null<FlxAtlasFrames> = null;
    for (image in images)
    {
      final loader:FunkinSprite = new FunkinSprite();
      if (!loadFramesOf(owner, report, manager, loader, str(image).trim(), 'auto')) continue;
      final loaded:Null<FlxAtlasFrames> = Std.downcast(loader.frames, FlxAtlasFrames);
      if (loaded == null) continue;
      if (frames == null) frames = new FlxAtlasFrames(loaded.parent);
      for (frame in loaded.frames) frames.pushFrame(frame);
    }
    return frames;
  }

  static function loadFramesOf(owner:Null<String>, report:String->Void, manager:LuaScriptManager, sprite:FlxSprite, image:String, type:String):Bool
  {
    final key:String = funkin.modding.psych.PsychImages.key(image, owner);
    final cached:Null<FlxAtlasFrames> = manager.atlasCache.get(key);
    if (cached != null && cached.parent != null && cached.parent.bitmap != null)
    {
      sprite.frames = cached;
      return true;
    }
    final funkinSprite:Null<FunkinSprite> = Std.downcast(sprite, FunkinSprite);
    try
    {
      switch (atlasKind(key, type))
      {
        case 'aseprite':
          final base:String = basePath(key);
          sprite.frames = FlxAtlasFrames.fromAseprite(funkin.assets.Assets.getFlxGraphic(funkin.assets.Paths.image(key)), openfl.utils.Assets.getText('$base.json'));
        case 'packer':
          final base:String = basePath(key);
          sprite.frames = FlxAtlasFrames.fromSpriteSheetPacker(funkin.assets.Assets.getFlxGraphic(funkin.assets.Paths.image(key)), openfl.utils.Assets.getText('$base.txt'));
        case 'animate':
          if (funkinSprite == null) return false;
          funkinSprite.loadTextureAtlas(key);
          return true;
        default:
          final loader:FunkinSprite = funkinSprite ?? new FunkinSprite();
          loader.loadSparrow(key);
          if (funkinSprite == null) sprite.frames = loader.frames;
      }
    }
    catch (e:Dynamic)
    {
      report('Could not load the frames of $image: $e');
      return false;
    }
    final loaded:Null<FlxAtlasFrames> = Std.downcast(sprite.frames, FlxAtlasFrames);
    if (loaded == null || loaded.parent == null) return false;
    loaded.parent.destroyOnNoUse = false;
    manager.atlasCache.set(key, loaded);
    return true;
  }

  static function playAnimation(manager:LuaScriptManager, tag:String, anim:String, force:Bool, reversed:Bool, frame:Int):Bool
  {
    final target:Dynamic = LuaFunctions.getPath(manager, tag);
    if (Std.isOfType(target, funkin.play.stage.Bopper))
    {
      final bopper:funkin.play.stage.Bopper = cast target;
      bopper.playAnimation(anim, force, false, reversed);
      if (frame > 0 && bopper.animation.curAnim != null) bopper.animation.curAnim.curFrame = frame;
      return true;
    }
    if (!Std.isOfType(target, FlxSprite)) return false;
    final sprite:FlxSprite = target;
    sprite.animation.playIfExists(anim, force, reversed, frame);
    final offset:Null<Array<Float>> = manager.animOffsets.get(tag)?.get(anim);
    if (offset != null) sprite.offset.set(offset[0], offset[1]);
    return true;
  }

  static function groupOf(manager:LuaScriptManager, name:Dynamic):Dynamic
  {
    return name == null || str(name) == '' ? null : LuaFunctions.getPath(manager, str(name));
  }

  static function groupMembers(group:Dynamic):Null<Array<Dynamic>>
  {
    if (group == null) return null;
    if (Std.isOfType(group, Array)) return group;
    final members:Dynamic = Reflect.getProperty(group, 'members');
    return Std.isOfType(members, Array) ? members : null;
  }

  static function registerSprites(script:LuaScript, manager:LuaScriptManager):Void
  {
    final game:PlayState = manager.game;
    script.addCallback('makeLuaSprite', function(args:Array<Dynamic>):Dynamic
    {
      final tag:String = spriteTag(args[0]);
      final sprite:FunkinSprite = new FunkinSprite(LuaFunctions.toFloat(args[2]), LuaFunctions.toFloat(args[3]));
      final image:String = str(args[1]);
      if (image != '')
      {
        sprite.loadTexture(funkin.modding.psych.PsychImages.key(image, script.ownerMod));
        if (sprite.graphic == null || sprite.frames == null) sprite.makeGraphic(1, 1, FlxColor.TRANSPARENT);
      }
      else
        sprite.makeGraphic(1, 1, FlxColor.WHITE);
      manager.animOffsets.remove(tag);
      LuaFunctions.replaceSprite(manager, tag, sprite);
      return true;
    });
    script.addCallback('makeAnimatedLuaSprite', function(args:Array<Dynamic>):Dynamic
    {
      final tag:String = spriteTag(args[0]);
      final image:String = str(args[1]);
      final sprite:FunkinSprite = new FunkinSprite(LuaFunctions.toFloat(args[2]), LuaFunctions.toFloat(args[3]));
      if (image != '') loadFrames(script, manager, sprite, image, str(args[4], 'auto'));
      final splashLike:Bool = image.toLowerCase().indexOf('splash') != -1;
      if (splashLike) LuaFunctions.splashFallbacks.set(sprite, true);
      if (sprite.frames == null || sprite.graphic == null)
      {
        final splash:Null<FlxAtlasFrames> = splashLike ? funkin.modding.psych.PsychSplash.atlas('noteSplashes') : null;
        if (splash != null) sprite.frames = splash;
        else
          sprite.makeGraphic(1, 1, FlxColor.TRANSPARENT);
      }
      manager.animOffsets.remove(tag);
      LuaFunctions.replaceSprite(manager, tag, sprite);
      return true;
    });
    script.addCallback('loadFrames', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<FlxSprite> = LuaFunctions.getObject(manager, str(args[0]));
      if (sprite == null || str(args[1]) == '') return false;
      return loadFrames(script, manager, sprite, str(args[1]), str(args[2], 'auto'));
    });
    script.addCallback('makeGraphic', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<FlxSprite> = LuaFunctions.getObject(manager, str(args[0]));
      if (sprite == null) return false;
      sprite.makeGraphic(Std.int(Math.max(1, LuaFunctions.toFloat(args[1], 256))), Std.int(Math.max(1, LuaFunctions.toFloat(args[2], 256))),
        LuaFunctions.parseColor(args[3] ?? 'FFFFFF', FlxColor.WHITE));
      return true;
    });
    script.addCallback('playAnim', function(args:Array<Dynamic>):Dynamic
    {
      return playAnimation(manager, str(args[0]), str(args[1]), args[2] == true, args[3] == true, Std.int(LuaFunctions.toFloat(args[4], 0)));
    });
    script.addCallback('objectPlayAnimation', function(args:Array<Dynamic>):Dynamic
    {
      return playAnimation(manager, str(args[0]), str(args[1]), args[2] == true, false, Std.int(LuaFunctions.toFloat(args[3], 0)));
    });
    script.addCallback('addOffset', function(args:Array<Dynamic>):Dynamic
    {
      final tag:String = str(args[0]);
      final x:Float = LuaFunctions.toFloat(args[2]);
      final y:Float = LuaFunctions.toFloat(args[3]);
      final target:Dynamic = LuaFunctions.getPath(manager, tag);
      if (Std.isOfType(target, funkin.play.stage.Bopper))
      {
        (cast target : funkin.play.stage.Bopper).setAnimationOffsets(str(args[1]), x, y);
        return true;
      }
      if (!Std.isOfType(target, FlxSprite)) return false;
      var offsets:Null<Map<String, Array<Float>>> = manager.animOffsets.get(tag);
      if (offsets == null)
      {
        offsets = [];
        manager.animOffsets.set(tag, offsets);
      }
      offsets.set(str(args[1]), [x, y]);
      return true;
    });
    script.addCallback('addLuaSprite', function(args:Array<Dynamic>):Dynamic
    {
      final object:Dynamic = manager.variable(str(args[0]));
      if (!Std.isOfType(object, FlxSprite)) return false;
      addObject(manager, object, args[1] == true);
      return true;
    });
    script.addCallback('removeLuaSprite', function(args:Array<Dynamic>):Dynamic
    {
      final tag:String = str(args[0]);
      final object:Dynamic = manager.variable(tag);
      if (!Std.isOfType(object, FlxSprite)) return false;
      final sprite:FlxSprite = object;
      final group:Dynamic = groupOf(manager, args[2]);
      if (Std.isOfType(group, FlxTypedGroup)) (cast group : FlxTypedGroup<FlxBasic>).remove(sprite, true);
      else
        LuaFunctions.removeFromGame(game, sprite);
      funkin.play.GameOverSubState.instance?.remove(sprite, true);
      PsychExtraFunctions.PsychCustomSubstate.instance?.remove(sprite, true);
      if (args[1] != false)
      {
        manager.removeVariable(tag);
        manager.animOffsets.remove(tag);
        LuaFunctions.splashFallbacks.remove(sprite);
        sprite.destroy();
      }
      return true;
    });
    script.addCallback('luaSpriteExists', function(args:Array<Dynamic>):Dynamic
    {
      final object:Dynamic = manager.variable(str(args[0]));
      return Std.isOfType(object, FlxSprite) && !Std.isOfType(object, FlxText);
    });
    script.addCallback('setObjectCamera', function(args:Array<Dynamic>):Dynamic
    {
      final object:Null<FlxBasic> = LuaFunctions.getBasic(manager, str(args[0]));
      if (object == null)
      {
        script.reportError('setObjectCamera: Object ${args[0]} doesn\'t exist!');
        return false;
      }
      final camera:FlxCamera = manager.getCamera(str(args[1], 'game'));
      final stage = game.currentStage;
      if (camera != game.camGame && stage != null && Std.isOfType(object, FlxSprite) && stage.members.contains(cast object))
      {
        stage.remove(cast object, true);
        manager.addBehind(object);
      }
      object.cameras = [camera];
      return true;
    });
    final baseOrder:Null<Array<Dynamic>->Dynamic> = script.getCallback('getObjectOrder');
    script.addCallback('getObjectOrder', function(args:Array<Dynamic>):Dynamic
    {
      final members:Null<Array<Dynamic>> = groupMembers(groupOf(manager, args[1]));
      if (members == null) return baseOrder == null ? -1 : baseOrder(args);
      final object:Null<FlxBasic> = LuaFunctions.getBasic(manager, str(args[0]));
      return object == null ? -1 : members.indexOf(object);
    });
    final baseSetOrder:Null<Array<Dynamic>->Dynamic> = script.getCallback('setObjectOrder');
    script.addCallback('setObjectOrder', function(args:Array<Dynamic>):Dynamic
    {
      final group:Dynamic = groupOf(manager, args[2]);
      if (!Std.isOfType(group, FlxTypedGroup)) return baseSetOrder == null ? false : baseSetOrder(args);
      final object:Null<FlxBasic> = LuaFunctions.getBasic(manager, str(args[0]));
      if (object == null) return false;
      final target:FlxTypedGroup<FlxBasic> = cast group;
      target.remove(object, true);
      target.insert(Std.int(LuaFunctions.toFloat(args[1])), object);
      return true;
    });
    script.addCallback('loadMultipleFrames', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<FlxSprite> = LuaFunctions.getObject(manager, str(args[0]));
      final images:Null<Array<Dynamic>> = list(args[1]);
      if (sprite == null || images == null || images.length == 0) return false;
      final frames:Null<FlxAtlasFrames> = mergeFrames(script.ownerMod, message -> script.reportError(message), manager, images);
      if (frames == null) return false;
      sprite.frames = frames;
      return true;
    });
    script.addCallback('loadAnimateAtlas', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<FlxSprite> = LuaFunctions.getObject(manager, str(args[0]));
      return Std.isOfType(sprite, FunkinSprite) && PsychExtraFunctions.loadAtlas(cast sprite, str(args[1]));
    });
    script.addCallback('setRatingPercent', function(args:Array<Dynamic>):Dynamic
    {
      PsychLuaFunctions.setRating(manager, 'ratingPercent', LuaFunctions.toFloat(args[0], 0));
      return null;
    });
  }

  static function registerTexts(script:LuaScript, manager:LuaScriptManager):Void
  {
    final game:PlayState = manager.game;
    script.addCallback('makeLuaText', function(args:Array<Dynamic>):Dynamic
    {
      final tag:String = spriteTag(args[0]);
      final existing:Null<FlxText> = manager.texts.get(tag);
      if (existing != null)
      {
        LuaFunctions.removeFromGame(game, existing);
        existing.destroy();
      }
      final text:FlxText = new FlxText(LuaFunctions.toFloat(args[3]), LuaFunctions.toFloat(args[4]), LuaFunctions.toFloat(args[2]), str(args[1]), 16);
      text.setFormat(funkin.assets.Paths.font('ui/fonts/VCR OSD Mono'), 16, FlxColor.WHITE, script.isPsych ? CENTER : LEFT, OUTLINE, FlxColor.BLACK);
      if (script.isPsych) text.borderSize = 2;
      text.cameras = [game.camHUD];
      text.scrollFactor.set();
      manager.texts.set(tag, text);
      return true;
    });
    script.addCallback('addLuaText', function(args:Array<Dynamic>):Dynamic
    {
      final text:Null<FlxText> = LuaFunctions.textOf(manager, args[0]);
      if (text == null) return false;
      final gameOver:Null<funkin.play.GameOverSubState> = funkin.play.GameOverSubState.instance;
      if (gameOver != null && gameOver.exists) gameOver.add(text);
      else
        manager.addInFront(text);
      return true;
    });
    script.addCallback('removeLuaText', function(args:Array<Dynamic>):Dynamic
    {
      final tag:String = str(args[0]);
      final text:Null<FlxText> = manager.texts.get(tag);
      if (text == null) return false;
      game.remove(text, true);
      funkin.play.GameOverSubState.instance?.remove(text, true);
      PsychExtraFunctions.PsychCustomSubstate.instance?.remove(text, true);
      if (args[1] != false)
      {
        manager.texts.remove(tag);
        text.destroy();
      }
      return true;
    });
    final change = (name:String, action:(FlxText, Array<Dynamic>) -> Void) ->
    {
      script.addCallback(name, function(args:Array<Dynamic>):Dynamic
      {
        final text:Null<FlxText> = LuaFunctions.textOf(manager, args[0]);
        if (text == null)
        {
          script.reportError('$name: Object ${args[0]} doesn\'t exist!');
          return false;
        }
        action(text, args);
        return true;
      });
    };
    script.addCallback('setTextString', function(args:Array<Dynamic>):Dynamic
    {
      final value:String = str(args[1]);
      final text:Null<FlxText> = LuaFunctions.textOf(manager, args[0]);
      if (text != null)
      {
        text.text = value;
        return true;
      }
      final target:Dynamic = LuaFunctions.getPath(manager, str(args[0]));
      if (!Std.isOfType(target, flixel.text.FlxBitmapText))
      {
        script.reportError('setTextString: Object ${args[0]} doesn\'t exist!');
        return false;
      }
      (cast target : flixel.text.FlxBitmapText).text = value;
      if (str(args[0]) == 'scoreTxt') game.scoreTextLocked = true;
      return true;
    });
    change('setTextSize', (text, args) -> text.size = Std.int(LuaFunctions.toFloat(args[1], 16)));
    change('setTextWidth', (text, args) -> text.fieldWidth = LuaFunctions.toFloat(args[1], text.fieldWidth));
    change('setTextHeight', (text, args) -> text.fieldHeight = LuaFunctions.toFloat(args[1], text.fieldHeight));
    change('setTextAutoSize', (text, args) -> text.autoSize = args[1] == true);
    change('setTextColor', (text, args) -> text.color = LuaFunctions.parseColor(args[1], FlxColor.WHITE));
    change('setTextItalic', (text, args) -> text.italic = args[1] == true);
    change('setTextFont', (text, args) -> text.font = fontPath(str(args[1])));
    change('setTextBorder', function(text:FlxText, args:Array<Dynamic>):Void
    {
      final size:Float = LuaFunctions.toFloat(args[1], 0);
      text.borderStyle = size <= 0 ? NONE : switch (str(args[3], 'outline').toLowerCase().trim())
      {
        case 'shadow': SHADOW;
        case 'outline_fast' | 'outlinefast' | 'fast': OUTLINE_FAST;
        case 'none': NONE;
        default: OUTLINE;
      };
      if (size > 0) text.borderSize = size;
      text.borderColor = LuaFunctions.parseColor(args[2], FlxColor.BLACK);
    });
    change('setTextAlignment', function(text:FlxText, args:Array<Dynamic>):Void
    {
      text.alignment = switch (str(args[1], 'left').trim().toLowerCase())
      {
        case 'center': CENTER;
        case 'right': RIGHT;
        case 'justify': JUSTIFY;
        default: LEFT;
      };
    });
  }

  public static function fontPath(name:String):String
  {
    for (candidate in ['assets/fonts/$name', 'assets/fonts/$name.ttf', 'assets/fonts/$name.otf'])
      if (openfl.utils.Assets.exists(candidate)) return candidate;
    final lower:String = name.toLowerCase();
    if (lower.startsWith('pixel')) return funkin.assets.Paths.font('ui/fonts/Pixel Arial 11', 'otf');
    return funkin.assets.Paths.font('ui/fonts/VCR OSD Mono');
  }

  public static function easeSettings(ease:Dynamic, onComplete:Void->Void):PsychTweenSettings
  {
    return {ease: ease, onComplete: onComplete};
  }

  static function tweenType(name:Null<String>):FlxTweenType
  {
    return switch ((name ?? '').toLowerCase().trim())
    {
      case 'backward': BACKWARD;
      case 'looping' | 'loop': LOOPING;
      case 'persist': PERSIST;
      case 'pingpong': PINGPONG;
      default: ONESHOT;
    };
  }

  static function options(settings:PsychTweenSettings, manager:LuaScriptManager, key:String):TweenOptions
  {
    final type:FlxTweenType = tweenType(settings.type);
    return {
      type: type,
      ease: LuaFunctions.getEase(settings.ease ?? 'linear'),
      startDelay: settings.startDelay ?? 0,
      loopDelay: settings.loopDelay ?? 0,
      onStart: _ -> if (settings.onStart != null) settings.onStart(),
      onUpdate: _ -> if (settings.onUpdate != null) settings.onUpdate(),
      onComplete: tween ->
      {
        if ((type == ONESHOT || type == BACKWARD) && manager.tweens.get(key) == tween) manager.tweens.remove(key);
        if (settings.onComplete != null) settings.onComplete();
      }
    };
  }

  static function moveValues(path:String, target:Dynamic, values:Dynamic):Dynamic
  {
    if (!Std.isOfType(target, BaseCharacter)) return values;
    final character:BaseCharacter = cast target;
    final shift:Null<flixel.math.FlxPoint> = path.endsWith('Group') ? character.psychGroupShift : character.psychShift;
    if (shift == null) return values;
    final result:Dynamic = Reflect.copy(values);
    if (Reflect.hasField(result, 'x')) Reflect.setField(result, 'x', LuaFunctions.toFloat(Reflect.field(result, 'x')) - shift.x);
    if (Reflect.hasField(result, 'y')) Reflect.setField(result, 'y', LuaFunctions.toFloat(Reflect.field(result, 'y')) - shift.y);
    return result;
  }

  public static function startTween(script:LuaScript, manager:LuaScriptManager, tag:Dynamic, path:String, target:Dynamic, values:Dynamic, duration:Float,
      settings:PsychTweenSettings):Null<String>
  {
    if (target == null || values == null)
    {
      script.reportError('Couldnt find object: $path');
      return null;
    }
    final key:String = LuaScriptManager.tagKey(tag, 'tween_');
    LuaFunctions.cancelTween(manager, key);
    try
    {
      final tween:FlxTween = FlxTween.tween(target, moveValues(path, target, values), duration, options(settings, manager, key));
      if (tag != null) manager.tweens.set(key, tween);
    }
    catch (e:Dynamic)
    {
      script.reportError('Could not tween $path: $e');
      return null;
    }
    return tag == null ? null : 'tween_$key';
  }

  static function registerTweens(script:LuaScript, manager:LuaScriptManager):Void
  {
    final game:PlayState = manager.game;
    final finished = (tag:Dynamic, path:String) -> () ->
    {
      if (tag != null) manager.callAll('onTweenCompleted', [str(tag), path]);
    };
    for (field in ['x', 'y', 'alpha', 'angle'])
    {
      final suffix:String = field.charAt(0).toUpperCase() + field.substr(1);
      script.addCallback('doTween$suffix', function(args:Array<Dynamic>):Dynamic
      {
        final path:String = str(args[1]);
        final values:Dynamic = {};
        Reflect.setField(values, field, LuaFunctions.toFloat(args[2]));
        return startTween(script, manager, args[0], path, LuaFunctions.getPath(manager, path), values, LuaFunctions.toFloat(args[3], 1),
          easeSettings(args[4], finished(args[0], path)));
      });
      script.addCallback('noteTween$suffix', function(args:Array<Dynamic>):Dynamic
      {
        final values:Dynamic = {};
        Reflect.setField(values, field, LuaFunctions.toFloat(args[2]));
        final index:Int = Std.int(Math.max(0, LuaFunctions.toFloat(args[1])));
        return startTween(script, manager, args[0], 'strum $index', LuaFunctions.getStrum(game, index % 8), values, LuaFunctions.toFloat(args[3], 1),
          easeSettings(args[4], () -> manager.callAll('onTweenCompleted', [str(args[0])])));
      });
    }
    script.addCallback('noteTweenDirection', function(args:Array<Dynamic>):Dynamic
    {
      return startTween(script, manager, args[0], 'strum direction', {direction: 90.0}, {direction: LuaFunctions.toFloat(args[2], 90)},
        LuaFunctions.toFloat(args[3], 1), easeSettings(args[4], () -> manager.callAll('onTweenCompleted', [str(args[0])])));
    });
    script.addCallback('doTweenZoom', function(args:Array<Dynamic>):Dynamic
    {
      final path:String = str(args[1]);
      final camera:FlxCamera = manager.getCamera(path);
      final value:Float = LuaFunctions.toFloat(args[2], 1);
      final settings:PsychTweenSettings = easeSettings(args[4], finished(args[0], path));
      final duration:Float = LuaFunctions.toFloat(args[3], 1);
      if (camera == game.camGame) return startTween(script, manager, args[0], path, game, {currentCameraZoom: value}, duration, settings);
      return startTween(script, manager, args[0], path, camera, {zoom: value}, duration, settings);
    });
    script.addCallback('doTweenColor', function(args:Array<Dynamic>):Dynamic
    {
      final path:String = str(args[1]);
      final target:Dynamic = LuaFunctions.getPath(manager, path);
      if (!Std.isOfType(target, FlxSprite))
      {
        script.reportError('doTweenColor: Couldnt find object: $path');
        return null;
      }
      final sprite:FlxSprite = target;
      final key:String = LuaScriptManager.tagKey(args[0], 'tween_');
      LuaFunctions.cancelTween(manager, key);
      var from:FlxColor = sprite.color;
      from.alphaFloat = sprite.alpha;
      final tween:FlxTween = FlxTween.color(sprite, LuaFunctions.toFloat(args[3], 1), from, LuaFunctions.parseColor(args[2], FlxColor.WHITE),
        options(easeSettings(args[4], finished(args[0], path)), manager, key));
      if (args[0] == null) return null;
      manager.tweens.set(key, tween);
      return 'tween_$key';
    });
    script.addCallback('startTween', function(args:Array<Dynamic>):Dynamic
    {
      final path:String = str(args[1]);
      final given:Dynamic = args[4];
      final tag:Dynamic = args[0];
      final named = (field:String) -> given == null || Reflect.field(given, field) == null ? null : () ->
      {
        final callback:Dynamic = Reflect.field(given, field);
        final fn:Null<LuaScript.LuaCallback> = LuaScript.LuaCallback.from(script, callback);
        if (fn != null) fn.call([str(tag), path]);
        else
          manager.callLuaOnly(str(callback), [str(tag), path]);
      };
      if (given != null) for (field in ['onStart', 'onUpdate', 'onComplete'])
      {
        final callback:Dynamic = Reflect.field(given, field);
        if (Std.isOfType(callback, LuaScript.LuaCallback)) (cast callback : LuaScript.LuaCallback).retain();
      }
      final completed:Null<Void->Void> = named('onComplete');
      return startTween(script, manager, tag, path, LuaFunctions.getPath(manager, path), args[2], LuaFunctions.toFloat(args[3], 1), {
        ease: given == null ? null : Reflect.field(given, 'ease'),
        type: given == null ? null : Reflect.field(given, 'type'),
        startDelay: given == null ? 0 : LuaFunctions.toFloat(Reflect.field(given, 'startDelay'), 0),
        loopDelay: given == null ? 0 : LuaFunctions.toFloat(Reflect.field(given, 'loopDelay'), 0),
        onStart: named('onStart'),
        onUpdate: named('onUpdate'),
        onComplete: completed ?? (script.isPsych ? null : finished(tag, path))
      });
    });
    script.addCallback('cancelTween', function(args:Array<Dynamic>):Dynamic
    {
      LuaFunctions.cancelTween(manager, LuaScriptManager.tagKey(args[0], 'tween_'));
      return null;
    });
    script.addCallback('runTimer', function(args:Array<Dynamic>):Dynamic
    {
      final key:String = LuaScriptManager.tagKey(args[0], 'timer_');
      manager.timers.get(key)?.cancel();
      final timer:FlxTimer = new FlxTimer();
      manager.timers.set(key, timer);
      timer.start(LuaFunctions.toFloat(args[1], 1), function(done:FlxTimer):Void
      {
        if (done.finished && manager.timers.get(key) == done) manager.timers.remove(key);
        manager.callAll('onTimerCompleted', [str(args[0]), done.loops, done.loopsLeft]);
      }, Std.int(LuaFunctions.toFloat(args[2], 1)));
      return 'timer_$key';
    });
    script.addCallback('cancelTimer', function(args:Array<Dynamic>):Dynamic
    {
      final key:String = LuaScriptManager.tagKey(args[0], 'timer_');
      manager.timers.get(key)?.cancel();
      manager.timers.remove(key);
      return null;
    });
  }

  static function registerSounds(script:LuaScript, manager:LuaScriptManager):Void
  {
    script.addCallback('playMusic', function(args:Array<Dynamic>):Dynamic
    {
      FunkinSound.playMusic(str(args[0]), {
        startingVolume: LuaFunctions.toFloat(args[1], 1),
        overrideExisting: true,
        restartTrack: true,
        loop: args[2] == null ? !script.isPsych : args[2] == true
      });
      return null;
    });
    script.addCallback('playSound', function(args:Array<Dynamic>):Dynamic
    {
      final volume:Float = LuaFunctions.toFloat(args[1], 1);
      final loop:Bool = args[3] == true;
      final path = funkin.assets.Paths.sound(str(args[0]));
      if (str(args[2]).length == 0)
      {
        FunkinSound.playOnce(path.toString(), volume);
        return null;
      }
      final key:String = LuaScriptManager.tagKey(args[2], 'sound_');
      PsychLuaFunctions.stopSound(manager, key);
      final sound:Null<FunkinSound> = FunkinSound.load(path.toFlxSoundAsset(), volume, loop, !loop, true, false, null, () ->
      {
        if (!loop) manager.sounds.remove(key);
        manager.callAll('onSoundFinished', [str(args[2])]);
      });
      if (sound == null) return null;
      manager.sounds.set(key, sound);
      return 'sound_$key';
    });
    script.addCallback('luaSoundExists', args -> manager.sounds.exists(LuaScriptManager.tagKey(args[0], 'sound_')));
    script.addCallback('stopSound', function(args:Array<Dynamic>):Dynamic
    {
      if (str(args[0]).length == 0) FlxG.sound.music?.stop();
      else
        PsychLuaFunctions.stopSound(manager, LuaScriptManager.tagKey(args[0], 'sound_'));
      return null;
    });
    script.addCallback('cameraFade', function(args:Array<Dynamic>):Dynamic
    {
      manager.getCamera(str(args[0], 'game')).fade(LuaFunctions.parseColor(args[1], FlxColor.BLACK), LuaFunctions.toFloat(args[2], 0.5), args[4] == true, null, args[3] == true);
      return null;
    });
    script.addCallback('getRandomInt', function(args:Array<Dynamic>):Dynamic
    {
      final excluded:Array<Int> = [for (part in numbers(args[2])) Std.int(part)];
      return FlxG.random.int(Std.int(LuaFunctions.toFloat(args[0])), args[1] == null ? MAX_INT : Std.int(LuaFunctions.toFloat(args[1])), excluded);
    });
    script.addCallback('getRandomFloat', args -> FlxG.random.float(LuaFunctions.toFloat(args[0]), LuaFunctions.toFloat(args[1], 1), numbers(args[2])));
  }

  static function numbers(value:Dynamic):Array<Float>
  {
    if (value == null) return [];
    final parts:Array<Dynamic> = Std.isOfType(value, Array) ? value : str(value).split(',');
    final result:Array<Float> = [];
    for (part in parts)
    {
      final parsed:Float = Std.parseFloat(str(part).trim());
      if (!Math.isNaN(parsed)) result.push(parsed);
    }
    return result;
  }

  static function exclusions(ownPath:String, ignoreSelf:Bool, given:Dynamic):Array<String>
  {
    final result:Array<String> = strings(given) ?? [];
    if (ignoreSelf && !result.contains(ownPath)) result.push(ownPath);
    return result;
  }

  static function registerScripts(script:LuaScript, manager:LuaScriptManager):Void
  {
    script.addCallback('callOnLuas', args -> manager.callLuaOnly(str(args[0]), list(args[1]) ?? [], args[2] == true && script.isPsych,
      exclusions(script.path, script.isPsych ? args[3] != false : args[2] != true, args[4]), list(args[5]), true));
    script.addCallback('callOnScripts', args -> manager.callScripts(str(args[0]), list(args[1]) ?? [], args[2] == true, exclusions(script.path, args[3] != false, args[4]), list(args[5])));
    script.addCallback('callOnHScript', args -> manager.callHScriptOnly(str(args[0]), list(args[1]) ?? [], args[2] == true, exclusions(script.path, args[3] != false, args[4]),
      list(args[5]), true));
    script.addCallback('setOnLuas', function(args:Array<Dynamic>):Dynamic
    {
      manager.setOnLuas(str(args[0]), args[1], exclusions(script.path, args[2] == true, args[3]));
      return null;
    });
    script.addCallback('setOnHScript', function(args:Array<Dynamic>):Dynamic
    {
      manager.setOnHScripts(str(args[0]), args[1], exclusions(script.path, args[2] == true, args[3]));
      return null;
    });
    script.addCallback('setOnScripts', function(args:Array<Dynamic>):Dynamic
    {
      manager.setAll(str(args[0]), args[1], exclusions(script.path, args[2] == true, args[3]));
      return null;
    });
    script.addCallback('isRunning', args -> manager.findScript(str(args[0])) != null || manager.findHScript(str(args[0])) != null);
    script.addCallback('getRunningScripts', _ ->
    {
      final result:Array<String> = [for (other in manager.scripts) if (!other.closed) other.path];
      if (script.isPsych) for (other in manager.hscripts) if (!other.closed) result.push(other.name);
      return result;
    });
  }

  static function registerFiles(script:LuaScript, manager:LuaScriptManager):Void
  {
    script.addCallback('checkFileExists', args -> PsychFiles.exists(str(args[0])));
    script.addCallback('getTextFromFile', args -> PsychFiles.read(str(args[0])));
    final baseList:Null<Array<Dynamic>->Dynamic> = script.getCallback('directoryFileList');
    script.addCallback('directoryFileList', function(args:Array<Dynamic>):Dynamic
    {
      final folder:String = str(args[0]);
      return PsychFiles.real(folder) != null || baseList == null ? PsychFiles.list(folder) : baseList(args);
    });
  }

  static function finishScene(manager:LuaScriptManager):Void
  {
    final game:PlayState = manager.game;
    game.isInCutscene = false;
    if (manager.ending) game.endSong(true);
    else if (!manager.countdownStarted) game.startCountdown();
  }

  public static function startDialogue(manager:LuaScriptManager, lines:Array<funkin.modding.psych.PsychDialogue.PsychDialogueLine>, music:Null<String>):Void
  {
    final game:PlayState = manager.game;
    funkin.modding.psych.PsychDialogue.current?.destroy();
    game.isInCutscene = true;
    manager.dialogueCount = 0;
    final dialogue = new funkin.modding.psych.PsychDialogue(lines, music);
    dialogue.cameras = [game.camHUD];
    dialogue.finishThing = () ->
    {
      game.remove(dialogue, true);
      dialogue.destroy();
      finishScene(manager);
    };
    dialogue.nextDialogueThing = () -> manager.callAll('onNextDialogue', [++manager.dialogueCount]);
    dialogue.skipDialogueThing = () -> manager.callAll('onSkipDialogue', [manager.dialogueCount]);
    game.add(dialogue);
  }

  static function registerScenes(script:LuaScript, manager:LuaScriptManager):Void
  {
    script.addCallback('startDialogue', function(args:Array<Dynamic>):Dynamic
    {
      final name:String = str(args[0]);
      try
      {
        final lines = funkin.modding.psych.PsychDialogue.parse(funkin.modding.psych.PsychDialogue.find(manager.game.currentSong?.id ?? '', name));
        if (lines != null)
        {
          startDialogue(manager, lines, args[1] == null ? null : str(args[1]));
          return true;
        }
        LuaScriptManager.showMessage('startDialogue: Dialogue file not found: $name', FlxColor.RED);
      }
      catch (e:Dynamic)
      {
        LuaScriptManager.showMessage('startDialogue: $name could not be shown: $e', FlxColor.RED);
      }
      finishScene(manager);
      return false;
    });
    script.addCallback('openCustomSubstate', function(args:Array<Dynamic>):Dynamic
    {
      PsychExtraFunctions.PsychCustomSubstate.open(manager, str(args[0]), args[1] == true);
      return null;
    });
    script.addCallback('insertToCustomSubstate', function(args:Array<Dynamic>):Dynamic
    {
      final object:Dynamic = manager.variable(str(args[0]));
      return Std.isOfType(object, FlxBasic) && PsychExtraFunctions.PsychCustomSubstate.insertObject(Std.int(LuaFunctions.toFloat(args[1], -1)), object);
    });
  }
}
#end
