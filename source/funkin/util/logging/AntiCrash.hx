package funkin.util.logging;

import flixel.FlxState;
import openfl.Lib;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.UncaughtErrorEvent;
import openfl.text.TextField;
import openfl.text.TextFormat;

class AntiCrash
{
  static final ERROR_WINDOW:Float = 10.0;

  static final MAX_ERRORS_IN_WINDOW:Int = 4;

  static final NOTICE_DURATION:Float = 4.0;

  static var errorTimes:Array<Float> = [];

  static var recovering:Bool = false;

  static var lastBrokenState:Null<String> = null;

  static var notice:Null<AntiCrashNotice> = null;

  public static var recoveredCount(default, null):Int = 0;

  static final HISTORY_SIZE:Int = 6;

  static var stateHistory:Array<String> = [];

  static var initialized:Bool = false;

  public static function init():Void
  {
    if (initialized) return;
    initialized = true;
    FlxG.signals.postStateSwitch.add(onStateSwitched);
    flixel.tweens.FlxTween.catchErrors = true;
    flixel.util.FlxTimer.catchErrors = true;
    flixel.tweens.FlxTween.onError.add((tween, error) -> contained('tween', error));
    flixel.util.FlxTimer.onError.add((timer, error) -> contained('timer', error));
  }

  public static var containedErrors(default, null):Int = 0;

  static var lastContained:Float = -10;

  static function contained(kind:String, error:Dynamic):Void
  {
    containedErrors++;
    final message:String = Std.string(error);
    final stack:String = haxe.CallStack.toString(haxe.CallStack.exceptionStack());
    funkin.util.logging.CrashHandler.logContained('A $kind callback threw and was stopped: $message', stack);
    final now:Float = haxe.Timer.stamp();
    if (now - lastContained > 5)
    {
      lastContained = now;
      notify('A $kind failed and was stopped: $message');
    }
  }

  static var laterNotices:Array<String> = [];

  public static function notifyLater(text:String):Void
  {
    laterNotices.push(text);
  }

  static function onStateSwitched():Void
  {
    #if ios
    ios.app.CrashReporter.setContext('state: ' + getStateName(FlxG.state));
    #end
    if (laterNotices.length > 0)
    {
      final notices:Array<String> = laterNotices;
      laterNotices = [];
      for (notice in notices)
        notify(notice);
    }
    stateHistory.push(getStateName(FlxG.state));
    while (stateHistory.length > HISTORY_SIZE) stateHistory.shift();
  }

  public static function getStateHistory():String
  {
    return stateHistory.length == 0 ? 'None' : stateHistory.join(' -> ');
  }

  static var criticalCount:Int = 0;

  public static function resetErrors():Void
  {
    errorTimes = [];
    lastBrokenState = null;
    criticalCount = 0;
  }

  public static function shouldThrowCritical(message:String):Bool
  {
    if (!isEnabled() || recovering || SafeModeState.isOpen) return false;
    criticalCount++;
    return criticalCount <= MAX_ERRORS_IN_WINDOW * 2;
  }

  public static function tryRecover(error:UncaughtErrorEvent, message:String):Bool
  {
    if (!isEnabled()) return false;
    if (recovering) return false;

    final now:Float = haxe.Timer.stamp();
    errorTimes = errorTimes.filter(time -> now - time < ERROR_WINDOW);
    errorTimes.push(now);

    final stateName:String = getStateName(FlxG.state);
    if (errorTimes.length > MAX_ERRORS_IN_WINDOW || (stateName == lastBrokenState && isFallbackState(stateName)))
    {
      return enterSafeMode(error, message, stateName);
    }

    recovering = true;
    try
    {
      error.preventDefault();
      error.stopImmediatePropagation();

      #if sys
      writeLog(message, stateName);
      #end

      lastBrokenState = stateName;
      recoveredCount++;

      stopAudio();
      resetUIValidation();
      closeSubStates();
      switchToSafeState(stateName);
      showNotice('Anti-Crash: an error was caught in ${shortName(stateName)}.\nThe game recovered and a log was saved.');
    }
    catch (e:Dynamic)
    {
      recovering = false;
      return false;
    }
    recovering = false;
    return true;
  }

  static function enterSafeMode(error:UncaughtErrorEvent, message:String, stateName:String):Bool
  {
    if (SafeModeState.isOpen || stateName == 'funkin.util.logging.SafeModeState') return false;

    recovering = true;
    try
    {
      error.preventDefault();
      error.stopImmediatePropagation();

      #if sys
      writeLog(message, stateName);
      #end

      stopAudio();
      resetUIValidation();
      closeSubStates();
      errorTimes = [];
      recoveredCount++;
      FlxG.switchState(() -> new SafeModeState(message, stateName));
    }
    catch (e:Dynamic)
    {
      recovering = false;
      return false;
    }
    recovering = false;
    return true;
  }

  public static function guard(name:String, callback:Void->Void):Bool
  {
    try
    {
      callback();
      return true;
    }
    catch (e:haxe.Exception)
    {
      #if sys
      writeLog('[$name] ${e.message}\n${e.stack.toString()}', getStateName(FlxG.state));
      #end
      return false;
    }
  }

  static function isEnabled():Bool
  {
    try
    {
      return Preferences.antiCrash;
    }
    catch (e:Dynamic)
    {
      return true;
    }
  }

  static function getStateName(state:Null<FlxState>):String
  {
    if (state == null) return 'NoState';
    final cls:Null<Class<Dynamic>> = Type.getClass(state);
    return cls == null ? 'UnknownState' : Type.getClassName(cls);
  }

  static function shortName(name:String):String
  {
    final index:Int = name.lastIndexOf('.');
    return index >= 0 ? name.substr(index + 1) : name;
  }

  static function isFallbackState(name:String):Bool
  {
    return name == 'funkin.ui.mainmenu.MainMenuState' || name == 'funkin.ui.title.TitleState' || name == 'funkin.InitState';
  }

  static function resetUIValidation():Void
  {
    #if FEATURE_HAXEUI
    try
    {
      final manager = haxe.ui.validation.ValidationManager.instance;
      manager.dispose();
      @:privateAccess
      {
        manager.isValidating = false;
        manager.isPending = false;
        manager._displayQueue.splice(0, manager._displayQueue.length);
      }
    }
    catch (e:Dynamic) {}
    #end
  }

  static function stopAudio():Void
  {
    try
    {
      if (FlxG.sound.music != null) FlxG.sound.music.stop();
      FlxG.sound.list.forEachAlive(sound -> sound.stop());
    }
    catch (e:Dynamic) {}
  }

  static function closeSubStates():Void
  {
    try
    {
      if (FlxG.state != null && FlxG.state.subState != null) FlxG.state.closeSubState();
    }
    catch (e:Dynamic) {}
  }

  static function switchToSafeState(stateName:String):Void
  {
    if (isFallbackState(stateName))
    {
      funkin.ui.transition.Transition.switchState(() -> new funkin.InitState(), {
        assetQuery: funkin.ui.transition.Transition.NO_ASSETS,
        transition: None
      });
      return;
    }

    if (stateName.indexOf('PlayState') != -1 || stateName.indexOf('freeplay') != -1)
    {
      try
      {
        final params:funkin.ui.freeplay.FreeplayState.FreeplayStateParams = {skipDJIntro: true};
        funkin.ui.transition.Transition.switchState(() -> funkin.ui.freeplay.FreeplayState.build(params), {
          assetQuery: (type) -> funkin.ui.freeplay.FreeplayState.buildAssetQuery(type, params),
          transition: None
        });
        return;
      }
      catch (e:Dynamic) {}
    }

    funkin.ui.transition.Transition.switchState(() -> new funkin.ui.mainmenu.MainMenuState(), {
      assetQuery: funkin.ui.mainmenu.MainMenuState.queryAssets,
      transition: None
    });
  }

  #if sys
  static function writeLog(message:String, stateName:String):Void
  {
    try
    {
      FileUtil.createDirIfNotExists(CrashHandler.LOG_FOLDER);
      var contents:String = '=====================\n';
      contents += ' MultiSlice Anti-Crash Report\n';
      contents += '=====================\n\n';
      contents += 'Version: ${Constants.VERSION}\n';
      contents += 'State: $stateName\n';
      contents += 'Previous states: ${getStateHistory()}\n';
      contents += 'Recovered errors this session: ${recoveredCount + 1}\n\n';
      contents += message;
      contents += '\n';
      sys.io.File.saveContent('${CrashHandler.LOG_FOLDER}/anticrash-${DateUtil.generateTimestamp()}.log', contents);
    }
    catch (e:Dynamic) {}
  }
  #end

  public static function notify(text:String):Void
  {
    if (FlxG.game == null || FlxG.state == null)
    {
      notifyLater(text);
      return;
    }
    showNotice(text);
  }

  static function showNotice(text:String):Void
  {
    try
    {
      if (notice == null)
      {
        notice = new AntiCrashNotice();
        Lib.current.stage.addChild(notice);
      }
      notice.show(text, NOTICE_DURATION);
    }
    catch (e:Dynamic) {}
  }
}

class AntiCrashNotice extends Sprite
{
  var label:TextField;

  var timeLeft:Float = 0;

  var lastStamp:Float = 0;

  public function new()
  {
    super();
    mouseEnabled = false;
    mouseChildren = false;

    label = new TextField();
    label.selectable = false;
    label.mouseEnabled = false;
    label.multiline = true;
    label.wordWrap = true;
    label.defaultTextFormat = new TextFormat('_sans', 18, 0xFFFFFF, true);
    addChild(label);

    visible = false;
    addEventListener(Event.ENTER_FRAME, onEnterFrame);
  }

  public function show(text:String, duration:Float):Void
  {
    final stageWidth:Float = stage != null ? stage.stageWidth : Lib.current.stage.stageWidth;
    label.width = Math.min(stageWidth - 40, 720);
    label.text = text;
    label.height = label.textHeight + 10;

    graphics.clear();
    graphics.beginFill(0x000000, 0.75);
    graphics.drawRoundRect(0, 0, label.width + 20, label.height + 20, 16, 16);
    graphics.endFill();
    label.x = 10;
    label.y = 10;

    x = 20;
    y = 20;
    alpha = 1;
    visible = true;
    timeLeft = duration;
    lastStamp = haxe.Timer.stamp();

    if (parent != null) parent.setChildIndex(this, parent.numChildren - 1);
  }

  function onEnterFrame(event:Event):Void
  {
    if (!visible) return;
    final now:Float = haxe.Timer.stamp();
    timeLeft -= now - lastStamp;
    lastStamp = now;
    if (timeLeft <= 0)
    {
      visible = false;
      return;
    }
    if (timeLeft < 0.5) alpha = timeLeft / 0.5;
  }
}
