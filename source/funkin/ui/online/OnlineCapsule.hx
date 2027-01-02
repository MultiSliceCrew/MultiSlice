package funkin.ui.online;

#if sys
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.math.FlxPoint;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.util.FlxTimer;
import funkin.assets.Paths;
import funkin.ui.PixelatedIcon;
import funkin.ui.freeplay.CapsuleText;
import funkin.ui.freeplay.FreeplayStyle;
import funkin.ui.freeplay.SongMenuItem.CapsuleNumber;
import funkin.ui.online.OnlineState.OnlineEntry;

enum OnlineCapsuleSpot
{
  Outside;
  Body;
  Less;
  More;
}

class OnlineCapsule extends FlxSpriteGroup
{
  public static inline final SCALE:Float = 0.8;

  public static inline final STEP:Float = 132 * SCALE + 10;

  static inline final LEFT:Float = 66;

  static inline final RIGHT:Float = 548;

  static inline final TOP:Float = 12;

  static inline final BOTTOM:Float = 120;

  static inline final STRIP:Float = 80;

  static inline final VALUE_X:Float = 290;

  static inline final VALUE_WIDTH:Float = 236;

  static final INK:FlxColor = 0xFF21242E;

  public var id(default, null):String = '';

  public var changeable(default, null):Bool = false;

  final capsule:FlxSprite;

  final title:CapsuleText;

  final icon:PixelatedIcon;

  final digits:Array<CapsuleNumber> = [];

  final tag:FlxText;

  final value:FlxText;

  final less:FlxSprite;

  final more:FlxSprite;

  final badge:OnlineBadge;

  var label:String = '';

  var selected:Bool = false;

  var disabled:Bool = false;

  var tint:FlxColor = FlxColor.WHITE;

  var iconId:String = '';

  var popTimer:Null<FlxTimer> = null;

  public function new(?style:FreeplayStyle)
  {
    super();

    capsule = new FlxSprite();
    capsule.frames = Paths.getSparrowAtlas(style?.getCapsuleAssetKey() ?? 'ui/freeplay/interface/freeplay-capsule/capsule/capsule-bf');
    capsule.animation.addByPrefix('selected', 'mp3 capsule w backing0', 24);
    capsule.animation.addByPrefix('unselected', 'mp3 capsule w backing NOT SELECTED', 24);
    capsule.animation.play('unselected');
    capsule.scale.set(SCALE, SCALE);
    add(capsule);

    for (index in 0...2)
    {
      final digit:CapsuleNumber = new CapsuleNumber(466 + index * 30, 32, true, 0);
      digits.push(digit);
      add(digit);
    }

    tag = new FlxText(144, 90, 104, '', 17);
    tag.setFormat(Paths.font('ui/fonts/YoureGone-Regular', 'otf'), 17, INK);
    tag.wordWrap = false;
    add(tag);

    value = new FlxText(VALUE_X, 89, VALUE_WIDTH, '', 17);
    value.setFormat(Paths.font('ui/fonts/VCR OSD Mono'), 17, FlxColor.WHITE);
    value.wordWrap = false;
    add(value);

    less = arrow(VALUE_X - 16, true);
    more = arrow(VALUE_X + VALUE_WIDTH - 6, false);

    title = new CapsuleText(612 * 0.26, 45, 'Online', Std.int(40 * SCALE));
    if (style != null) title.applyStyle(style);
    title.clipWidth = 290;
    add(title);

    badge = new OnlineBadge('MS', 0, 0);
    badge.visible = false;
    add(badge);
    badge.x = x + 418;
    badge.y = y + 50;

    icon = new PixelatedIcon(160, 35);
    icon.visible = false;
    add(icon);
  }

  function arrow(x:Float, flip:Bool):FlxSprite
  {
    final sprite:FlxSprite = new FlxSprite(x, 88).loadGraphic(Paths.image('ui/freeplay/interface/mini-arrow').toFlxGraphicAsset());
    sprite.setGraphicSize(0, 16);
    sprite.updateHitbox();
    sprite.flipX = flip;
    sprite.visible = false;
    add(sprite);
    return sprite;
  }

  public function apply(entry:OnlineEntry):Void
  {
    id = entry.id;
    disabled = entry.disabled == true;
    changeable = entry.change != null && !disabled;
    tint = entry.accent ?? 0xFFFFE08A;

    if (entry.label != label)
    {
      label = entry.label;
      title.resetText();
      title.text = label.length > 0 ? label : ' ';
      if (selected && title.tooLong) title.initMove();
    }
    badge.visible = entry.badge != null;
    final clip:Int = badge.visible ? 245 : 290;
    if (title.clipWidth != clip) title.clipWidth = clip;

    final count:Int = entry.count ?? -1;
    for (index in 0...digits.length)
    {
      digits[index].visible = count >= 0;
      if (count >= 0) digits[index].digit = index == 0 ? Std.int(Math.min(count, 99) / 10) : Std.int(Math.min(count, 99)) % 10;
    }

    setText(tag, entry.tag ?? '');
    setText(value, fit(entry.value ?? ''));
    setIcon(entry.icon ?? '');
    restyle();
  }

  static function setText(text:FlxText, next:String):Void
  {
    if (text.text != next) text.text = next;
    text.visible = next.length > 0;
  }

  static function fit(text:String):String
  {
    final most:Int = Std.int(VALUE_WIDTH / 10.3);
    return text.length > most ? text.substr(0, most - 2) + '..' : text;
  }

  function setIcon(next:String):Void
  {
    if (next == iconId) return;
    iconId = next;
    if (next.length == 0)
    {
      icon.visible = false;
      return;
    }
    icon.visible = true;
    icon.setCharacter(next);
  }

  public function setSelected(next:Bool):Void
  {
    if (next == selected) return;
    selected = next;
    restyle();
    if (title.tooLong)
    {
      title.resetText();
      if (selected) title.initMove();
    }
  }

  function restyle():Void
  {
    final animation:String = selected ? 'selected' : 'unselected';
    if (capsule.animation.name != animation)
    {
      capsule.animation.play(animation, true);
      if (!Preferences.flashingLights) capsule.animation.stop();
    }
    capsule.offset.x = selected ? 0 : -5;
    title.alpha = disabled ? 0.35 : (selected ? 1 : 0.6);
    title.blurredText.visible = selected && !disabled && !badge.visible;
    value.color = disabled ? 0xFF6E6E7C : (selected ? tint : FlxColor.interpolate(0xFF8A8A98, tint, 0.3));
    less.visible = more.visible = selected && changeable;
    icon.alpha = selected ? 1 : 0.8;
  }

  public function confirm():Void
  {
    if (Preferences.flashingLights) title.flickerText();
    title.scale.set(1.7, 0.2);
    popTimer?.cancel();
    popTimer = new FlxTimer().start(1 / 24, _ ->
    {
      title.scale.set(0.4, 1.4);
      popTimer = new FlxTimer().start(2 / 24, _ -> title.scale.set(1, 1));
    });
    if (icon.visible && icon.animation.exists('confirm')) icon.animation.play('confirm');
  }

  public function nudge(direction:Int):Void
  {
    final sprite:FlxSprite = direction < 0 ? less : more;
    sprite.offset.x = -4 * direction;
    new FlxTimer().start(2 / 24, _ -> if (sprite.offset != null) sprite.offset.x = 0);
  }

  public function spotAt(point:FlxPoint):OnlineCapsuleSpot
  {
    final atX:Float = point.x - x;
    final atY:Float = point.y - y;
    if (atX < LEFT || atX > RIGHT || atY < TOP || atY > BOTTOM) return Outside;
    if (!changeable || atY < STRIP || atX < VALUE_X - 30) return Body;
    return atX < VALUE_X + VALUE_WIDTH / 2 ? Less : More;
  }

  override public function destroy():Void
  {
    popTimer?.cancel();
    popTimer = null;
    super.destroy();
  }
}

class OnlineBadge extends FlxSpriteGroup
{
  public function new(label:String, x:Float, y:Float)
  {
    super();
    final text:FlxText = new FlxText(0, 0, 0, label, 14);
    text.setFormat(Paths.font('ui/fonts/VCR OSD Mono'), 14, FlxColor.WHITE, CENTER);
    final back:FlxSprite = OnlineShapes.roundRect(text.width + 14, 22, 11, 0xFFE85FB4);
    add(back);
    text.x = 7;
    text.y = (22 - text.height) * 0.5;
    add(text);
    this.x = x;
    this.y = y;
  }
}
#end
