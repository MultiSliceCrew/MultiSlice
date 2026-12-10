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

  static var nearTarget:Null<Component> = null;

  public static var hitSlop:Float = 14;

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
    FlxG.signals.preStateSwitch.add(() ->
    {
      shrunk.clear();
      nearTarget = null;
      resetToolTips();
    });
    DeviceSupport.onKeyboardChange.add(onKeyboard);
  }

  @:access(haxe.ui.tooltips.ToolTipManager)
  static function resetToolTips():Void
  {
    final manager:haxe.ui.tooltips.ToolTipManager = haxe.ui.tooltips.ToolTipManager.instance;
    try
    {
      manager.stopCurrent();
      manager.reset();
    }
    catch (_:Dynamic) {}
    manager._currentRegion = null;
    manager._toolTip = null;
    manager._toolTipContents = null;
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
      nearTarget = null;
      if (!enabled) return;
      final target:Null<Component> = topComponent(pressX, pressY);
      if (target != null && isPressable(target)) DeviceSupport.haptic(TAP);
      else if (target != null && textInputOf(target) == null) nearTarget = nearestPressable(pressX, pressY);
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
    final target:Null<Component> = nearTarget;
    nearTarget = null;
    if (target == null || moved || longPressed || !enabled || target.hidden || target.disabled) return;
    Toolkit.callLater(() -> pressNear(target));
  }

  static function pressNear(target:Component):Void
  {
    final event:MouseEvent = new MouseEvent(Std.isOfType(target, DropDown) ? MouseEvent.MOUSE_DOWN : MouseEvent.CLICK);
    event.screenX = target.screenLeft + target.width / 2;
    event.screenY = target.screenTop + target.height / 2;
    DeviceSupport.haptic(TAP);
    target.dispatch(event);
  }

  static function pressableOf(component:Component):Null<Component>
  {
    var current:Null<Component> = component;
    while (current != null)
    {
      if (current.hidden || current.disabled) return null;
      if (Std.isOfType(current, Button) || Std.isOfType(current, CheckBox) || Std.isOfType(current, OptionBox)) return current;
      current = current.parentComponent;
    }
    return null;
  }

  static function nearestPressable(x:Float, y:Float):Null<Component>
  {
    if (Screen.instance == null) return null;
    final radius:Float = hitSlop / Math.max(0.1, Toolkit.scaleX);
    var best:Null<Component> = null;
    var bestDistance:Float = radius * radius;
    for (step in [0.5, 1.0])
      for (angle in 0...8)
      {
        final ax:Float = x + Math.cos(angle * Math.PI / 4) * radius * step;
        final ay:Float = y + Math.sin(angle * Math.PI / 4) * radius * step;
        for (component in Screen.instance.findComponentsUnderPoint(ax, ay))
        {
          final pressable:Null<Component> = pressableOf(component);
          if (pressable == null) continue;
          final cx:Float = Math.max(pressable.screenLeft, Math.min(x, pressable.screenLeft + pressable.width));
          final cy:Float = Math.max(pressable.screenTop, Math.min(y, pressable.screenTop + pressable.height));
          final distance:Float = (cx - x) * (cx - x) + (cy - y) * (cy - y);
          if (distance <= bestDistance)
          {
            bestDistance = distance;
            best = pressable;
          }
        }
      }
    return best;
  }

  static function update():Void
  {
    final elapsed:Float = FlxG.elapsed;
    ScrollView.dragThreshold = enabled ? slop() / Math.max(0.1, Toolkit.scaleX) : 0;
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
