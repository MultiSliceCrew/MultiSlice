package funkin.ui.debug;

#if FEATURE_HAXEUI
import funkin.assets.Paths;
import haxe.ui.components.Button;
import haxe.ui.components.Spacer;
import haxe.ui.components.VerticalRule;
import haxe.ui.containers.HBox;

private typedef ToolbarEntry =
{
  button:Button,
  ?enabled:Void->Bool,
  ?active:Void->Bool,
  ?text:Void->String,
  ?icon:Void->String,
  ?shownIcon:String
}

private typedef ToolbarSize =
{
  button:Button,
  share:Float
}

/**
 * A row of icon buttons for the editors. The buttons shrink together when the screen is narrow, and `sync` keeps them as the
 * editor is.
 */
class EditorToolbar extends HBox
{
  public static inline final HEIGHT:Int = #if FEATURE_TOUCH_CONTROLS 50 #else 38 #end;

  static inline final BUTTON_WIDTH:Float = #if FEATURE_TOUCH_CONTROLS 46 #else 32 #end;

  static inline final GAP:Float = 2;

  static final ICONS:String = 'ui/editors/chart-editor/icons/';

  final entries:Array<ToolbarEntry> = [];

  final sizes:Array<ToolbarSize> = [];

  var rules:Int = 0;

  var fitted:Float = -1;

  /**
   * Whether it is the bar at the top of the screen, which leaves room for the debug display and fills the whole width.
   */
  final atTop:Bool;

  public function new(atTop:Bool = true)
  {
    super();
    this.atTop = atTop;
    height = HEIGHT;
    if (!atTop) return;
    styleNames = 'toolbar';
    percentWidth = 100;
  }

  public static function picture(name:String):haxe.ui.util.Variant
  {
    return Paths.file(ICONS + name, 'png').toString();
  }

  function run(action:Void->Void):Void
  {
    action();
    sync();
  }

  function makeButton(name:String, tooltip:String, share:Float = 1):Button
  {
    final button:Button = new Button();
    button.allowFocus = false;
    button.styleNames = 'toolbarButton';
    button.tooltip = tooltip;
    button.verticalAlign = 'center';
    button.icon = picture(name);
    button.height = HEIGHT - 8;
    sizes.push({button: button, share: share});
    addComponent(button);
    return button;
  }

  public function addButton(name:String, tooltip:String, action:Void->Void, ?enabled:Void->Bool):Button
  {
    final button:Button = makeButton(name, tooltip);
    button.onClick = _ -> run(action);
    if (enabled != null) entries.push({button: button, enabled: enabled});
    return button;
  }

  public function addToggle(name:String, tooltip:String, active:Void->Bool, action:Bool->Void):Button
  {
    final button:Button = makeButton(name, tooltip);
    button.onClick = _ -> run(() -> action(!active()));
    entries.push({button: button, active: active});
    return button;
  }

  /**
   * A button whose icon changes, like play and pause.
   */
  public function addChanging(icon:Void->String, tooltip:String, action:Void->Void):Button
  {
    final first:String = icon();
    final button:Button = makeButton(first, tooltip);
    button.onClick = _ -> run(action);
    entries.push({button: button, icon: icon, shownIcon: first});
    return button;
  }

  public function addStepper(name:String, tooltip:String, text:Void->String, less:Void->Void, more:Void->Void, reset:Void->Void):Void
  {
    final minus:Button = makeButton('minus', tooltip, 0.7);
    minus.addClass('toolbarStep');
    minus.onClick = _ -> run(less);
    final value:Button = makeButton(name, tooltip, 2.3);
    value.addClass('toolbarValue');
    value.onClick = _ -> run(reset);
    value.onRightClick = _ -> run(less);
    entries.push({button: value, text: text});
    final plus:Button = makeButton('plus', tooltip, 0.7);
    plus.addClass('toolbarStep');
    plus.onClick = _ -> run(more);
  }

  public function addRule():Void
  {
    final rule:VerticalRule = new VerticalRule();
    rule.height = 20;
    rule.verticalAlign = 'center';
    addComponent(rule);
    rules++;
  }

  /**
   * Sends what is added after this to the right.
   */
  public function addSpace():Void
  {
    final space:Spacer = new Spacer();
    space.percentWidth = 100;
    addComponent(space);
  }

  function fit():Void
  {
    final room:Float = atTop ? FlxG.width - paddingLeft : Math.POSITIVE_INFINITY;
    if (room == fitted) return;
    fitted = room;
    var shares:Float = 0;
    for (size in sizes)
      shares += size.share;
    final free:Float = room - (sizes.length + rules + 1) * GAP - rules * 3 - 12;
    final unit:Float = Math.min(BUTTON_WIDTH, free / shares);
    for (size in sizes)
      size.button.width = Math.floor(unit * size.share);
  }

  public function sync():Void
  {
    if (atTop)
    {
      final space:Null<Float> = Main.debugDisplay?.compact == true ? null : Main.debugDisplayPadding();
      final left:Float = space ?? 6;
      if (paddingLeft != left) paddingLeft = left;
    }
    fit();
    for (entry in entries)
    {
      final button:Button = entry.button;
      if (entry.enabled != null)
      {
        final off:Bool = !entry.enabled();
        if (button.disabled != off) button.disabled = off;
      }
      if (entry.active != null)
      {
        final on:Bool = entry.active();
        if (button.hasClass('toolbarOn') != on)
        {
          if (on) button.addClass('toolbarOn');
          else
            button.removeClass('toolbarOn');
        }
      }
      if (entry.icon != null)
      {
        final icon:String = entry.icon();
        if (icon != entry.shownIcon)
        {
          entry.shownIcon = icon;
          button.icon = picture(icon);
        }
      }
      if (entry.text != null)
      {
        final text:String = entry.text();
        if (button.text != text) button.text = text;
      }
    }
  }
}
#end
