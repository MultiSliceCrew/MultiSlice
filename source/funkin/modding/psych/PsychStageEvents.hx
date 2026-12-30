package funkin.modding.psych;

import flixel.FlxSprite;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import flixel.util.FlxTimer;
import funkin.play.PlayState;
import funkin.play.character.BaseCharacter;
import funkin.play.stage.Stage;

using StringTools;

class PsychStageEvents
{
  static final GLOW_COLORS:Array<Int> = [0xFF31A2FD, 0xFF31FD8C, 0xFFFB33F5, 0xFFFD4531, 0xFFFBA633];

  static var owner:Null<Stage> = null;

  static var spotlight:Null<PsychSpotlight> = null;

  static var glow:Null<PsychGlow> = null;

  static var ghouls:Null<FlxSprite> = null;

  static function prepare(stage:Stage):Void
  {
    if (owner == stage) return;
    owner = stage;
    spotlight = null;
    glow = null;
    ghouls = null;
  }

  static function place(stage:Stage, sprite:FlxSprite, zIndex:Int):Void
  {
    sprite.zIndex = zIndex;
    stage.add(sprite);
    stage.refresh();
  }

  static function lowest(stage:Stage):Int
  {
    var result:Int = 10000;
    for (character in [stage.getGirlfriend(), stage.getBoyfriend(), stage.getDad()])
      if (character != null) result = Std.int(Math.min(result, character.zIndex));
    return result == 10000 ? 0 : result;
  }

  static function highest(stage:Stage):Int
  {
    var result:Int = 0;
    for (character in [stage.getGirlfriend(), stage.getBoyfriend(), stage.getDad()])
      if (character != null) result = Std.int(Math.max(result, character.zIndex));
    return result;
  }

  public static function image(name:String):Null<flixel.graphics.FlxGraphic>
  {
    final path:Null<String> = PsychAssets.find('images/$name.png');
    return path != null ? FlxG.bitmap.add(path) : null;
  }

  static function flash(game:PlayState):Void
  {
    if (funkin.Preferences.flashingLights) game.camGame.flash(FlxColor.WHITE, 0.15, null, true);
    if (!funkin.Preferences.zoomCamera) return;
    game.camGame.zoom += 0.5;
    game.camHUD.zoom += 0.1;
  }

  public static function handle(game:PlayState, name:String, value1:String, value2:String):Bool
  {
    final stage:Null<Stage> = game.currentStage;
    if (stage == null) return false;
    prepare(stage);
    final parsed:Float = Std.parseFloat(value1.trim());
    final value:Int = Math.isNaN(parsed) ? 0 : Math.round(parsed);
    switch (name)
    {
      case 'Dadbattle Spotlight':
        if (value <= 0)
        {
          if (spotlight != null && spotlight.on)
          {
            spotlight.hide();
            game.currentCameraZoom -= 0.12;
          }
          return true;
        }
        if (spotlight == null)
        {
          spotlight = new PsychSpotlight();
          place(stage, spotlight.dark, lowest(stage) - 1);
          place(stage, spotlight.light, highest(stage) + 1);
          for (smoke in spotlight.smokes) place(stage, smoke, highest(stage) + 2);
        }
        if (!spotlight.on) game.currentCameraZoom += 0.12;
        spotlight.show(value > 2 ? stage.getBoyfriend() : stage.getDad());
      case 'Philly Glow':
        if (glow == null)
        {
          if (value <= 0) return true;
          glow = new PsychGlow();
          final base:Int = lowest(stage);
          place(stage, glow.dark, base - 3);
          place(stage, glow.gradient, base - 2);
        }
        final characters:Array<Null<BaseCharacter>> = [stage.getBoyfriend(), stage.getGirlfriend(), stage.getDad()];
        final street:Null<FlxSprite> = stage.getNamedProp('street');
        switch (value)
        {
          case 0:
            if (!glow.on) return true;
            flash(game);
            glow.setOn(false);
            for (character in characters) if (character != null) character.color = FlxColor.WHITE;
            if (street != null) street.color = FlxColor.WHITE;
          case 1:
            glow.index = FlxG.random.int(0, GLOW_COLORS.length - 1, [glow.index]);
            final color:FlxColor = GLOW_COLORS[glow.index];
            if (!glow.on)
            {
              flash(game);
              glow.setOn(true);
            }
            else if (funkin.Preferences.flashingLights) game.camGame.flash(FlxColor.fromRGB(color.red, color.green, color.blue, 64), 0.5, null, true);
            var tint:FlxColor = color;
            tint.saturation *= funkin.Preferences.flashingLights ? 0.75 : 0.5;
            for (character in characters) if (character != null) character.color = tint;
            glow.gradient.color = color;
            var dark:FlxColor = color;
            dark.brightness *= 0.5;
            if (street != null) street.color = dark;
          default:
            glow.gradient.bop();
            for (particle in glow.particles(GLOW_COLORS[Std.int(Math.max(0, glow.index))])) place(stage, particle, glow.gradient.zIndex);
        }
      case 'BG Freaks Expression':
        final freaks:Null<FlxSprite> = stage.getNamedProp('freaks');
        if (Std.isOfType(freaks, funkin.play.stage.Bopper))
        {
          final group:funkin.play.stage.Bopper = cast freaks;
          group.idleSuffix = group.idleSuffix == '-scared' ? '' : '-scared';
          group.dance(true);
        }
      case 'Trigger BG Ghouls':
        if (ghouls == null)
        {
          final atlas:Null<String> = PsychAssets.findAtlas(['weeb/bgGhouls']);
          if (atlas == null) return true;
          ghouls = new FlxSprite(-100, 190);
          ghouls.frames = flixel.graphics.frames.FlxAtlasFrames.fromSparrow('$atlas.png', openfl.utils.Assets.getText('$atlas.xml'));
          ghouls.animation.addByPrefix('glitch', 'BG freaks glitch instance', 24, false);
          ghouls.scrollFactor.set(0.9, 0.9);
          ghouls.setGraphicSize(Std.int(ghouls.width * Constants.PIXEL_ART_SCALE));
          ghouls.updateHitbox();
          ghouls.antialiasing = false;
          ghouls.animation.onFinish.add(_ -> if (ghouls != null) ghouls.visible = false);
          place(stage, ghouls, lowest(stage) - 1);
        }
        ghouls.visible = true;
        ghouls.animation.play('glitch', true);
      case 'Kill Henchmen':
        for (i in 1...6)
        {
          final dancer:Null<FlxSprite> = stage.getNamedProp('limoDancer$i');
          if (dancer == null || !dancer.visible) continue;
          final x:Float = dancer.x;
          final y:Float = dancer.y;
          FlxTween.tween(dancer, {x: x - 900, y: y + 700, angle: -180}, 0.7, {
            ease: FlxEase.quadIn,
            startDelay: i * 0.06,
            onComplete: _ ->
            {
              dancer.angle = 0;
              dancer.setPosition(x - 1800, y);
              FlxTween.tween(dancer, {x: x}, 2, {ease: FlxEase.quadOut, startDelay: 4});
            }
          });
        }
      default:
        return false;
    }
    return true;
  }
}

class PsychSpotlight
{
  public final dark:FlxSprite;

  public final light:FlxSprite;

  public final smokes:Array<FlxSprite> = [];

  public var on(default, null):Bool = false;

  public function new()
  {
    dark = new FlxSprite(-800, -400);
    dark.makeGraphic(1, 1, FlxColor.BLACK);
    dark.scale.set(FlxG.width * 2, FlxG.height * 2);
    dark.updateHitbox();
    dark.scrollFactor.set();
    dark.alpha = 0.25;
    light = new FlxSprite(400, -400);
    final beam = PsychStageEvents.image('spotlight');
    if (beam != null) light.loadGraphic(beam);
    else
      light.makeGraphic(400, 1000, 0x55FFFFFF);
    light.blend = ADD;
    light.alpha = 0.375;
    final smoke = PsychStageEvents.image('smoke');
    if (smoke != null) for (side in [-1, 1])
    {
      final sprite:FlxSprite = new FlxSprite(1550 * side + 200, 660 + FlxG.random.float(-20, 20), smoke);
      sprite.scrollFactor.set(1.2, 1.05);
      sprite.setGraphicSize(Std.int(sprite.width * FlxG.random.float(1.1, 1.22)));
      sprite.updateHitbox();
      sprite.velocity.x = -side * FlxG.random.float(15, 22);
      sprite.flipX = side > 0;
      sprite.blend = ADD;
      sprite.alpha = 0;
      smokes.push(sprite);
    }
    setVisible(false);
  }

  function setVisible(value:Bool):Void
  {
    dark.visible = value;
    light.visible = value;
    for (smoke in smokes) smoke.visible = value;
  }

  public function show(target:Null<BaseCharacter>):Void
  {
    on = true;
    setVisible(true);
    light.alpha = 0;
    new FlxTimer().start(0.12, _ -> if (on) light.alpha = 0.375);
    if (target != null) light.setPosition(target.getGraphicMidpoint().x - light.width / 2, target.y + target.height - light.height + 50);
    for (smoke in smokes)
    {
      FlxTween.cancelTweensOf(smoke, ['alpha']);
      FlxTween.tween(smoke, {alpha: 0.7}, 1.5, {ease: FlxEase.quadInOut});
    }
  }

  public function hide():Void
  {
    on = false;
    dark.visible = false;
    light.visible = false;
    for (smoke in smokes)
    {
      FlxTween.cancelTweensOf(smoke, ['alpha']);
      FlxTween.tween(smoke, {alpha: 0}, 0.7, {onComplete: _ -> if (!on) smoke.visible = false});
    }
  }
}

class PsychGlow
{
  public final dark:FlxSprite;

  public final gradient:PsychGlowGradient;

  public var on(default, null):Bool = false;

  public var index:Int = -1;

  public function new()
  {
    dark = new FlxSprite(FlxG.width * -0.5, FlxG.height * -0.5);
    dark.makeGraphic(1, 1, FlxColor.BLACK);
    dark.scale.set(FlxG.width * 2, FlxG.height * 2);
    dark.updateHitbox();
    dark.scrollFactor.set();
    gradient = new PsychGlowGradient();
    setOn(false);
  }

  public function setOn(value:Bool):Void
  {
    on = value;
    dark.visible = value;
    gradient.visible = value;
  }

  public function particles(color:FlxColor):Array<FlxSprite>
  {
    if (!on || funkin.Preferences.useLowQuality) return [];
    final count:Int = FlxG.random.int(8, 12);
    final width:Float = 2000 / count;
    return [
      for (row in 0...3)
        for (i in 0...count)
          new PsychGlowParticle(-400 + width * i + FlxG.random.float(-width / 5, width / 5), gradient.originalY + 200 + FlxG.random.float(0, 125) + row * 40, color)
    ];
  }
}

class PsychGlowGradient extends FlxSprite
{
  static final FULL_HEIGHT:Int = 400;

  public final originalY:Float = 225;

  final strength:Float;

  public function new()
  {
    super(-400, 225);
    strength = funkin.Preferences.flashingLights ? 1 : 0.7;
    final graphic = PsychStageEvents.image('philly/gradient');
    if (graphic != null) loadGraphic(graphic);
    else
      makeGraphic(1, 1, FlxColor.WHITE);
    scrollFactor.set(0, 0.75);
    bop();
  }

  public function bop():Void
  {
    setGraphicSize(2000, FULL_HEIGHT);
    updateHitbox();
    y = originalY;
    alpha = strength;
  }

  override public function update(elapsed:Float):Void
  {
    final next:Int = Math.round(height - 1000 * elapsed);
    if (next > 0 && alpha > 0)
    {
      setGraphicSize(2000, next);
      updateHitbox();
      y = originalY + (FULL_HEIGHT - height);
    }
    else
      alpha = 0;
    super.update(elapsed);
  }
}

class PsychGlowParticle extends FlxSprite
{
  var life:Float;

  final decay:Float;

  final size:Float;

  public function new(x:Float, y:Float, tint:FlxColor)
  {
    super(x, y);
    final graphic = PsychStageEvents.image('philly/particle');
    if (graphic != null) loadGraphic(graphic);
    else
      makeGraphic(8, 8, FlxColor.WHITE);
    color = tint;
    life = FlxG.random.float(0.6, 0.9);
    final flashing:Bool = funkin.Preferences.flashingLights;
    decay = FlxG.random.float(0.8, 1) * (flashing ? 1 : 0.5);
    alpha = flashing ? 1 : 0.5;
    size = FlxG.random.float(0.75, 1);
    scale.set(size, size);
    scrollFactor.set(FlxG.random.float(0.3, 0.75), FlxG.random.float(0.65, 0.75));
    velocity.set(FlxG.random.float(-40, 40), FlxG.random.float(-250, -175));
    acceleration.set(FlxG.random.float(-10, 10), 25);
  }

  override public function update(elapsed:Float):Void
  {
    life -= elapsed;
    if (life < 0)
    {
      alpha -= decay * elapsed;
      if (alpha <= 0) kill();
      else
        scale.set(size * alpha, size * alpha);
    }
    super.update(elapsed);
  }
}
