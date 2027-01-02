package funkin.ui.gamebanana;

#if (FEATURE_ONE_CLICK_INSTALL && sys)
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.ui.FlxFocusGroup;
import flixel.ui.FlxPanel;
import flixel.util.FlxColor;
import flixel.util.FlxDirection;

class GameBananaPicker extends FlxSpriteGroup
{
  static final ROW:Float = 52;

  public final focus:FlxFocusGroup<GameBananaButton> = new FlxFocusGroup();

  final buttons:Array<GameBananaButton> = [];

  final panel:FlxPanel;

  final onPick:Null<Int>->Void;

  public function new(title:String, names:Array<String>, chosen:Int, accent:FlxColor, onPick:Null<Int>->Void,
    message:String = '')
  {
    super();
    this.onPick = onPick;

    final maxRows:Int = 10;
    final columns:Int = Std.int(Math.max(1, Math.ceil(names.length / maxRows)));
    final rows:Int = Math.ceil(names.length / columns);
    final itemWidth:Float = Math.min(columns == 1 ? (message.length > 0 ? 520 : 360) : 260, (FlxG.width - 100) / columns);
    final width:Float = columns * itemWidth + (columns - 1) * 8 + 48;
    final note = message.length == 0 ? null : GameBananaTheme.text(0, 0, width - 48, 15, GameBananaTheme.MUTED);
    if (note != null) note.text = message;
    final top:Float = note == null ? 66 : 66 + note.height + 12;
    final height:Float = Math.min(FlxG.height - 20, rows * ROW + top + 26);
    final x:Float = (FlxG.width - width) / 2;
    final y:Float = (FlxG.height - height) / 2;

    final shade:FlxSprite = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
    shade.setGraphicSize(FlxG.width, FlxG.height);
    shade.updateHitbox();
    add(shade);
    panel = new FlxPanel(x, y, width, height, 18, GameBananaTheme.PANEL);
    panel.setBorder(2, GameBananaTheme.LINE).setShadow(30, 0xB0000000, 0, 10);
    add(panel);
    final heading = GameBananaTheme.text(x + 24, y + 20, width - 48, 22, GameBananaTheme.TEXT, true);
    heading.text = title;
    add(heading);
    if (note != null)
    {
      note.setPosition(x + 24, y + 56);
      add(note);
    }

    for (index in 0...names.length)
    {
      final column:Int = Std.int(index / rows);
      final button:GameBananaButton = new GameBananaButton(Std.string(index), x + 24 + column * (itemWidth + 8), y + top + (index % rows) * ROW, itemWidth, ROW - 8,
        names[index], null, false, 16, accent);
      button.chosen = index == chosen;
      button.onPress = () -> onPick(index);
      buttons.push(button);
      add(button);
      focus.add(button);
    }
    focus.onFocus.add((next, previous) ->
    {
      if (previous != null) previous.focused = false;
      if (next != null) next.focused = true;
    });
    if (chosen >= 0 && chosen < buttons.length) focus.focus(buttons[chosen]);

    scrollFactor.set();
    directAlpha = false;
    shade.alpha = 0;
    FlxTween.tween(shade, {alpha: 0.6}, 0.15);
    for (member in members)
    {
      if (member == shade) continue;
      final target:Float = member.y;
      member.y += 24;
      FlxTween.tween(member, {y: target}, 0.22, {ease: FlxEase.quartOut});
    }
  }

  public function move(direction:FlxDirection):Void
  {
    if (focus.move(direction)) GameBananaTheme.playMove();
  }

  public function cancel():Void
  {
    onPick(null);
  }

  public function accept():Void
  {
    if (focus.current != null) focus.current.press();
  }

  public function hover(x:Float, y:Float):Void
  {
    final button:Null<GameBananaButton> = focus.itemAt(x, y);
    if (button != null && focus.focus(button)) GameBananaTheme.playMove();
  }

  public function tap(x:Float, y:Float):Void
  {
    final button:Null<GameBananaButton> = focus.itemAt(x, y);
    if (button != null) button.press();
    else if (x < panel.x || y < panel.y || x > panel.x + panel.width || y > panel.y + panel.height) onPick(null);
  }

  override public function destroy():Void
  {
    focus.destroy();
    super.destroy();
  }
}
#end
