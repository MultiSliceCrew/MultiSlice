package funkin.ui.debug;

#if FEATURE_HAXEUI
import haxe.ui.components.Button;
import haxe.ui.components.CheckBox;
import haxe.ui.components.DropDown;
import haxe.ui.components.Label;
import haxe.ui.components.NumberStepper;
import haxe.ui.components.TextField;
import haxe.ui.containers.HBox;
import haxe.ui.containers.ScrollView;
import haxe.ui.containers.VBox;
import haxe.ui.containers.menus.Menu;
import haxe.ui.containers.menus.MenuItem;
import haxe.ui.containers.menus.MenuSeparator;
import haxe.ui.core.Component;
import haxe.ui.core.Screen;
import haxe.ui.events.MenuEvent;
import haxe.ui.events.MouseEvent;
import haxe.ui.events.UIEvent;

/**
 * One line of an editor menu. A `null` line is a separator, and one with `items` opens another menu.
 */
typedef EditorMenuItem =
{
  text:String,
  ?shortcut:String,
  ?action:Void->Void,
  ?items:Array<Null<EditorMenuItem>>
}

class EditorUI
{
  public static inline final BAR_COLOR:Int = 0x16181D;

  public static inline final PANEL_COLOR:Int = 0x22252B;

  public static inline final ACCENT_COLOR:Int = 0x2F6FED;

  public static inline final DIM_TEXT_COLOR:Int = 0x9AA3B2;

  static var barMenu:Null<Menu> = null;

  static var openPopup:Null<Menu> = null;

  /**
   * How tall the bars with buttons of an editor are.
   */
  public static function barHeight():Float
  {
    return funkin.ui.haxeui.HaxeUITouch.touchSized ? 50 : 38;
  }

  public static function bar(height:Float, color:Int = BAR_COLOR):HBox
  {
    final result:HBox = new HBox();
    result.height = height;
    result.customStyle.backgroundColor = color;
    result.customStyle.paddingLeft = 8;
    result.customStyle.paddingRight = 8;
    result.customStyle.paddingTop = 4;
    result.customStyle.paddingBottom = 4;
    result.customStyle.horizontalSpacing = 6;
    return result;
  }

  /**
   * An empty component that takes the space left in a row.
   */
  public static function spacer():Component
  {
    final result:Component = new Component();
    result.percentWidth = 100;
    return result;
  }

  public static function centered<T:Component>(component:T):T
  {
    component.verticalAlign = 'center';
    return component;
  }

  /**
   * Keeps the buttons, checks and lists of a panel from taking the keyboard after a click, so the keys of the editor go on
   * working. Text fields still take it.
   */
  public static function releaseKeys(root:Component):Void
  {
    if (Std.isOfType(root, Button) || Std.isOfType(root, CheckBox) || Std.isOfType(root, haxe.ui.containers.ScrollView) || (Std.isOfType(root, DropDown) && !(cast root : DropDown).searchable))
      (cast root : haxe.ui.core.InteractiveComponent).allowFocus = false;
    for (child in root.childComponents) releaseKeys(child);
  }

  /**
   * Adds a panel to the screen without moving the keyboard to its first field.
   */
  public static function withoutFocus(add:Void->Void):Void
  {
    final manager = haxe.ui.focus.FocusManager.instance;
    final before:Bool = manager.autoFocus;
    manager.autoFocus = false;
    add();
    manager.autoFocus = before;
  }

  /**
   * Gives the buttons of a row the same width, to fill it together.
   */
  public static function shareWidth(buttons:Array<Button>, total:Float, spacing:Float = 5):Void
  {
    for (button in buttons) button.width = Math.floor((total - spacing * (buttons.length - 1)) / buttons.length);
  }

  /**
   * A button that stays lit while `setOn` says so.
   */
  public static function toggle(text:String, callback:Void->Void):Button
  {
    final result:Button = button(text, callback);
    result.toggle = true;
    return result;
  }

  public static function setOn(target:Button, on:Bool):Void
  {
    target.selected = on;
    target.customStyle.backgroundColor = on ? 0x35507F : null;
    target.customStyle.color = on ? 0xFFFFFF : null;
    target.invalidateComponentStyle();
  }

  public static function menu(title:String, items:Array<Null<EditorMenuItem>>):Menu
  {
    final result:Menu = new Menu();
    result.text = title;
    fillMenu(result, items);
    result.registerEvent(MenuEvent.MENU_OPENED, _ -> if (result.menuBar != null) barMenu = result);
    result.registerEvent(MenuEvent.MENU_CLOSED, _ -> if (barMenu == result) barMenu = null);
    return result;
  }

  static function fillMenu(target:Menu, items:Array<Null<EditorMenuItem>>):Void
  {
    for (item in items)
    {
      if (item == null)
      {
        target.addComponent(new MenuSeparator());
        continue;
      }
      if (item.items != null)
      {
        target.addComponent(menu(item.text, item.items));
        continue;
      }
      final entry:MenuItem = new MenuItem();
      entry.text = item.text;
      if (item.shortcut != null) entry.shortcutText = item.shortcut;
      final action:Null<Void->Void> = item.action;
      if (action == null) entry.disabled = true;
      else
        entry.onClick = _ -> haxe.ui.Toolkit.callLater(action);
      target.addComponent(entry);
    }
  }

  /**
   * Opens a menu at a point, moved when it wouldn't fit on the screen.
   */
  public static function popup(items:Array<Null<EditorMenuItem>>, x:Float, y:Float):Menu
  {
    closePopup();
    final result:Menu = menu('', items);
    openPopup = result;
    result.registerEvent(UIEvent.CLOSE, _ -> if (openPopup == result) openPopup = null);
    result.left = x;
    result.top = y;
    Screen.instance.addComponent(result);
    result.validateNow();
    result.left = Math.max(0, Math.min(x, Screen.instance.width - result.width));
    result.top = Math.max(0, Math.min(y, Screen.instance.height - result.height));
    return result;
  }

  public static function closePopup():Void
  {
    final fromBar:Null<Menu> = barMenu;
    barMenu = null;
    if (fromBar != null && Screen.instance.rootComponents.contains(fromBar)) fromBar.dispatch(new UIEvent(UIEvent.CLOSE));
    final current:Null<Menu> = openPopup;
    openPopup = null;
    if (current != null) Screen.instance.removeComponent(current);
  }

  public static var popupOpen(get, never):Bool;

  static function get_popupOpen():Bool return openPopup != null || (barMenu != null && Screen.instance.rootComponents.contains(barMenu));

  /**
   * A text field for a color like `#FF8800`, with a button that shows it and opens the color wheel.
   */
  public static function colorField(value:String, placeholder:String, onChange:String->Void):HBox
  {
    final result:HBox = row();
    final field:TextField = textField(value, placeholder);
    final swatch:Button = new Button();
    swatch.width = 28;
    swatch.percentHeight = 100;
    function paint():Void
    {
      final color:Null<flixel.util.FlxColor> = flixel.util.FlxColor.fromString(field.text ?? '') ?? flixel.util.FlxColor.fromString(placeholder);
      swatch.customStyle.backgroundColor = color == null ? null : (color.rgb : Int);
      swatch.customStyle.backgroundColorEnd = swatch.customStyle.backgroundColor;
      swatch.invalidateComponentStyle();
    }
    var last:String = value;
    field.onChange = _ ->
    {
      final text:String = field.text ?? '';
      if (text == last) return;
      last = text;
      paint();
      onChange(text);
    };
    #if FEATURE_ASSET_EDITOR
    swatch.onClick = _ ->
    {
      final start:flixel.util.FlxColor = flixel.util.FlxColor.fromString(field.text ?? '') ?? flixel.util.FlxColor.WHITE;
      funkin.ui.debug.asseteditor.components.AssetEditorColorPicker.build((start.rgb : Int), picked -> field.text = '#' + StringTools.hex((picked : Int) & 0xFFFFFF, 6));
    };
    #end
    paint();
    result.addComponent(field);
    result.addComponent(swatch);
    return result;
  }

  public static function title(text:String):Label
  {
    final label:Label = new Label();
    label.text = text;
    label.customStyle.fontBold = true;
    label.customStyle.fontSize = 16;
    label.customStyle.marginTop = 6;
    return label;
  }

  public static function label(text:String, ?width:Float):Label
  {
    final result:Label = new Label();
    result.text = text;
    if (width != null) result.width = width;
    return result;
  }

  public static function wrapLabel(text:String):Label
  {
    final result:Label = new Label();
    result.text = text;
    result.percentWidth = 100;
    result.wordWrap = true;
    return result;
  }

  public static function row():HBox
  {
    final result:HBox = new HBox();
    result.percentWidth = 100;
    return result;
  }

  public static function button(text:String, callback:Void->Void):Button
  {
    final result:Button = new Button();
    result.text = text;
    result.onClick = (_:MouseEvent) -> callback();
    funkin.ui.haxeui.HaxeUITouch.applyTouchSize(result);
    return result;
  }

  public static function check(text:String, selected:Bool = false, ?onChange:Bool->Void):CheckBox
  {
    final result:CheckBox = new CheckBox();
    result.text = text;
    result.selected = selected;
    if (onChange != null)
    {
      var last:Bool = selected;
      result.onChange = _ ->
      {
        if (result.selected == last) return;
        last = result.selected;
        onChange(last);
      };
    }
    funkin.ui.haxeui.HaxeUITouch.applyTouchSize(result);
    return result;
  }

  public static function textField(text:String, ?placeholder:String):TextField
  {
    final field:TextField = new TextField();
    field.percentWidth = 100;
    field.text = text;
    if (placeholder != null) field.placeholder = placeholder;
    funkin.ui.haxeui.HaxeUITouch.applyTouchSize(field);
    return field;
  }

  public static function stepper(value:Float, min:Float, max:Float, step:Float, precision:Int):NumberStepper
  {
    final result:NumberStepper = new NumberStepper();
    result.percentWidth = 100;
    result.min = min;
    result.max = max;
    result.step = step;
    result.precision = precision;
    result.pos = value;
    return result;
  }

  public static function stepperValue(stepper:NumberStepper, fallback:Float):Float
  {
    final value:Null<Float> = stepper.pos;
    return value == null || Math.isNaN(value) ? fallback : value;
  }

  public static function dropDown(ids:Array<String>, searchable:Bool = false, ?selected:String):DropDown
  {
    final result:DropDown = new DropDown();
    result.percentWidth = 100;
    result.searchable = searchable;
    if (selected == null) setItems(result, ids);
    else
    {
      for (id in ids) result.dataSource.add({id: id, text: id});
      select(result, selected);
    }
    funkin.ui.haxeui.HaxeUITouch.applyTouchSize(result);
    return result;
  }

  public static function setItems(dropDown:DropDown, ids:Array<String>, ?selected:String):Void
  {
    dropDown.dataSource.clear();
    for (id in ids) dropDown.dataSource.add({id: id, text: id});
    if (selected == null || !select(dropDown, selected))
    {
      if (ids.length > 0) dropDown.selectedIndex = 0;
    }
  }

  public static function select(dropDown:DropDown, id:Dynamic):Bool
  {
    for (i in 0...dropDown.dataSource.size)
    {
      if (dropDown.dataSource.get(i).id == id)
      {
        dropDown.selectedIndex = i;
        return true;
      }
    }
    return false;
  }

  public static function selectedId(dropDown:DropDown, fallback:String):String
  {
    final item:Dynamic = dropDown.selectedItem;
    if (item == null || item.id == null) return fallback;
    return Std.string(item.id);
  }

  public static function labeled(text:String, component:haxe.ui.core.Component, labelWidth:Float = 120):HBox
  {
    final result:HBox = row();
    final name:Label = label(text, labelWidth);
    name.verticalAlign = 'center';
    result.addComponent(name);
    result.addComponent(component);
    return result;
  }

  public static function panel(width:Float, height:Float):{scroll:ScrollView, content:VBox}
  {
    final scroll:ScrollView = new ScrollView();
    scroll.width = width;
    scroll.height = height;
    scroll.percentContentWidth = 100;
    if (funkin.ui.haxeui.HaxeUITouch.enabled) scroll.scrollMode = haxe.ui.constants.ScrollMode.INERTIAL;
    final content:VBox = new VBox();
    content.percentWidth = 100;
    content.customStyle.paddingLeft = 8;
    content.customStyle.paddingRight = 8;
    content.customStyle.paddingTop = 8;
    content.customStyle.paddingBottom = 8;
    scroll.addComponent(content);
    return {scroll: scroll, content: content};
  }

  public static function sorted(ids:Array<String>):Array<String>
  {
    final result:Array<String> = ids.copy();
    result.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
    return result;
  }

  public static function formatNumber(value:Float, decimals:Int):String
  {
    final factor:Float = Math.pow(10, decimals);
    return Std.string(Math.round(value * factor) / factor);
  }

  public static function formatTime(ms:Float):String
  {
    final total:Float = Math.max(0, ms) / 1000;
    final minutes:Int = Std.int(total / 60);
    final seconds:Float = total - minutes * 60;
    final whole:Int = Std.int(seconds);
    final millis:Int = Std.int((seconds - whole) * 1000);
    return '$minutes:${StringTools.lpad(Std.string(whole), '0', 2)}.${StringTools.lpad(Std.string(millis), '0', 3)}';
  }
}
#end
