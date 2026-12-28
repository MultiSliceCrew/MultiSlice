package funkin.ui.debug.modchart;

#if FEATURE_HAXEUI
import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxFrame;
import flixel.graphics.frames.FlxImageFrame;
import funkin.play.modchart.ModchartEase;
import haxe.ui.components.Button;
import haxe.ui.components.DropDown;
import haxe.ui.components.Image;
import haxe.ui.containers.HBox;
import haxe.ui.containers.VBox;
import openfl.display.BitmapData;
import openfl.display.Shape;

/**
 * Chooses an ease by its family and its direction, and shows its curve.
 */
class ModchartEasePicker extends VBox
{
  static final DIRECTIONS:Array<String> = ['In', 'Out', 'InOut'];

  static final FAMILY_NAMES:Map<String, String> = [
    'linear' => 'Same speed', 'instant' => 'Instant', 'quad' => 'Quad', 'cube' => 'Cubic', 'quart' => 'Quart', 'quint' => 'Quint', 'sine' => 'Sine',
    'expo' => 'Expo', 'circ' => 'Circular', 'back' => 'Back (goes too far)', 'elastic' => 'Elastic', 'bounce' => 'Bounce', 'smoothStep' => 'Smooth step'
  ];

  static inline final CURVE_HEIGHT:Int = 74;

  public var ease(default, null):String = 'linear';

  public var onPick:Null<String->Void> = null;

  final families:DropDown;
  final directionRow:HBox;
  final directionButtons:Array<Button> = [];
  final curve:Image;
  final curveWidth:Int;
  var picture:Null<BitmapData> = null;
  var shown:Null<FlxGraphic> = null;
  var syncing:Bool = false;

  public function new(width:Float)
  {
    super();
    percentWidth = 100;
    curveWidth = Std.int(width);
    final names:Array<String> = [];
    for (name in ModchartEase.list())
    {
      final family:String = familyOf(name);
      if (!names.contains(family)) names.push(family);
    }
    families = new DropDown();
    families.percentWidth = 100;
    for (name in names) families.dataSource.add({id: name, text: FAMILY_NAMES.get(name) ?? name});
    families.selectedIndex = 0;
    families.onChange = _ -> if (!syncing && families.selectedItem != null) choose(families.selectedItem.id, directionOf(ease));
    funkin.ui.haxeui.HaxeUITouch.applyTouchSize(families);
    addComponent(families);

    directionRow = EditorUI.row();
    for (direction in DIRECTIONS)
    {
      final button:Button = EditorUI.toggle(switch (direction)
      {
        case 'In': 'Starts slow';
        case 'Out': 'Ends slow';
        default: 'Both';
      }, () -> choose(familyOf(ease), direction));
      button.customStyle.fontSize = 12;
      directionButtons.push(button);
      directionRow.addComponent(button);
    }
    EditorUI.shareWidth(directionButtons, width);
    addComponent(directionRow);

    curve = new Image();
    curve.width = curveWidth;
    curve.height = CURVE_HEIGHT;
    addComponent(curve);
    showEase('linear');
  }

  static function familyOf(name:String):String
  {
    for (direction in ['InOut', 'Out', 'In'])
      if (name.length > direction.length && StringTools.endsWith(name, direction)) return name.substr(0, name.length - direction.length);
    return name;
  }

  static function directionOf(name:String):String
  {
    for (direction in ['InOut', 'Out', 'In'])
      if (name.length > direction.length && StringTools.endsWith(name, direction)) return direction;
    return 'InOut';
  }

  function choose(family:String, direction:String):Void
  {
    final names:Array<String> = ModchartEase.list();
    final name:String = names.contains('$family$direction') ? '$family$direction' : family;
    if (name == ease) return;
    showEase(name);
    if (onPick != null) onPick(name);
  }

  public function showEase(name:String):Void
  {
    final changed:Bool = name != ease || picture == null;
    ease = name;
    syncing = true;
    EditorUI.select(families, familyOf(name));
    syncing = false;
    final turns:Bool = familyOf(name) != name;
    directionRow.hidden = !turns;
    for (index => button in directionButtons) EditorUI.setOn(button, turns && DIRECTIONS[index] == directionOf(name));
    if (changed) paint();
  }

  function paint():Void
  {
    final scale:Int = 2;
    final width:Int = curveWidth * scale;
    final height:Int = CURVE_HEIGHT * scale;
    final shape:Shape = new Shape();
    final g = shape.graphics;
    g.beginFill(0x171A21);
    g.drawRoundRect(0, 0, width, height, 12);
    g.endFill();
    final left:Float = 12 * scale;
    final right:Float = width - 12 * scale;
    final top:Float = 16 * scale;
    final bottom:Float = height - 16 * scale;
    g.lineStyle(scale, 0x343B4A);
    for (line in [top, bottom])
    {
      g.moveTo(left, line);
      g.lineTo(right, line);
    }
    final value = ModchartEase.get(ease);
    g.lineStyle(2.5 * scale, 0x5CC8FF);
    if (ease == 'instant')
    {
      g.moveTo(left, bottom);
      g.lineTo(left, top);
      g.lineTo(right, top);
    }
    else
    {
      g.moveTo(left, bottom - (bottom - top) * value(0));
      for (point in 1...61) g.lineTo(left + (right - left) * point / 60, bottom - (bottom - top) * value(point / 60));
    }
    g.lineStyle();
    g.beginFill(0xFFFFFF);
    g.drawCircle(left, bottom, 3 * scale);
    g.drawCircle(right, top, 3 * scale);
    g.endFill();

    final next:BitmapData = new BitmapData(width, height, true, 0);
    next.draw(shape, null, null, null, null, true);
    final before:Null<FlxGraphic> = shown;
    picture = next;
    shown = FlxGraphic.fromBitmapData(next, true, null, false);
    shown.persist = true;
    final frame:FlxFrame = FlxImageFrame.fromGraphic(shown).frame;
    curve.resource = frame;
    if (before != null) haxe.ui.Toolkit.callLater(() -> before.destroy());
  }
}
#end
