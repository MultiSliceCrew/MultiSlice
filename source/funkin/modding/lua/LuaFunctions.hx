package funkin.modding.lua;

#if FEATURE_LUA
import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.addons.display.FlxRuntimeShader;
import flixel.input.keyboard.FlxKey;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import flixel.util.FlxTimer;
import funkin.audio.FunkinSound;
import funkin.graphics.FunkinSprite;
import funkin.play.PlayState;
import funkin.play.character.BaseCharacter;
import openfl.filters.BitmapFilter;
import openfl.filters.ShaderFilter;

@:access(funkin.modding.lua.PsychApi)
class LuaFunctions
{
  static final BLOCKED_CLASS_PREFIXES:Array<String> = funkin.modding.security.ScriptAccess.BLOCKED_PREFIXES;

  public static function register(script:LuaScript, manager:LuaScriptManager):Void
  {
    final game:PlayState = manager.game;

    setGlobals(script, game);

    script.addCallback('callMethodFromClass', function(args:Array<Dynamic>):Dynamic
    {
      final className:String = Std.string(args[0]);
      final method:String = Std.string(args[1]);
      final callArgs:Dynamic = PsychLuaFunctions.resolveInstances(manager, args[2]);
      final emulated:Dynamic = PsychLuaFunctions.emulatedClassMethod(manager, className, method, callArgs);
      if (emulated != PsychLuaFunctions.NOT_FOUND) return emulated;
      final psychClass:Null<funkin.modding.psych.PsychClass> = PsychApi.classOf(script, manager, className);
      if (psychClass != null)
      {
        final split:Int = method.lastIndexOf('.');
        return invoke(split < 0 ? psychClass : getChain(psychClass, method.substr(0, split)), split < 0 ? method : method.substr(split + 1), callArgs);
      }
      final cls:Null<Class<Dynamic>> = resolveClass(className);
      if (cls == null) return null;
      final dot:Int = method.lastIndexOf('.');
      final owner:Dynamic = dot < 0 ? cls : getChain(cls, method.substr(0, dot));
      return invoke(owner, dot < 0 ? method : method.substr(dot + 1), callArgs);
    });

    script.addCallback('addAnimationByPrefix', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<FlxSprite> = getObject(manager, Std.string(args[0]));
      if (sprite == null) return false;
      final name:String = Std.string(args[1]);
      final added:Bool = sprite.animation.addByPrefixIfFound(name, Std.string(args[2]), toFloat(args[3], 24), args[4] != false);
      if (!added && splashFallbacks.exists(sprite))
      {
        final atlas:Null<flixel.graphics.frames.FlxAtlasFrames> = Std.downcast(sprite.frames, flixel.graphics.frames.FlxAtlasFrames);
        final translated:Null<String> = atlas == null ? null : funkin.modding.psych.PsychSplash.translatePrefix(atlas, Std.string(args[2]));
        if (translated != null) sprite.animation.addByPrefixIfFound(name, translated, toFloat(args[3], 24), args[4] != false);
      }
      sprite.animation.playFirstIfIdle(name, false);
      return true;
    });
    script.addCallback('addAnimationByIndices', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<FlxSprite> = getObject(manager, Std.string(args[0]));
      if (sprite == null) return false;
      final indices:Array<Int> = parseIndices(args[3]);
      final name:String = Std.string(args[1]);
      if (!sprite.animation.addByIndicesIfFound(name, Std.string(args[2]), indices, '', toFloat(args[4], 24), args[5] == true)) return false;
      sprite.animation.playFirstIfIdle(name);
      return true;
    });
    script.addCallback('queueAnim', function(args:Array<Dynamic>):Dynamic
    {
      final target:Null<FlxSprite> = Std.downcast(getPath(manager, Std.string(args[0])), FlxSprite);
      if (target == null) return false;
      target.animation.queue(Std.string(args[1]), args[2] != false);
      return true;
    });
    script.addCallback('clearAnimQueue', function(args:Array<Dynamic>):Dynamic
    {
      final target:Null<FlxSprite> = Std.downcast(getPath(manager, Std.string(args[0])), FlxSprite);
      if (target != null) target.animation.clearQueue();
      return null;
    });
    script.addCallback('addAnimFrameEvent', function(args:Array<Dynamic>):Dynamic
    {
      final target:Null<FlxSprite> = Std.downcast(getPath(manager, Std.string(args[0])), FlxSprite);
      if (target == null) return false;
      final tag:String = Std.string(args[0]);
      final anim:String = Std.string(args[1]);
      final frame:Int = Std.int(toFloat(args[2], 0));
      final functionName:String = args[3] != null ? Std.string(args[3]) : 'onAnimFrame';
      target.animation.addFrameEvent(anim, frame, () -> script.call(functionName, [tag, anim, frame]));
      return true;
    });
    script.addCallback('removeAnimFrameEvents', function(args:Array<Dynamic>):Dynamic
    {
      final target:Null<FlxSprite> = Std.downcast(getPath(manager, Std.string(args[0])), FlxSprite);
      if (target != null) target.animation.removeFrameEvents(args[1] != null ? Std.string(args[1]) : null, args[2] != null ? Std.int(toFloat(args[2], 0)) : null);
      return null;
    });
    script.addCallback('flashSprite', function(args:Array<Dynamic>):Dynamic
    {
      final target:Null<FlxSprite> = Std.downcast(getPath(manager, Std.string(args[0])), FlxSprite);
      if (target == null) return false;
      final color:FlxColor = args[1] != null ? (Std.isOfType(args[1], String) ? (FlxColor.fromString(Std.string(args[1])) ?? FlxColor.WHITE) : FlxColor.fromInt(Std.int(toFloat(args[1], 0xFFFFFFFF)))) : FlxColor.WHITE;
      target.flashColor(color, toFloat(args[2], 0.2), toFloat(args[3], 1));
      return true;
    });
    script.addCallback('duckMusic', function(args:Array<Dynamic>):Dynamic
    {
      FlxG.sound.duckMusic(toFloat(args[0], 0.3), toFloat(args[1], 0.25));
      return null;
    });
    script.addCallback('unduckMusic', function(args:Array<Dynamic>):Dynamic
    {
      FlxG.sound.unduckMusic(toFloat(args[0], 0.4));
      return null;
    });
    script.addCallback('getAtlasFrameLabels', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<animate.FlxAnimate> = Std.downcast(getPath(manager, Std.string(args[0])), animate.FlxAnimate);
      return sprite == null ? [] : sprite.anim.getFrameLabels();
    });
    script.addCallback('getAtlasSymbols', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<animate.FlxAnimate> = Std.downcast(getPath(manager, Std.string(args[0])), animate.FlxAnimate);
      return sprite == null ? [] : sprite.anim.listSymbols();
    });
    script.addCallback('playAtlasLabel', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<animate.FlxAnimate> = Std.downcast(getPath(manager, Std.string(args[0])), animate.FlxAnimate);
      return sprite != null && sprite.anim.playFrameLabel(Std.string(args[1]), args[2] == true, args[3] == true);
    });
    script.addCallback('playAtlasSymbol', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<animate.FlxAnimate> = Std.downcast(getPath(manager, Std.string(args[0])), animate.FlxAnimate);
      return sprite != null && sprite.anim.playSymbol(Std.string(args[1]), args[2] == true, args[3] == true);
    });
    script.addCallback('getAtlasCurrentLabel', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<animate.FlxAnimate> = Std.downcast(getPath(manager, Std.string(args[0])), animate.FlxAnimate);
      return sprite == null ? '' : sprite.anim.currentFrameLabel;
    });
    script.addCallback('setAtlasLayerVisible', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<animate.FlxAnimate> = Std.downcast(getPath(manager, Std.string(args[0])), animate.FlxAnimate);
      return sprite != null && sprite.timeline != null && sprite.timeline.setLayerVisible(Std.string(args[1]), args[2] != false);
    });
    script.addCallback('swapAtlasSymbol', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<animate.FlxAnimate> = Std.downcast(getPath(manager, Std.string(args[0])), animate.FlxAnimate);
      if (sprite == null) return false;
      if (args[2] == null)
      {
        sprite.resetSymbol(Std.string(args[1]));
        return true;
      }
      return sprite.swapSymbol(Std.string(args[1]), Std.string(args[2]));
    });
    script.addCallback('setAtlasSymbolVisible', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<animate.FlxAnimate> = Std.downcast(getPath(manager, Std.string(args[0])), animate.FlxAnimate);
      if (sprite == null) return false;
      sprite.setSymbolVisible(Std.string(args[1]), args[2] != false);
      return true;
    });
    script.addCallback('setAtlasSymbolColor', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<animate.FlxAnimate> = Std.downcast(getPath(manager, Std.string(args[0])), animate.FlxAnimate);
      if (sprite == null) return false;
      if (args[2] == null) sprite.clearSymbolColor(Std.string(args[1]));
      else
        sprite.setSymbolColor(Std.string(args[1]), parseColor(args[2], FlxColor.WHITE), args[3] == null ? null : toFloat(args[3], 1));
      return true;
    });
    script.addCallback('setAtlasSymbolFrame', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<animate.FlxAnimate> = Std.downcast(getPath(manager, Std.string(args[0])), animate.FlxAnimate);
      if (sprite == null) return false;
      if (args[2] == null) sprite.clearSymbolFrame(Std.string(args[1]));
      else
        sprite.setSymbolFrame(Std.string(args[1]), Std.int(toFloat(args[2], 0)));
      return true;
    });
    script.addCallback('setAtlasSymbolLabel', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<animate.FlxAnimate> = Std.downcast(getPath(manager, Std.string(args[0])), animate.FlxAnimate);
      if (sprite == null) return false;
      if (args[2] == null)
      {
        sprite.clearSymbolFrame(Std.string(args[1]));
        return true;
      }
      return sprite.setSymbolLabel(Std.string(args[1]), Std.string(args[2]));
    });
    script.addCallback('getAtlasSymbolLabels', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<animate.FlxAnimate> = Std.downcast(getPath(manager, Std.string(args[0])), animate.FlxAnimate);
      return sprite == null ? [] : sprite.getSymbolLabels(Std.string(args[1]));
    });
    script.addCallback('getAtlasSymbolPosition', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<animate.FlxAnimate> = Std.downcast(getPath(manager, Std.string(args[0])), animate.FlxAnimate);
      if (sprite == null) return null;
      final symbol:String = Std.string(args[1]);
      final point:Null<flixel.math.FlxPoint> = sprite.getSymbolPosition(symbol);
      if (point == null) return null;
      final result:Dynamic = {x: point.x, y: point.y, angle: sprite.getSymbolAngle(symbol)};
      point.put();
      return result;
    });
    script.addCallback('attachToAtlasSymbol', function(args:Array<Dynamic>):Dynamic
    {
      final object:Null<flixel.FlxObject> = Std.downcast(getPath(manager, Std.string(args[0])), flixel.FlxObject);
      final sprite:Null<animate.FlxAnimate> = Std.downcast(getPath(manager, Std.string(args[1])), animate.FlxAnimate);
      if (object == null || sprite == null) return false;
      funkin.graphics.animation.AtlasAttachments.attach(object, sprite, Std.string(args[2]), toFloat(args[3], 0), toFloat(args[4], 0), args[5] == true);
      return true;
    });
    script.addCallback('detachFromAtlasSymbol', function(args:Array<Dynamic>):Dynamic
    {
      final object:Null<flixel.FlxObject> = Std.downcast(getPath(manager, Std.string(args[0])), flixel.FlxObject);
      return object != null && funkin.graphics.animation.AtlasAttachments.detach(object);
    });
    script.addCallback('clearAtlasSymbolChanges', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<animate.FlxAnimate> = Std.downcast(getPath(manager, Std.string(args[0])), animate.FlxAnimate);
      if (sprite == null) return false;
      sprite.clearSymbolOverrides();
      return true;
    });
    script.addCallback('characterPlayAnim', function(args:Array<Dynamic>):Dynamic
    {
      final character:Null<BaseCharacter> = getCharacter(game, Std.string(args[0]));
      if (character != null) character.playAnimation(Std.string(args[1]), args[2] == true);
      return null;
    });
    script.addCallback('scaleObject', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<FlxSprite> = getObject(manager, Std.string(args[0]));
      if (sprite == null) return null;
      sprite.scale.set(toFloat(args[1], 1), toFloat(args[2], toFloat(args[1], 1)));
      if (args[3] != false) sprite.updateHitbox();
      return null;
    });
    script.addCallback('setGraphicSize', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<FlxSprite> = getObject(manager, Std.string(args[0]));
      if (sprite == null) return null;
      sprite.setGraphicSize(Std.int(toFloat(args[1])), Std.int(toFloat(args[2])));
      if (args[3] != false) sprite.updateHitbox();
      return null;
    });
    script.addCallback('updateHitbox', function(args:Array<Dynamic>):Dynamic
    {
      getObject(manager, Std.string(args[0]))?.updateHitbox();
      return null;
    });
    script.addCallback('screenCenter', function(args:Array<Dynamic>):Dynamic
    {
      final object:Null<FlxObject> = cast getBasic(manager, Std.string(args[0]));
      if (object == null) return null;
      switch ((args[1] == null ? 'xy' : Std.string(args[1])).toLowerCase())
      {
        case 'x':
          object.screenCenter(X);
        case 'y':
          object.screenCenter(Y);
        default:
          object.screenCenter(XY);
      }
      return null;
    });
    script.addCallback('setScrollFactor', function(args:Array<Dynamic>):Dynamic
    {
      final object:Null<FlxObject> = cast getBasic(manager, Std.string(args[0]));
      if (object != null) object.scrollFactor.set(toFloat(args[1], 1), toFloat(args[2], toFloat(args[1], 1)));
      return null;
    });



    script.addCallback('getStrumProperty', function(args:Array<Dynamic>):Dynamic
    {
      final strum:Null<FlxSprite> = getStrum(game, Std.int(toFloat(args[0])));
      return strum == null ? null : getChain(strum, Std.string(args[1]));
    });
    script.addCallback('setStrumProperty', function(args:Array<Dynamic>):Dynamic
    {
      final strum:Null<FlxSprite> = getStrum(game, Std.int(toFloat(args[0])));
      if (strum != null) setChain(strum, Std.string(args[1]), args[2]);
      return null;
    });

    script.addCallback('cameraShake', function(args:Array<Dynamic>):Dynamic
    {
      manager.getCamera(args[0]).shake(toFloat(args[1], 0.01), toFloat(args[2], 0.5));
      return null;
    });
    script.addCallback('cameraFlash', function(args:Array<Dynamic>):Dynamic
    {
      manager.getCamera(args[0]).flash(parseColor(args[1], FlxColor.WHITE), toFloat(args[2], 0.5), null, args[3] == true);
      return null;
    });
    script.addCallback('cameraSetTarget', function(args:Array<Dynamic>):Dynamic
    {
      final character:Null<BaseCharacter> = getCharacter(game, Std.string(args[0])) ?? getCharacter(game, 'dad');
      if (character == null) return false;
      game.cameraFollowPoint.setPosition(character.cameraFocusPoint.x, character.cameraFocusPoint.y);
      return true;
    });
    script.addCallback('triggerEvent', function(args:Array<Dynamic>):Dynamic
    {
      final eventName:String = Std.string(args[0]);
      if (funkin.data.event.SongEventRegistry.getEvent(eventName) == null || args.length > 2)
      {
        PsychGameMethods.triggerEvent(manager, eventName, args[1] == null ? '' : Std.string(args[1]), args[2] == null ? '' : Std.string(args[2]));
        return true;
      }
      var value:Dynamic = args[1];
      if (Std.isOfType(value, String)) value = funkin.util.file.JsonUtil.parse(value) ?? value;
      final data:funkin.data.song.SongData.SongEventData = new funkin.data.song.SongData.SongEventData(Conductor.instance.songPosition, Std.string(args[0]),
        value);
      funkin.data.event.SongEventRegistry.handleEvent(data);
      return true;
    });

    script.addCallback('getSongPosition', _ -> Conductor.instance.songPosition);
    script.addCallback('getRandomBool', args -> FlxG.random.bool(toFloat(args[0], 50)));
    script.addCallback('keyJustPressed', args -> checkControl(game, Std.string(args[0]), 'justPressed'));
    script.addCallback('keyPressed', args -> checkControl(game, Std.string(args[0]), 'pressed'));
    script.addCallback('keyReleased', args -> checkControl(game, Std.string(args[0]), 'justReleased'));
    script.addCallback('keyboardJustPressed', args -> checkKey(Std.string(args[0]), JUST_PRESSED));
    script.addCallback('keyboardPressed', args -> checkKey(Std.string(args[0]), PRESSED));
    script.addCallback('keyboardReleased', args -> checkKey(Std.string(args[0]), JUST_RELEASED));
    script.addCallback('touchJustPressed', _ -> funkin.util.input.TouchUtil.justPressed);
    script.addCallback('touchPressed', _ -> funkin.util.input.TouchUtil.pressed);
    script.addCallback('touchJustReleased', _ -> funkin.util.input.TouchUtil.justReleased);

    script.addCallback('setGlobal', function(args:Array<Dynamic>):Dynamic
    {
      MultiSlice.setGlobal(Std.string(args[0]), args[1]);
      return null;
    });
    script.addCallback('getGlobal', args -> MultiSlice.getGlobal(Std.string(args[0]), args[1]));
    script.addCallback('emitEvent', function(args:Array<Dynamic>):Dynamic
    {
      final name:String = Std.string(args[0]);
      final rest:Array<Dynamic> = args.slice(1);
      MultiSlice.emit(name, rest);
      final callArgs:Array<Dynamic> = [name];
      for (arg in rest) callArgs.push(arg);
      manager.callAll('onCustomEvent', callArgs);
      return null;
    });
    script.addCallback('getModOption', args -> MultiSlice.getModOption(Std.string(args[0]), Std.string(args[1]), args[2]));
    script.addCallback('initLuaShader', args -> Preferences.useShaders && loadShaderSource(manager, Std.string(args[0])) != null);
    script.addCallback('setSpriteShader', function(args:Array<Dynamic>):Dynamic
    {
      final tag:String = Std.string(args[0]);
      final sprite:Null<FlxSprite> = getObject(manager, tag);
      if (sprite == null || !Preferences.useShaders) return false;
      final shader:Null<FlxRuntimeShader> = createShader(manager, Std.string(args[1]));
      if (shader == null) return false;
      sprite.shader = shader;
      manager.shaders.set(tag, shader);
      return true;
    });
    script.addCallback('removeSpriteShader', function(args:Array<Dynamic>):Dynamic
    {
      final tag:String = Std.string(args[0]);
      final sprite:Null<FlxSprite> = getObject(manager, tag);
      if (sprite != null) sprite.shader = null;
      manager.shaders.remove(tag);
      return true;
    });
    script.addCallback('setCameraShader', function(args:Array<Dynamic>):Dynamic
    {
      final camera:FlxCamera = manager.getCamera(args[0]);
      if (!Preferences.useShaders) return false;
      final shader:Null<FlxRuntimeShader> = createShader(manager, Std.string(args[1]));
      if (shader == null) return false;
      final filters:Array<BitmapFilter> = args[2] == true && camera.filters != null ? camera.filters.copy() : [];
      filters.push(new ShaderFilter(shader));
      camera.filters = filters;
      manager.shaders.set(cameraKey(args[0]), shader);
      return true;
    });
    script.addCallback('removeCameraShader', function(args:Array<Dynamic>):Dynamic
    {
      manager.getCamera(args[0]).filters = [];
      manager.shaders.remove(cameraKey(args[0]));
      return null;
    });
    script.addCallback('setShaderFloat', function(args:Array<Dynamic>):Dynamic
    {
      final shader:Null<FlxRuntimeShader> = findShader(manager, args[0]);
      if (shader == null) return false;
      safeShader(() -> shader.setFloat(Std.string(args[1]), toFloat(args[2])));
      return true;
    });
    script.addCallback('setShaderInt', function(args:Array<Dynamic>):Dynamic
    {
      final shader:Null<FlxRuntimeShader> = findShader(manager, args[0]);
      if (shader == null) return false;
      safeShader(() -> shader.setInt(Std.string(args[1]), Std.int(toFloat(args[2]))));
      return true;
    });
    script.addCallback('setShaderBool', function(args:Array<Dynamic>):Dynamic
    {
      final shader:Null<FlxRuntimeShader> = findShader(manager, args[0]);
      if (shader == null) return false;
      safeShader(() -> shader.setBool(Std.string(args[1]), args[2] == true));
      return true;
    });
    script.addCallback('setShaderFloatArray', function(args:Array<Dynamic>):Dynamic
    {
      final shader:Null<FlxRuntimeShader> = findShader(manager, args[0]);
      if (shader == null || !Std.isOfType(args[2], Array)) return false;
      final values:Array<Dynamic> = args[2];
      safeShader(() -> shader.setFloatArray(Std.string(args[1]), [for (value in values) toFloat(value)]));
      return true;
    });
    script.addCallback('setShaderValue', function(args:Array<Dynamic>):Dynamic
    {
      final shader:Null<FlxRuntimeShader> = findShader(manager, args[0]);
      if (shader == null) return false;
      var result:Bool = false;
      safeShader(() -> result = shader.setValue(Std.string(args[1]), args[2]));
      return result;
    });
    script.addCallback('getShaderValue', function(args:Array<Dynamic>):Dynamic
    {
      final shader:Null<FlxRuntimeShader> = findShader(manager, args[0]);
      return shader == null ? null : shader.getValue(Std.string(args[1]));
    });
    script.addCallback('setShaderColor', function(args:Array<Dynamic>):Dynamic
    {
      final shader:Null<FlxRuntimeShader> = findShader(manager, args[0]);
      if (shader == null) return false;
      return shader.setColor(Std.string(args[1]), FlxColor.parse(Std.string(args[2]), FlxColor.WHITE));
    });
    script.addCallback('hasShaderParameter', function(args:Array<Dynamic>):Dynamic
    {
      final shader:Null<FlxRuntimeShader> = findShader(manager, args[0]);
      return shader != null && shader.hasParameter(Std.string(args[1]));
    });
    script.addCallback('getShaderParameters', function(args:Array<Dynamic>):Dynamic
    {
      final shader:Null<FlxRuntimeShader> = findShader(manager, args[0]);
      return shader == null ? [] : shader.parameterNames();
    });
    script.addCallback('getShaderFloat', function(args:Array<Dynamic>):Dynamic
    {
      final shader:Null<FlxRuntimeShader> = findShader(manager, args[0]);
      if (shader == null) return null;
      try
      {
        return shader.getFloat(Std.string(args[1]));
      }
      catch (e:Dynamic)
      {
        return null;
      }
    });
    script.addCallback('addModchartEvent', function(args:Array<Dynamic>):Dynamic
    {
      return MultiSlice.addModchartEvent(toFloat(args[0]), args[5] == null ? 'player' : Std.string(args[5]), Std.int(toFloat(args[6], -1)),
        Std.string(args[1]), toFloat(args[2]), toFloat(args[3]), args[4] == null ? 'linear' : Std.string(args[4]), args[7] == true);
    });
    script.addCallback('setModifier', function(args:Array<Dynamic>):Dynamic
    {
      return MultiSlice.setModifier(Std.string(args[0]), toFloat(args[1]), args[2] == null ? 'player' : Std.string(args[2]),
        Std.int(toFloat(args[3], -1)));
    });
    script.addCallback('tweenModifier', function(args:Array<Dynamic>):Dynamic
    {
      return MultiSlice.tweenModifier(Std.string(args[0]), toFloat(args[1]), toFloat(args[2], 1), args[3] == null ? 'linear' : Std.string(args[3]),
        args[4] == null ? 'player' : Std.string(args[4]), Std.int(toFloat(args[5], -1)), args[6] == true);
    });
    script.addCallback('getModifier', args -> MultiSlice.getModchartValue(Std.string(args[0]), Std.string(args[1] ?? 'player') != 'opponent',
      Std.int(Math.max(0, toFloat(args[2], 0)))));
    script.addCallback('clearModchart', function(_):Dynamic
    {
      MultiSlice.clearModchart();
      return null;
    });
    script.addCallback('listModifiers', _ -> MultiSlice.listModifiers());
    script.addCallback('modchartsEnabled', _ -> Preferences.modcharts);
    script.addCallback('registerModifier', function(args:Array<Dynamic>):Dynamic
    {
      final name:String = Std.string(args[0]);
      final functionName:String = args[1] == null ? 'onModifier' : Std.string(args[1]);
      final registered:Bool = funkin.play.modchart.ModchartManager.registerModifier(name, function(strumline, lane, value, beat):Void
      {
        if (script.closed) return;
        script.call(functionName, [name, strumline == game.playerStrumline ? 'player' : 'opponent', lane, value, beat]);
      }, toFloat(args[2], 0), args[3] == null ? '' : Std.string(args[3]));
      if (registered && !manager.registeredModifiers.contains(name)) manager.registeredModifiers.push(name);
      return registered;
    });

    script.addCallback('changeCharacter', args -> funkin.play.event.ChangeCharacterSongEvent.changeCharacter(Std.string(args[0] ?? 'dad'),
      Std.string(args[1]), args[2] != false));
    script.addCallback('precacheCharacter', function(args:Array<Dynamic>):Dynamic
    {
      funkin.play.event.ChangeCharacterSongEvent.preload(Std.string(args[0]));
      return null;
    });

    script.addCallback('addLuaScript', args -> manager.addScript(Std.string(args[0]), args[1] == true));
    script.addCallback('removeLuaScript', args -> manager.removeScript(Std.string(args[0])));
    script.addCallback('isModLoaded', args -> MultiSlice.isModLoaded(Std.string(args[0])));
    script.addCallback('getModVersion', args -> MultiSlice.getModVersion(Std.string(args[0])));
    script.addCallback('getModTitle', args -> MultiSlice.getModTitle(Std.string(args[0])));
    script.addCallback('getEnabledMods', _ -> [for (mod in MultiSlice.getEnabledMods()) {id: mod.id, title: mod.title, version: mod.version}]);
    script.addCallback('getModSave', args -> MultiSlice.getModSave(Std.string(args[0]), Std.string(args[1]), args[2]));
    script.addCallback('setModSave', function(args:Array<Dynamic>):Dynamic
    {
      MultiSlice.setModSave(Std.string(args[0]), Std.string(args[1]), args[2]);
      return null;
    });
    script.addCallback('readModFile', args -> MultiSlice.readModFile(Std.string(args[0]), Std.string(args[1])));

    PsychLuaFunctions.register(script, manager);
    PsychExtraFunctions.register(script, manager);
    PsychApi.register(script, manager);
    PsychLuaFunctions.registerDeprecated(script);
    MultiSliceLuaFunctions.register(script, manager);
  }

  public static function setPropertyPath(path:String, value:Dynamic):Void
  {
    final manager:Null<LuaScriptManager> = LuaScriptManager.current;
    if (manager != null) setPath(manager, path, value);
  }

  static function setGlobals(script:LuaScript, game:PlayState):Void
  {
    script.set('version', Constants.VERSION);
    script.set('engine', MultiSlice.ENGINE_NAME);
    script.set('platform', MultiSlice.getPlatform());
    script.set('mobile', MultiSlice.isMobile());
    script.set('luau', script.isLuau);
    script.set('songId', game.currentSong?.id ?? '');
    script.set('songName', game.currentSong?.songName ?? '');
    script.set('difficulty', game.currentDifficulty);
    script.set('variation', game.currentVariation);
    script.set('stage', game.currentStageId);
    script.set('isStoryMode', funkin.play.PlayStatePlaylist.isStoryMode);
    script.set('downscroll', Preferences.downscroll);
    script.set('middlescroll', Preferences.middlescroll);
    script.set('screenWidth', FlxG.width);
    script.set('screenHeight', FlxG.height);
    script.set('bpm', Conductor.instance.bpm);
    script.set('crochet', Conductor.instance.beatLengthMs);
    script.set('stepCrochet', Conductor.instance.stepLengthMs);
    script.set('curBeat', 0);
    script.set('curStep', 0);
    script.set('curSection', 0);
  }

  static function loadShaderSource(manager:LuaScriptManager, name:String):Null<{fragment:Null<String>, vertex:Null<String>}>
  {
    final cached = manager.shaderSources.get(name);
    if (cached != null) return cached;
    var fragment:Null<String> = null;
    var vertex:Null<String> = null;
    for (key in [name, 'shaders/$name', 'ui/shaders/$name'])
    {
      final fragPath = funkin.assets.Paths.frag(key, false);
      final vertPath = funkin.assets.Paths.vert(key, false);
      if (fragPath.exists()) fragment = funkin.assets.Assets.getText(fragPath);
      if (vertPath.exists()) vertex = funkin.assets.Assets.getText(vertPath);
      if (fragment != null || vertex != null) break;
    }
    if (fragment == null && vertex == null) return null;
    final source = {fragment: fragment, vertex: vertex};
    manager.shaderSources.set(name, source);
    return source;
  }

  static function createShader(manager:LuaScriptManager, name:String):Null<FlxRuntimeShader>
  {
    final source = loadShaderSource(manager, name);
    if (source == null) return null;
    final shader:Null<FlxRuntimeShader> = FlxRuntimeShader.create(source.fragment, source.vertex);
    if (shader == null) FlxG.log.warn('Shader $name failed to compile: ${FlxRuntimeShader.lastError}');
    return shader;
  }

  static function cameraKey(name:Dynamic):String
  {
    return switch (Std.string(name ?? '').toLowerCase())
    {
      case 'hud' | 'camhud': 'camera:hud';
      case 'other' | 'camother' | 'cutscene' | 'camcutscene': 'camera:other';
      default: 'camera:game';
    };
  }

  static function findShader(manager:LuaScriptManager, target:Dynamic):Null<FlxRuntimeShader>
  {
    final key:String = Std.string(target);
    final direct:Null<FlxRuntimeShader> = manager.shaders.get(key);
    if (direct != null) return direct;
    return manager.shaders.get(cameraKey(key));
  }

  static function safeShader(action:Void->Void):Void
  {
    try
    {
      action();
    }
    catch (e:Dynamic) {}
  }

  static function toFloat(value:Dynamic, fallback:Float = 0):Float
  {
    if (value == null) return fallback;
    if (Std.isOfType(value, Float) || Std.isOfType(value, Int)) return value;
    final parsed:Float = Std.parseFloat(Std.string(value));
    return Math.isNaN(parsed) ? fallback : parsed;
  }

  public static function parseColor(value:Dynamic, fallback:FlxColor):FlxColor
  {
    return FlxColor.parse(value, fallback);
  }

  static function parseIndices(value:Dynamic):Array<Int>
  {
    if (Std.isOfType(value, Array)) return [for (item in (cast value : Array<Dynamic>)) Std.int(toFloat(item))];
    return [for (part in Std.string(value).split(',')) Std.int(toFloat(StringTools.trim(part)))];
  }

  public static function getEase(value:Dynamic):Float->Float
  {
    return FlxEase.fromString(value == null ? null : Std.string(value));
  }

  static function cancelTween(manager:LuaScriptManager, tag:String):Void
  {
    final tween:Null<FlxTween> = manager.tweens.get(tag);
    if (tween == null) return;
    tween.cancel();
    manager.tweens.remove(tag);
  }

  static function replaceSprite(manager:LuaScriptManager, tag:String, sprite:FunkinSprite):Void
  {
    final old:Null<FunkinSprite> = manager.sprites.get(tag);
    if (old != null)
    {
      removeFromGame(manager.game, old);
      old.destroy();
    }
    if (!Preferences.useAntialiasing) sprite.antialiasing = false;
    manager.sprites.set(tag, sprite);
  }

  static function addToGame(game:PlayState, sprite:FunkinSprite, inFront:Bool):Void
  {
    final stage = game.currentStage;
    final owner:Null<LuaScriptManager> = LuaScriptManager.current;
    if (inFront || stage == null)
    {
      if (owner == null) game.add(sprite);
      else
        owner.addInFront(sprite);
      return;
    }
    @:privateAccess final cameras:Null<Array<flixel.FlxCamera>> = sprite._cameras;
    if (owner != null && cameras != null && cameras.length > 0 && !cameras.contains(game.camGame))
    {
      owner.addBehind(sprite);
      return;
    }
    var lowest:Int = 1000;
    for (character in [stage.getBoyfriend(), stage.getDad(), stage.getGirlfriend()])
    {
      if (character != null) lowest = Std.int(Math.min(lowest, character.zIndex));
    }
    final manager:Null<LuaScriptManager> = LuaScriptManager.current;
    final order:Int = manager == null ? 0 : manager.backLayerCount++;
    sprite.zIndex = Std.int(Math.min(lowest - 1, lowest - 500 + order));
    stage.add(sprite);
    stage.refresh();
  }

  static function removeFromGame(game:PlayState, object:FlxBasic):Void
  {
    game.remove(object, true);
    game.currentStage?.remove(cast object, true);
  }

  static function getCharacter(game:PlayState, name:String):Null<BaseCharacter>
  {
    final stage = game.currentStage;
    if (stage == null) return null;
    return switch (name.toLowerCase())
    {
      case 'bf' | 'boyfriend' | 'player': stage.getBoyfriend();
      case 'dad' | 'opponent': stage.getDad();
      case 'gf' | 'girlfriend': stage.getGirlfriend();
      default: null;
    };
  }

  static function getStrum(game:PlayState, index:Int):Null<FlxSprite>
  {
    final strumline = index < 4 ? game.opponentStrumline : game.playerStrumline;
    if (strumline == null) return null;
    final members = strumline.strumlineNotes.members;
    final lane:Int = index % 4;
    return lane < members.length ? members[lane] : null;
  }

  public static function textOf(manager:LuaScriptManager, tag:Dynamic):Null<FlxText>
  {
    final name:String = Std.string(tag);
    final text:Null<FlxText> = manager.texts.get(name);
    if (text != null) return text;
    final found:Dynamic = getPath(manager, name);
    return Std.isOfType(found, FlxText) ? found : null;
  }

  static function getObject(manager:LuaScriptManager, tag:String):Null<FlxSprite>
  {
    final target:Dynamic = getPath(manager, tag);
    return Std.isOfType(target, FlxSprite) ? target : null;
  }

  static function getBasic(manager:LuaScriptManager, tag:String):Null<FlxBasic>
  {
    final text:Null<FlxText> = manager.texts.get(tag);
    if (text != null) return text;
    final target:Dynamic = getPath(manager, tag);
    return Std.isOfType(target, FlxBasic) ? target : null;
  }

  static function splitPath(path:String):Array<String>
  {
    return [for (part in path.split('[').join('.').split(']').join('').split('.')) if (part.length > 0) part];
  }

  static function resolveRoot(manager:LuaScriptManager, name:String):Dynamic
  {
    final sprite:Null<FunkinSprite> = manager.sprites.get(name);
    if (sprite != null) return sprite;
    final text:Null<FlxText> = manager.texts.get(name);
    if (text != null) return text;
    final stored:Dynamic = MultiSlice.getGlobal('lua:$name', null);
    if (stored != null) return stored;
    final character:Null<BaseCharacter> = getCharacter(manager.game, name);
    if (character != null) return character;
    final prop = manager.game.currentStage?.getNamedProp(name);
    if (prop != null) return prop;
    final alias:Dynamic = PsychLuaFunctions.resolveAlias(manager, name);
    if (alias != PsychLuaFunctions.NOT_FOUND) return alias;
    final value:Dynamic = Reflect.getProperty(manager.game, name);
    return value ?? manager.variable(name);
  }

  static function groupCharacter(manager:LuaScriptManager, parts:Array<String>):Null<BaseCharacter>
  {
    if (parts.length != 2 || (parts[1] != 'x' && parts[1] != 'y')) return null;
    return switch (parts[0])
    {
      case 'boyfriendGroup': manager.game.currentStage?.getBoyfriend();
      case 'dadGroup': manager.game.currentStage?.getDad();
      case 'gfGroup': manager.game.currentStage?.getGirlfriend();
      default: null;
    };
  }

  static var splashFallbacks:haxe.ds.ObjectMap<FlxSprite, Bool> = new haxe.ds.ObjectMap();

  public static function imageKey(key:String, ?owner:String):String
  {
    final translated:String = funkin.modding.psych.PsychBackend.PsychLanguage.getFileTranslation('images/$key');
    final resolved:String = caseImageKey(translated.startsWith('images/') ? haxe.io.Path.withoutExtension(translated.substr(7)) : key);
    return owner == null ? resolved : funkin.modding.core.ModScope.scopeImage(resolved, owner);
  }

  static function caseImageKey(key:String):String
  {
    if (key == null || key.length == 0) return key;
    final full:String = funkin.assets.Paths.image(key, false).toString();
    if (funkin.assets.Assets.exists(full)) return key;
    if (imageIndex == null)
    {
      imageIndex = [];
      for (path in funkin.assets.Assets.list(openfl.utils.AssetType.IMAGE))
      {
        final value:String = path.toString();
        imageIndex.set(value.toLowerCase(), value);
      }
    }
    final actual:Null<String> = imageIndex.get(full.toLowerCase());
    if (actual == null || actual.length != full.length) return key;
    final start:Int = full.length - key.length - 4;
    return start < 0 ? key : actual.substr(start, key.length);
  }

  public static var imageIndex:Null<Map<String, String>> = null;

  static function getPath(manager:LuaScriptManager, path:String):Dynamic
  {
    final parts:Array<String> = splitPath(path);
    if (parts.length == 0) return null;
    final grouped:Null<BaseCharacter> = groupCharacter(manager, parts);
    if (grouped != null) return parts[1] == 'x' ? PsychLuaFunctions.groupX(grouped) : PsychLuaFunctions.groupY(grouped);
    final group:Null<funkin.modding.psych.PsychNoteGroup> = groupProperty(manager, parts);
    if (group != null) return Reflect.getProperty(group, parts[1]);
    var current:Dynamic = resolveRoot(manager, parts[0]);
    for (i in 1...parts.length)
    {
      if (current == null) return null;
      current = getChild(current, parts[i]);
    }
    return current;
  }

  static final GROUP_PROPERTIES:Array<String> = ['visible', 'alpha', 'cameras'];

  /**
   * The note group whose own property a path means, like `strumLineNotes.visible`.
   */
  static function groupProperty(manager:LuaScriptManager, parts:Array<String>):Null<funkin.modding.psych.PsychNoteGroup>
  {
    return parts.length == 2 && GROUP_PROPERTIES.contains(parts[1]) ? manager.noteGroup(parts[0]) : null;
  }

  static function setPath(manager:LuaScriptManager, path:String, value:Dynamic):Void
  {
    final parts:Array<String> = splitPath(path);
    if (parts.length == 0) return;
    final grouped:Null<BaseCharacter> = groupCharacter(manager, parts);
    if (grouped != null)
    {
      if (parts[1] == 'x') grouped.x += toFloat(value, PsychLuaFunctions.groupX(grouped)) - PsychLuaFunctions.groupX(grouped);
      else
        grouped.y += toFloat(value, PsychLuaFunctions.groupY(grouped)) - PsychLuaFunctions.groupY(grouped);
      return;
    }
    if (parts.length == 1)
    {
      if (PsychLuaFunctions.setAlias(manager, parts[0], value)) return;
      if (!gameHasField(manager.game, parts[0]))
      {
        MultiSlice.setGlobal('lua:' + parts[0], value);
        return;
      }
      try
      {
        Reflect.setProperty(manager.game, parts[0], value);
      }
      catch (e:Dynamic)
      {
        MultiSlice.setGlobal('lua:' + parts[0], value);
      }
      return;
    }
    final group:Null<funkin.modding.psych.PsychNoteGroup> = groupProperty(manager, parts);
    if (group != null)
    {
      Reflect.setProperty(group, parts[1], value);
      return;
    }
    if (parts[0] == 'healthBar' && parts[1] == 'y')
    {
      for (icon in [manager.game.iconP1, manager.game.iconP2]) if (icon != null) icon.followBarY = false;
    }
    if ((parts[0] == 'iconP1' || parts[0] == 'iconP2') && parts[1] == 'y')
    {
      final icon:Null<funkin.play.components.HealthIcon> = parts[0] == 'iconP1' ? manager.game.iconP1 : manager.game.iconP2;
      if (icon != null) icon.followBarY = false;
    }
    if (parts[0] == 'healthBarBG') manager.healthBarBGOwned.set(parts[1], true);
    else if (parts[0] == 'healthBar' && parts.length > 2 && parts[1] == 'bg') manager.healthBarBGOwned.set(parts[2], true);
    var current:Dynamic = resolveRoot(manager, parts[0]);
    for (i in 1...parts.length - 1)
    {
      if (current == null) return;
      current = getChild(current, parts[i]);
    }
    if (current != null) setChild(current, parts[parts.length - 1], value);
  }

  static final gameFields:Map<String, Bool> = [];

  static function gameHasField(game:Dynamic, name:String):Bool
  {
    if (Lambda.count(gameFields) == 0)
    {
      var cls:Null<Class<Dynamic>> = Type.getClass(game);
      while (cls != null)
      {
        for (field in Type.getInstanceFields(cls)) gameFields.set(field, true);
        cls = Type.getSuperClass(cls);
      }
    }
    return gameFields.exists(name) || gameFields.exists('get_$name') || gameFields.exists('set_$name');
  }

  static function getChain(root:Dynamic, path:String):Dynamic
  {
    var current:Dynamic = root;
    for (part in splitPath(path))
    {
      if (current == null) return null;
      current = getChild(current, part);
    }
    return current;
  }

  static function setChain(root:Dynamic, path:String, value:Dynamic):Void
  {
    final parts:Array<String> = splitPath(path);
    if (parts.length == 0) return;
    var current:Dynamic = root;
    for (i in 0...parts.length - 1)
    {
      if (current == null) return;
      current = getChild(current, parts[i]);
    }
    if (current != null) setChild(current, parts[parts.length - 1], value);
  }

  static function getChild(target:Dynamic, key:String):Dynamic
  {
    final index:Null<Int> = Std.parseInt(key);
    if (Std.isOfType(target, haxe.ds.StringMap)) return (cast target : haxe.ds.StringMap<Dynamic>).get(key);
    if (index != null && Std.isOfType(target, haxe.ds.IntMap)) return (cast target : haxe.ds.IntMap<Dynamic>).get(index);
    if (index != null && Std.isOfType(target, Array))
    {
      final array:Array<Dynamic> = target;
      return index >= 0 && index < array.length ? array[index] : null;
    }
    if (index != null && Std.isOfType(target, flixel.group.FlxGroup.FlxTypedGroup))
    {
      final members:Array<Dynamic> = (cast target : flixel.group.FlxGroup.FlxTypedGroup<Dynamic>).members;
      return index >= 0 && index < members.length ? members[index] : null;
    }
    if (key == 'members' && Std.isOfType(target, Array)) return target;
    if (funkin.modding.psych.PsychNoteAccess.isNote(target))
    {
      final field:Dynamic = funkin.modding.psych.PsychNoteAccess.get(target, key);
      if (field != funkin.modding.psych.PsychNoteAccess.NOT_FOUND) return field;
    }
    final extra:Dynamic = PsychObjectAccess.get(target, key);
    if (extra != PsychObjectAccess.NOT_FOUND) return extra;
    return Reflect.getProperty(target, key);
  }

  static function setChild(target:Dynamic, key:String, value:Dynamic):Void
  {
    final index:Null<Int> = Std.parseInt(key);
    if (Std.isOfType(target, haxe.ds.StringMap))
    {
      (cast target : haxe.ds.StringMap<Dynamic>).set(key, value);
      return;
    }
    if (index != null && Std.isOfType(target, haxe.ds.IntMap))
    {
      (cast target : haxe.ds.IntMap<Dynamic>).set(index, value);
      return;
    }
    if (index != null && Std.isOfType(target, Array))
    {
      final array:Array<Dynamic> = target;
      array[index] = value;
      return;
    }
    if (funkin.modding.psych.PsychNoteAccess.isNote(target) && funkin.modding.psych.PsychNoteAccess.set(target, key, value)) return;
    if (PsychObjectAccess.set(target, key, value)) return;
    Reflect.setProperty(target, key, value);
  }

  static function invoke(owner:Dynamic, name:String, args:Dynamic):Dynamic
  {
    if (owner == null) return null;
    final method:Dynamic = PsychObjectAccess.method(owner, name) ?? Reflect.getProperty(owner, name);
    if (method == null || !Reflect.isFunction(method)) return null;
    final list:Array<Dynamic> = Std.isOfType(args, Array) ? args : (args == null ? [] : [args]);
    return Reflect.callMethod(owner, method, list);
  }

  static function resolveClass(rawName:String):Null<Class<Dynamic>>
  {
    final name:String = polymod.Polymod.resolveModulePath(PsychLuaFunctions.CLASS_ALIASES.get(rawName) ?? rawName);
    for (prefix in BLOCKED_CLASS_PREFIXES)
    {
      if (name == prefix || name.startsWith(prefix)) return null;
    }
    return Type.resolveClass(name);
  }

  static function checkControl(game:PlayState, name:String, mode:String):Bool
  {
    final controls = PlayerSettings.player1.controls;
    final key:String = switch (name.toLowerCase())
    {
      case 'left': 'NOTE_LEFT';
      case 'down': 'NOTE_DOWN';
      case 'up': 'NOTE_UP';
      case 'right': 'NOTE_RIGHT';
      case 'accept': 'ACCEPT';
      case 'back': 'BACK';
      case 'pause': 'PAUSE';
      case 'reset': 'RESET';
      default: name.toUpperCase();
    };
    final suffix:String = switch (mode)
    {
      case 'justPressed': '_P';
      case 'justReleased': '_R';
      default: '';
    };
    final value:Dynamic = Reflect.getProperty(controls, key + suffix);
    return value == true;
  }

  static function checkKey(name:String, status:flixel.input.FlxInput.FlxInputState):Bool
  {
    final key:FlxKey = FlxKey.fromString(name.toUpperCase());
    if (key == FlxKey.NONE) return false;
    return FlxG.keys.checkStatus(key, status);
  }
}
#end
