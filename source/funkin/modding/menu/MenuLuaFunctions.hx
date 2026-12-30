package funkin.modding.menu;

#if FEATURE_LUA
import flixel.FlxBasic;
import flixel.FlxG;
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.audio.FunkinSound;
import funkin.graphics.FunkinSprite;
import funkin.input.Controls;
import funkin.modding.lua.LuaFunctions;
import funkin.modding.lua.LuaScript;

@:access(funkin.modding.lua.LuaFunctions)
class MenuLuaFunctions
{
  public static function register(script:LuaScript, scripts:MenuScripts):Void
  {
    script.menu = scripts;
    script.set('Function_Stop', MenuScripts.FUNCTION_STOP);
    script.set('Function_Continue', MenuScripts.FUNCTION_CONTINUE);
    script.set('stateName', scripts.name);
    script.set('screenWidth', FlxG.width);
    script.set('screenHeight', FlxG.height);
    script.set('scriptName', script.path);

    script.addCallback('getProperty', args -> LuaFunctions.getChain(root(scripts, Std.string(args[0])), rest(scripts, Std.string(args[0]))));
    script.addCallback('setProperty', function(args:Array<Dynamic>):Dynamic
    {
      final path:String = Std.string(args[0]);
      final target:Dynamic = root(scripts, path);
      final field:String = rest(scripts, path);
      if (field.length == 0) return false;
      LuaFunctions.setChain(target, field, args[1]);
      return true;
    });
    script.addCallback('getPropertyFromClass', function(args:Array<Dynamic>):Dynamic
    {
      final cls:Null<Class<Dynamic>> = LuaFunctions.resolveClass(Std.string(args[0]));
      return cls == null ? null : LuaFunctions.getChain(cls, Std.string(args[1]));
    });
    script.addCallback('setPropertyFromClass', function(args:Array<Dynamic>):Dynamic
    {
      final cls:Null<Class<Dynamic>> = LuaFunctions.resolveClass(Std.string(args[0]));
      if (cls == null) return false;
      LuaFunctions.setChain(cls, Std.string(args[1]), args[2]);
      return true;
    });
    script.addCallback('callMethod', function(args:Array<Dynamic>):Dynamic
    {
      final path:String = Std.string(args[0]);
      final parts:Array<String> = LuaFunctions.splitPath(rest(scripts, path));
      if (parts.length == 0) return null;
      final methodName:String = parts.pop();
      final owner:Dynamic = parts.length == 0 ? root(scripts, path) : LuaFunctions.getChain(root(scripts, path), parts.join('.'));
      return LuaFunctions.invoke(owner, methodName, args[1]);
    });
    script.addCallback('callMethodFromClass', function(args:Array<Dynamic>):Dynamic
    {
      final cls:Null<Class<Dynamic>> = LuaFunctions.resolveClass(Std.string(args[0]));
      if (cls == null) return null;
      final parts:Array<String> = LuaFunctions.splitPath(Std.string(args[1]));
      if (parts.length == 0) return null;
      final methodName:String = parts.pop();
      final owner:Dynamic = parts.length == 0 ? cls : LuaFunctions.getChain(cls, parts.join('.'));
      return LuaFunctions.invoke(owner, methodName, args[2]);
    });

    script.addCallback('makeLuaSprite', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:FunkinSprite = new FunkinSprite(LuaFunctions.toFloat(args[2]), LuaFunctions.toFloat(args[3]));
      final image:String = args[1] == null ? '' : Std.string(args[1]);
      if (image.length > 0)
      {
        sprite.loadTexture(funkin.modding.psych.PsychImages.key(image));
        if (sprite.graphic == null || sprite.frames == null) sprite.makeGraphic(1, 1, FlxColor.TRANSPARENT);
      }
      else
        sprite.makeGraphic(1, 1, FlxColor.WHITE);
      scripts.setObject(Std.string(args[0]), sprite);
      return true;
    });
    script.addCallback('makeAnimatedLuaSprite', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:FunkinSprite = new FunkinSprite(LuaFunctions.toFloat(args[2]), LuaFunctions.toFloat(args[3]));
      sprite.loadSparrow(funkin.modding.psych.PsychImages.key(Std.string(args[1])));
      if (sprite.frames == null || sprite.graphic == null) sprite.makeGraphic(1, 1, FlxColor.TRANSPARENT);
      scripts.setObject(Std.string(args[0]), sprite);
      return true;
    });
    script.addCallback('makeGraphic', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<FlxSprite> = spriteOf(scripts, args[0]);
      if (sprite == null) return false;
      sprite.makeGraphic(Std.int(LuaFunctions.toFloat(args[1], 1)), Std.int(LuaFunctions.toFloat(args[2], 1)),
        LuaFunctions.parseColor(args[3], FlxColor.WHITE));
      return true;
    });
    script.addCallback('loadGraphic', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<FlxSprite> = spriteOf(scripts, args[0]);
      if (sprite == null) return false;
      final funkinSprite:Null<FunkinSprite> = Std.downcast(sprite, FunkinSprite);
      if (funkinSprite != null) funkinSprite.loadTexture(funkin.modding.psych.PsychImages.key(Std.string(args[1])));
      return true;
    });
    script.addCallback('addAnimationByPrefix', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<FlxSprite> = spriteOf(scripts, args[0]);
      if (sprite == null) return false;
      final name:String = Std.string(args[1]);
      if (!sprite.animation.addByPrefixIfFound(name, Std.string(args[2]), LuaFunctions.toFloat(args[3], 24), args[4] != false)) return false;
      sprite.animation.playFirstIfIdle(name);
      return true;
    });
    script.addCallback('addAnimationByIndices', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<FlxSprite> = spriteOf(scripts, args[0]);
      if (sprite == null) return false;
      final name:String = Std.string(args[1]);
      if (!sprite.animation.addByIndicesIfFound(name, Std.string(args[2]), LuaFunctions.parseIndices(args[3]), '', LuaFunctions.toFloat(args[4], 24),
        args[5] == true)) return false;
      sprite.animation.playFirstIfIdle(name);
      return true;
    });
    script.addCallback('playAnim', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<FlxSprite> = spriteOf(scripts, args[0]);
      if (sprite == null) return false;
      sprite.animation.playIfExists(Std.string(args[1]), args[2] == true, args[3] == true, Std.int(LuaFunctions.toFloat(args[4], 0)));
      return true;
    });
    script.addCallback('scaleObject', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<FlxSprite> = spriteOf(scripts, args[0]);
      if (sprite == null) return false;
      sprite.scale.set(LuaFunctions.toFloat(args[1], 1), LuaFunctions.toFloat(args[2], LuaFunctions.toFloat(args[1], 1)));
      if (args[3] != false) sprite.updateHitbox();
      return true;
    });
    script.addCallback('setGraphicSize', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<FlxSprite> = spriteOf(scripts, args[0]);
      if (sprite == null) return false;
      sprite.setGraphicSize(LuaFunctions.toFloat(args[1], 0), LuaFunctions.toFloat(args[2], 0));
      if (args[3] != false) sprite.updateHitbox();
      return true;
    });
    script.addCallback('setScrollFactor', function(args:Array<Dynamic>):Dynamic
    {
      final object:Null<FlxObject> = objectOf(scripts, args[0]);
      if (object == null) return false;
      object.scrollFactor.set(LuaFunctions.toFloat(args[1], 0), LuaFunctions.toFloat(args[2], 0));
      return true;
    });
    script.addCallback('screenCenter', function(args:Array<Dynamic>):Dynamic
    {
      final object:Null<FlxObject> = objectOf(scripts, args[0]);
      if (object == null) return false;
      switch (args[1] == null ? 'xy' : Std.string(args[1]).toLowerCase())
      {
        case 'x':
          object.screenCenter(X);
        case 'y':
          object.screenCenter(Y);
        default:
          object.screenCenter(XY);
      }
      return true;
    });
    script.addCallback('setObjectOrder', function(args:Array<Dynamic>):Dynamic
    {
      final object:Null<FlxBasic> = basicOf(scripts, args[0]);
      if (object == null) return false;
      final index:Int = Std.int(LuaFunctions.toFloat(args[1], 0));
      if (scripts.state.contains(object)) scripts.state.moveMember(object, index);
      else
        scripts.state.insert(index, object);
      return true;
    });
    script.addCallback('moveObjectToFront', function(args:Array<Dynamic>):Dynamic
    {
      final object:Null<FlxBasic> = basicOf(scripts, args[0]);
      if (object == null || !scripts.state.contains(object)) return false;
      scripts.state.moveToFront(object);
      return true;
    });
    script.addCallback('moveObjectToBack', function(args:Array<Dynamic>):Dynamic
    {
      final object:Null<FlxBasic> = basicOf(scripts, args[0]);
      if (object == null || !scripts.state.contains(object)) return false;
      scripts.state.moveToBack(object);
      return true;
    });
    script.addCallback('moveObjectBefore', function(args:Array<Dynamic>):Dynamic
    {
      final object:Null<FlxBasic> = basicOf(scripts, args[0]);
      final other:Null<FlxBasic> = basicOf(scripts, args[1]);
      if (object == null || other == null) return false;
      scripts.state.insertBefore(other, object);
      return true;
    });
    script.addCallback('moveObjectAfter', function(args:Array<Dynamic>):Dynamic
    {
      final object:Null<FlxBasic> = basicOf(scripts, args[0]);
      final other:Null<FlxBasic> = basicOf(scripts, args[1]);
      if (object == null || other == null) return false;
      scripts.state.insertAfter(other, object);
      return true;
    });
    script.addCallback('swapObjectOrder', function(args:Array<Dynamic>):Dynamic
    {
      final object:Null<FlxBasic> = basicOf(scripts, args[0]);
      final other:Null<FlxBasic> = basicOf(scripts, args[1]);
      return object != null && other != null && scripts.state.swap(object, other);
    });
    script.addCallback('getObjectOrder', function(args:Array<Dynamic>):Dynamic
    {
      final object:Null<FlxBasic> = basicOf(scripts, args[0]);
      return object == null ? -1 : scripts.state.members.indexOf(object);
    });

    script.addCallback('makeLuaText', function(args:Array<Dynamic>):Dynamic
    {
      final text:FlxText = new FlxText(LuaFunctions.toFloat(args[3]), LuaFunctions.toFloat(args[4]), LuaFunctions.toFloat(args[2]),
        args[1] == null ? '' : Std.string(args[1]), 16);
      text.setFormat(funkin.assets.Paths.font('ui/fonts/VCR OSD Mono'), 16, FlxColor.WHITE, LEFT, OUTLINE, FlxColor.BLACK);
      text.scrollFactor.set();
      scripts.setObject(Std.string(args[0]), text);
      return true;
    });
    script.addCallback('setTextString', function(args:Array<Dynamic>):Dynamic
    {
      final text:Null<FlxText> = textOf(scripts, args[0]);
      if (text == null) return false;
      text.text = args[1] == null ? '' : Std.string(args[1]);
      return true;
    });
    script.addCallback('getTextString', args -> textOf(scripts, args[0])?.text);
    script.addCallback('setTextSize', function(args:Array<Dynamic>):Dynamic
    {
      final text:Null<FlxText> = textOf(scripts, args[0]);
      if (text == null) return false;
      text.size = Std.int(LuaFunctions.toFloat(args[1], 16));
      return true;
    });
    script.addCallback('setTextColor', function(args:Array<Dynamic>):Dynamic
    {
      final text:Null<FlxText> = textOf(scripts, args[0]);
      if (text == null) return false;
      text.color = LuaFunctions.parseColor(args[1], FlxColor.WHITE);
      return true;
    });
    script.addCallback('setTextFont', function(args:Array<Dynamic>):Dynamic
    {
      final text:Null<FlxText> = textOf(scripts, args[0]);
      if (text == null) return false;
      text.font = funkin.assets.Paths.font(Std.string(args[1]));
      return true;
    });
    script.addCallback('setTextAlignment', function(args:Array<Dynamic>):Dynamic
    {
      final text:Null<FlxText> = textOf(scripts, args[0]);
      if (text == null) return false;
      text.alignment = switch (Std.string(args[1]).toLowerCase())
      {
        case 'center': CENTER;
        case 'right': RIGHT;
        case 'justify': JUSTIFY;
        default: LEFT;
      };
      return true;
    });
    script.addCallback('setTextBorder', function(args:Array<Dynamic>):Dynamic
    {
      final text:Null<FlxText> = textOf(scripts, args[0]);
      if (text == null) return false;
      final size:Float = LuaFunctions.toFloat(args[1], 0);
      text.setBorderStyle(size > 0 ? OUTLINE : NONE, LuaFunctions.parseColor(args[2], FlxColor.BLACK), size);
      return true;
    });

    for (name in ['addLuaSprite', 'addLuaText', 'addObject'])
    {
      script.addCallback(name, function(args:Array<Dynamic>):Dynamic
      {
        return scripts.addObject(Std.string(args[0]), args[1] != false);
      });
    }
    for (name in ['removeLuaSprite', 'removeLuaText', 'removeObject'])
    {
      script.addCallback(name, function(args:Array<Dynamic>):Dynamic
      {
        return scripts.removeObject(Std.string(args[0]), args[1] != false);
      });
    }
    for (name in ['luaSpriteExists', 'luaTextExists', 'objectExists'])
    {
      script.addCallback(name, args -> scripts.getObject(Std.string(args[0])) != null);
    }

    script.addCallback('doTween', function(args:Array<Dynamic>):Dynamic
    {
      return scripts.startTween(Std.string(args[0]), target(scripts, args[1]), args[2], LuaFunctions.toFloat(args[3], 1), LuaFunctions.getEase(args[4]));
    });
    for (field in ['X', 'Y', 'Alpha', 'Angle'])
    {
      final property:String = field.toLowerCase();
      script.addCallback('doTween$field', function(args:Array<Dynamic>):Dynamic
      {
        final values:Dynamic = {};
        Reflect.setField(values, property, LuaFunctions.toFloat(args[2]));
        return scripts.startTween(Std.string(args[0]), target(scripts, args[1]), values, LuaFunctions.toFloat(args[3], 1), LuaFunctions.getEase(args[4]));
      });
    }
    script.addCallback('doTweenZoom', function(args:Array<Dynamic>):Dynamic
    {
      final camera:flixel.FlxCamera = scripts.cameras != null && scripts.cameras.length > 0 ? scripts.cameras[0] : FlxG.camera;
      return scripts.startTween(Std.string(args[0]), camera, {zoom: LuaFunctions.toFloat(args[2], 1)}, LuaFunctions.toFloat(args[3], 1),
        LuaFunctions.getEase(args[4]));
    });
    script.addCallback('doTweenColor', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<FlxSprite> = Std.downcast(target(scripts, args[1]), FlxSprite);
      if (sprite == null) return false;
      return scripts.startColorTween(Std.string(args[0]), sprite, LuaFunctions.toFloat(args[3], 1), sprite.color,
        LuaFunctions.parseColor(args[2], FlxColor.WHITE), LuaFunctions.getEase(args[4]));
    });
    script.addCallback('cancelTween', function(args:Array<Dynamic>):Dynamic
    {
      scripts.cancelTween(Std.string(args[0]));
      return null;
    });
    script.addCallback('runTimer', function(args:Array<Dynamic>):Dynamic
    {
      scripts.startTimer(Std.string(args[0]), LuaFunctions.toFloat(args[1], 1), Std.int(LuaFunctions.toFloat(args[2], 1)));
      return null;
    });
    script.addCallback('cancelTimer', function(args:Array<Dynamic>):Dynamic
    {
      scripts.cancelTimer(Std.string(args[0]));
      return null;
    });

    script.addCallback('playSound', function(args:Array<Dynamic>):Dynamic
    {
      FunkinSound.playOnce(funkin.assets.Paths.sound(Std.string(args[0])).toString(), LuaFunctions.toFloat(args[1], 1));
      return null;
    });
    script.addCallback('playMusic', function(args:Array<Dynamic>):Dynamic
    {
      FunkinSound.playMusic(Std.string(args[0]), {
        startingVolume: LuaFunctions.toFloat(args[1], 1),
        overrideExisting: true,
        restartTrack: true,
        loop: args[2] != false
      });
      return null;
    });
    script.addCallback('cameraFlash', function(args:Array<Dynamic>):Dynamic
    {
      FlxG.camera.flash(LuaFunctions.parseColor(args[1], FlxColor.WHITE), LuaFunctions.toFloat(args[2], 0.5), null, args[3] == true);
      return null;
    });
    script.addCallback('cameraShake', function(args:Array<Dynamic>):Dynamic
    {
      FlxG.camera.shake(LuaFunctions.toFloat(args[1], 0.01), LuaFunctions.toFloat(args[2], 0.2));
      return null;
    });

    script.addCallback('keyJustPressed', args -> control(Std.string(args[0]), '_P'));
    script.addCallback('keyPressed', args -> control(Std.string(args[0]), ''));
    script.addCallback('keyReleased', args -> control(Std.string(args[0]), '_R'));
    script.addCallback('keyboardJustPressed', args -> LuaFunctions.checkKey(Std.string(args[0]), JUST_PRESSED));
    script.addCallback('keyboardPressed', args -> LuaFunctions.checkKey(Std.string(args[0]), PRESSED));
    script.addCallback('keyboardReleased', args -> LuaFunctions.checkKey(Std.string(args[0]), JUST_RELEASED));
    script.addCallback('mouseClicked', _ -> FlxG.mouse.justPressed);
    script.addCallback('mousePressed', _ -> FlxG.mouse.pressed);
    script.addCallback('getMouseX', _ -> FlxG.mouse.screenX);
    script.addCallback('getMouseY', _ -> FlxG.mouse.screenY);
    script.addCallback('touchJustPressed', _ -> funkin.util.input.TouchUtil.justPressed);
    script.addCallback('touchPressed', _ -> funkin.util.input.TouchUtil.pressed);

    script.addCallback('switchState', function(args:Array<Dynamic>):Dynamic
    {
      return switchState(Std.string(args[0]));
    });
    script.addCallback('debugPrint', function(args:Array<Dynamic>):Dynamic
    {
      scripts.showMessage([for (arg in args) Std.string(arg)].join(', '), FlxColor.WHITE);
      return null;
    });
    script.addCallback('setVar', function(args:Array<Dynamic>):Dynamic
    {
      MultiSlice.setGlobal('lua:${Std.string(args[0])}', args[1]);
      return args[1];
    });
    script.addCallback('getVar', args -> MultiSlice.getGlobal('lua:${Std.string(args[0])}', null));
    script.addCallback('callOnScripts', args -> scripts.call(Std.string(args[0]), Std.isOfType(args[1], Array) ? args[1] : []));
    script.addCallback('setOnScripts', function(args:Array<Dynamic>):Dynamic
    {
      scripts.set(Std.string(args[0]), args[1]);
      return null;
    });

    for (name in scripts.functionNames())
    {
      script.addCallback(name, args -> scripts.callFunction(name, args));
    }
  }

  static function root(scripts:MenuScripts, path:String):Dynamic
  {
    final parts:Array<String> = LuaFunctions.splitPath(path);
    if (parts.length > 0)
    {
      final object:Null<FlxBasic> = scripts.getObject(parts[0]);
      if (object != null) return object;
    }
    return scripts.state;
  }

  static function rest(scripts:MenuScripts, path:String):String
  {
    final parts:Array<String> = LuaFunctions.splitPath(path);
    if (parts.length > 0 && scripts.getObject(parts[0]) != null) parts.shift();
    return parts.join('.');
  }

  static function target(scripts:MenuScripts, value:Dynamic):Dynamic
  {
    if (value == null) return null;
    if (!Std.isOfType(value, String)) return value;
    final path:String = Std.string(value);
    final field:String = rest(scripts, path);
    return field.length == 0 ? root(scripts, path) : LuaFunctions.getChain(root(scripts, path), field);
  }

  static function basicOf(scripts:MenuScripts, value:Dynamic):Null<FlxBasic>
  {
    return Std.downcast(target(scripts, value), FlxBasic);
  }

  static function objectOf(scripts:MenuScripts, value:Dynamic):Null<FlxObject>
  {
    return Std.downcast(target(scripts, value), FlxObject);
  }

  static function spriteOf(scripts:MenuScripts, value:Dynamic):Null<FlxSprite>
  {
    return Std.downcast(target(scripts, value), FlxSprite);
  }

  static function textOf(scripts:MenuScripts, value:Dynamic):Null<FlxText>
  {
    return Std.downcast(target(scripts, value), FlxText);
  }

  static function control(name:String, suffix:String):Bool
  {
    final controls:Null<Controls> = funkin.PlayerSettings.player1?.controls;
    if (controls == null) return false;
    final key:String = switch (name.toLowerCase())
    {
      case 'left' | 'ui_left': 'UI_LEFT';
      case 'down' | 'ui_down': 'UI_DOWN';
      case 'up' | 'ui_up': 'UI_UP';
      case 'right' | 'ui_right': 'UI_RIGHT';
      case 'accept': 'ACCEPT';
      case 'back': 'BACK';
      case 'pause': 'PAUSE';
      case 'reset': 'RESET';
      default: name.toUpperCase();
    };
    return Reflect.getProperty(controls, key + suffix) == true;
  }

  public static function switchState(name:String):Bool
  {
    final target:Null<flixel.util.typeLimit.NextState> = switch (name)
    {
      case 'MainMenuState' | 'mainmenu': () -> new funkin.ui.mainmenu.MainMenuState();
      case 'StoryMenuState' | 'storymenu': () -> new funkin.ui.story.StoryMenuState();
      case 'TitleState' | 'title': () -> new funkin.ui.title.TitleState();
      case 'OptionsState' | 'options': () -> new funkin.ui.options.OptionsState();
      case 'CreditsState' | 'credits': () -> new funkin.ui.credits.CreditsState();
      case 'ModMenuState' | 'mods': () -> new funkin.ui.modmenu.ModMenuState();
      default:
        final scripted:Null<funkin.ui.MusicBeatState> = funkin.ui.MusicBeatState.scriptInit(name);
        if (scripted != null) () -> scripted;
        else
        {
          final cls:Null<Class<Dynamic>> = LuaFunctions.resolveClass(name);
          final created:Dynamic = cls == null ? null : Type.createInstance(cls, []);
          final flxState:Null<flixel.FlxState> = Std.downcast(created, flixel.FlxState);
          flxState == null ? null : () -> flxState;
        }
    };
    if (target == null) return false;
    funkin.ui.transition.Transition.switchState(target, {});
    return true;
  }
}
#end
