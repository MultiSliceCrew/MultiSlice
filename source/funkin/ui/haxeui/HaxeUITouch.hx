package funkin.ui.haxeui;

#if FEATURE_HAXEUI
import funkin.util.mobile.DeviceSupport;
import haxe.ui.Toolkit;
import haxe.ui.backend.flixel.MouseHelper;
import haxe.ui.components.Button;
import haxe.ui.components.CheckBox;
import haxe.ui.components.DropDown;
import haxe.ui.components.OptionBox;
import haxe.ui.components.Switch;
import haxe.ui.components.TextArea;
import haxe.ui.components.TextField;
import haxe.ui.constants.ScrollMode;
import haxe.ui.containers.ScrollView;
import haxe.ui.containers.TabView;
import haxe.ui.core.Component;
import haxe.ui.core.Screen;
import haxe.ui.events.MouseEvent;
import haxe.ui.focus.FocusManager;

class HaxeUITouch
{
  public static final LONG_PRESS_SECONDS:Float = 0.5;

  public static var enabled(get, never):Bool;

  static function get_enabled():Bool
  {
    #if mobile
    return true;
    #elseif FEATURE_TOUCH_CONTROLS
    return funkin.touch.input.ControlsHandler.lastInputTouch;
    #else
    return false;
    #end
  }

  public static var touchSized(get, never):Bool;

  static function get_touchSized():Bool
  {
    #if mobile
    return true;
    #else
    return false;
    #end
  }

  static var initialized:Bool = false;

  static var pressing:Bool = false;

  static var pressTime:Float = 0;

  static var pressX:Float = 0;

  static var pressY:Float = 0;

  static var moved:Bool = false;

  static var longPressed:Bool = false;

  static var scanTimer:Float = 0;

  static final shrunk:Map<ScrollView, Float> = [];

  public static function init():Void
  {
    if (initialized) return;
    initialized = true;
    FlxG.stage.addEventListener(openfl.events.MouseEvent.MOUSE_DOWN, onDown);
    FlxG.stage.addEventListener(openfl.events.MouseEvent.MOUSE_UP, onUp);
    FlxG.stage.addEventListener(openfl.events.MouseEvent.MOUSE_MOVE, onMove);
    FlxG.signals.postUpdate.add(update);
    FlxG.signals.postStateSwitch.add(() -> scanTimer = 0.05);
    FlxG.signals.preStateSwitch.add(() -> shrunk.clear());
    DeviceSupport.onKeyboardChange.add(onKeyboard);
  }

  static function screenX():Float
  {
    return MouseHelper.currentWorldX;
  }

  static function screenY():Float
  {
    return MouseHelper.currentWorldY;
  }

  static function slop():Float
  {
    return 12 / Math.max(0.1, FlxG.scaleMode.scale.x);
  }

  static function onDown(_):Void
  {
    pressing = true;
    pressTime = 0;
    moved = false;
    longPressed = false;
    Toolkit.callLater(() ->
    {
      pressX = screenX();
      pressY = screenY();
      if (!enabled) return;
      final target:Null<Component> = topComponent(pressX, pressY);
      if (target != null && isPressable(target)) DeviceSupport.haptic(TAP);
    });
  }

  static function onMove(_):Void
  {
    if (!pressing || moved) return;
    final dx:Float = screenX() - pressX;
    final dy:Float = screenY() - pressY;
    if (dx * dx + dy * dy > slop() * slop()) moved = true;
  }

  static function onUp(_):Void
  {
    pressing = false;
  }

  static function update():Void
  {
    final elapsed:Float = FlxG.elapsed;
    if (pressing && !longPressed && !moved && enabled)
    {
      pressTime += elapsed;
      if (pressTime >= LONG_PRESS_SECONDS)
      {
        longPressed = true;
        longPress(pressX, pressY);
      }
    }
    if (scanTimer > 0)
    {
      scanTimer -= elapsed;
      if (scanTimer <= 0)
      {
        scanTimer = 1;
        if (enabled) prepareAll();
      }
    }
  }

  public static function prepareAll():Void
  {
    if (Screen.instance == null) return;
    for (root in Screen.instance.rootComponents) prepare(root);
  }

  public static function prepare(component:Component):Void
  {
    if (Std.isOfType(component, ScrollView))
    {
      final scroll:ScrollView = cast component;
      if (scroll.scrollMode == ScrollMode.DEFAULT || scroll.scrollMode == ScrollMode.NORMAL) scroll.scrollMode = ScrollMode.INERTIAL;
    }
    for (child in component.childComponents) prepare(child);
  }

  static function topComponent(x:Float, y:Float):Null<Component>
  {
    if (Screen.instance == null) return null;
    final found:Array<Component> = Screen.instance.findComponentsUnderPoint(x, y);
    var best:Null<Component> = null;
    var bestDepth:Int = -1;
    for (component in found)
    {
      if (component.hidden || component.disabled) continue;
      final depth:Int = depthOf(component);
      if (depth >= bestDepth)
      {
        bestDepth = depth;
        best = component;
      }
    }
    return best;
  }

  static function depthOf(component:Component):Int
  {
    var depth:Int = 0;
    var current:Null<Component> = component.parentComponent;
    while (current != null)
    {
      depth++;
      current = current.parentComponent;
    }
    return depth;
  }

  static function isPressable(component:Component):Bool
  {
    var current:Null<Component> = component;
    while (current != null)
    {
      if (Std.isOfType(current, Button) || Std.isOfType(current, CheckBox) || Std.isOfType(current, OptionBox) || Std.isOfType(current, DropDown)
        || Std.isOfType(current, Switch) || Std.isOfType(current, TabView)) return true;
      current = current.parentComponent;
    }
    return false;
  }

  static function textInputOf(component:Component):Null<Component>
  {
    var current:Null<Component> = component;
    while (current != null)
    {
      if (Std.isOfType(current, TextField) || Std.isOfType(current, TextArea)) return current;
      current = current.parentComponent;
    }
    return null;
  }

  static function longPress(x:Float, y:Float):Void
  {
    final target:Null<Component> = topComponent(x, y);
    if (target == null) return;
    final input:Null<Component> = textInputOf(target);
    if (input != null)
    {
      final clip:String = DeviceSupport.clipboard;
      if (clip.length == 0 || input.disabled) return;
      if (Std.isOfType(input, TextField))
      {
        final field:TextField = cast input;
        field.text = (field.text ?? '') + clip;
      }
      else
      {
        final area:TextArea = cast input;
        area.text = (area.text ?? '') + clip;
      }
      DeviceSupport.haptic(LONG_PRESS);
      DeviceSupport.toast('Pasted');
      return;
    }
    final event:MouseEvent = new MouseEvent(MouseEvent.RIGHT_CLICK);
    event.screenX = x;
    event.screenY = y;
    var current:Null<Component> = target;
    while (current != null)
    {
      if (current.hasEvent(MouseEvent.RIGHT_CLICK))
      {
        DeviceSupport.haptic(LONG_PRESS);
        current.dispatch(event);
        return;
      }
      current = current.parentComponent;
    }
  }

  static function scrollParent(component:Component):Null<ScrollView>
  {
    var current:Null<Component> = component.parentComponent;
    while (current != null)
    {
      if (Std.isOfType(current, ScrollView) && !Std.isOfType(current, haxe.ui.containers.ListView)) return cast current;
      current = current.parentComponent;
    }
    return null;
  }

  static function onKeyboard(visible:Bool, height:Int):Void
  {
    if (!visible)
    {
      for (scroll => original in shrunk) scroll.height = original;
      shrunk.clear();
      return;
    }
    final current:Dynamic = FocusManager.instance.focus;
    final focus:Null<Component> = Std.isOfType(current, Component) ? cast current : null;
    if (focus == null) return;
    final scroll:Null<ScrollView> = scrollParent(focus);
    if (scroll == null) return;
    final stageHeight:Float = Math.max(1, FlxG.stage.stageHeight);
    final keyboardGame:Float = height * (FlxG.height / stageHeight) / Toolkit.scaleY;
    final limit:Float = FlxG.height / Toolkit.scaleY - keyboardGame;
    final top:Float = scroll.screenTop;
    final wanted:Float = Math.max(120, limit - top - 8);
    if (!shrunk.exists(scroll)) shrunk.set(scroll, scroll.height);
    if (wanted < scroll.height) scroll.height = wanted;
    Toolkit.callLater(() -> scroll.ensureVisible(focus));
  }

  public static function applyTouchSize(component:Component):Void
  {
    if (!touchSized) return;
    if (Std.isOfType(component, Button) || Std.isOfType(component, DropDown) || Std.isOfType(component, TextField))
    {
      component.customStyle.minHeight = 40;
      component.customStyle.fontSize = 16;
    }
    else if (Std.isOfType(component, CheckBox))
    {
      component.customStyle.minHeight = 36;
      component.customStyle.fontSize = 16;
    }
  }
}
#end
