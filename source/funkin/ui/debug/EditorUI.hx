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
import haxe.ui.events.MouseEvent;

class EditorUI
{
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
    if (onChange != null) result.onChange = _ -> onChange(result.selected);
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

  public static function dropDown(ids:Array<String>, searchable:Bool = false):DropDown
  {
    final result:DropDown = new DropDown();
    result.percentWidth = 100;
    result.searchable = searchable;
    setItems(result, ids);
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
    result.addComponent(label(text, labelWidth));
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
