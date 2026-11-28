package funkin.play.cutscene.custom;

import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.math.FlxPoint;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.audio.FunkinSound;
import funkin.play.character.BaseCharacter;
import funkin.play.cutscene.custom.CutsceneData.CutsceneEventData;
import funkin.play.cutscene.custom.CutsceneData.CutsceneFileData;
import funkin.play.modchart.ModchartEase;

class CutsceneContext
{
  public var getTarget:String->Null<FlxSprite> = _ -> null;

  public var getFocus:Void->FlxPoint = () -> FlxPoint.get();

  public var setFocus:Float->Float->Void = (_, _) -> {};

  public var getZoom:Void->Float = () -> 1.0;

  public var setZoom:Float->Void = _ -> {};

  public var gameCamera:Null<FlxCamera> = null;

  public var overlayCamera:Null<FlxCamera> = null;

  public var addOverlay:FlxBasic->Void = _ -> {};

  public var removeOverlay:FlxBasic->Void = _ -> {};

  public var allowSideEffects:Bool = true;

  public var overlayScrollFactor:Float = 0;

  public function new() {}
}

private typedef ActiveTween =
{
  var event:CutsceneEventData;
  var from:Array<Float>;
  var to:Array<Float>;
  var apply:Array<Float>->Void;
}

private typedef TargetSnapshot =
{
  var sprite:FlxSprite;
  var x:Float;
  var y:Float;
  var alpha:Float;
  var visible:Bool;
}

class CutscenePlayer extends FlxBasic
{
  public var data(default, null):CutsceneFileData;

  public var time(default, null):Float = 0;

  public var playing(default, null):Bool = false;

  public var finished(default, null):Bool = false;

  public var onComplete:Null<Void->Void> = null;

  final context:CutsceneContext;

  var nextEvent:Int = 0;

  var tweens:Array<ActiveTween> = [];

  var snapshots:Array<TargetSnapshot> = [];

  var focusSnapshot:Null<FlxPoint> = null;

  var zoomSnapshot:Float = 1;

  var overlay:FlxSprite;

  var subtitle:FlxText;

  var subtitleUntil:Float = -1;

  var initialized:Bool = false;

  public function new(data:CutsceneFileData, context:CutsceneContext)
  {
    super();
    this.data = data;
    this.context = context;

    overlay = new FlxSprite().makeGraphic(1, 1, FlxColor.WHITE);
    if (context.overlayScrollFactor == 0)
    {
      overlay.setGraphicSize(FlxG.width * 2, FlxG.height * 2);
      overlay.updateHitbox();
      overlay.screenCenter();
    }
    else
    {
      overlay.setGraphicSize(FlxG.width, FlxG.height);
      overlay.updateHitbox();
      overlay.setPosition(0, 0);
    }
    overlay.scrollFactor.set(context.overlayScrollFactor, context.overlayScrollFactor);
    overlay.alpha = 0;
    overlay.color = FlxColor.BLACK;

    subtitle = new FlxText(0, FlxG.height - 140, FlxG.width, '', 32);
    subtitle.setFormat(funkin.assets.Paths.font('ui/fonts/VCR OSD Mono'), 32, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
    subtitle.borderSize = 2;
    subtitle.scrollFactor.set(context.overlayScrollFactor, context.overlayScrollFactor);
    subtitle.visible = false;

    if (context.overlayCamera != null)
    {
      overlay.cameras = [context.overlayCamera];
      subtitle.cameras = [context.overlayCamera];
    }
    context.addOverlay(overlay);
    context.addOverlay(subtitle);
  }

  public function setData(newData:CutsceneFileData):Void
  {
    data = newData;
    CutsceneData.sortEvents(data);
  }

  function captureInitialState():Void
  {
    initialized = true;
    snapshots = [];
    final names:Array<String> = [];
    for (event in data.events)
    {
      if (event.target != null && !names.contains(event.target)) names.push(event.target);
    }
    for (name in CutsceneData.TARGETS)
    {
      if (!names.contains(name)) names.push(name);
    }
    for (name in names)
    {
      final sprite:Null<FlxSprite> = context.getTarget(name);
      if (sprite == null) continue;
      if (snapshots.exists(s -> s.sprite == sprite)) continue;
      snapshots.push({sprite: sprite, x: sprite.x, y: sprite.y, alpha: sprite.alpha, visible: sprite.visible});
    }
    focusSnapshot = context.getFocus();
    zoomSnapshot = context.getZoom();
  }

  public function recapture():Void
  {
    initialized = false;
  }

  function restoreInitialState():Void
  {
    for (snapshot in snapshots)
    {
      if (snapshot.sprite == null || !snapshot.sprite.exists) continue;
      snapshot.sprite.setPosition(snapshot.x, snapshot.y);
      snapshot.sprite.alpha = snapshot.alpha;
      snapshot.sprite.visible = snapshot.visible;
    }
    if (focusSnapshot != null) context.setFocus(focusSnapshot.x, focusSnapshot.y);
    context.setZoom(zoomSnapshot);
    overlay.alpha = 0;
    subtitle.visible = false;
    subtitleUntil = -1;
  }

  public function start():Void
  {
    if (!initialized) captureInitialState();
    finished = false;
    playing = true;
    if (time == 0 && nextEvent == 0) processEvents(true);
  }

  public function pause():Void
  {
    playing = false;
  }

  public function stop():Void
  {
    playing = false;
    seek(0);
  }

  public function seek(target:Float):Void
  {
    if (!initialized) captureInitialState();
    restoreInitialState();
    tweens = [];
    nextEvent = 0;
    finished = false;
    time = Math.max(0, target);
    processEvents(false);
    updateTweens();
    updateSubtitle();
  }

  public function skip():Void
  {
    seek(data.length);
    finish();
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (!playing) return;

    time += elapsed;
    processEvents(true);
    updateTweens();
    updateSubtitle();

    if (time >= data.length && tweens.length == 0 && nextEvent >= data.events.length) finish();
  }

  function finish():Void
  {
    if (finished) return;
    playing = false;
    finished = true;
    subtitle.visible = false;
    if (onComplete != null) onComplete();
  }

  function processEvents(live:Bool):Void
  {
    while (nextEvent < data.events.length && data.events[nextEvent].time <= time)
    {
      beginEvent(data.events[nextEvent], live && context.allowSideEffects);
      nextEvent++;
    }
  }

  function findTarget(name:Null<String>):Null<FlxSprite>
  {
    if (name == null || name == '') return null;
    return context.getTarget(name);
  }

  function beginEvent(event:CutsceneEventData, live:Bool):Void
  {
    switch (event.type)
    {
      case 'camera_focus':
        final from:FlxPoint = context.getFocus();
        var toX:Float = event.x ?? 0;
        var toY:Float = event.y ?? 0;
        final target:Null<FlxSprite> = findTarget(event.target);
        if (target != null)
        {
          if (Std.isOfType(target, BaseCharacter))
          {
            final character:BaseCharacter = cast target;
            toX = character.cameraFocusPoint.x + (event.x ?? 0);
            toY = character.cameraFocusPoint.y + (event.y ?? 0);
          }
          else
          {
            final mid:FlxPoint = target.getMidpoint();
            toX = mid.x + (event.x ?? 0);
            toY = mid.y + (event.y ?? 0);
            mid.put();
          }
        }
        addTween(event, [from.x, from.y], [toX, toY], values -> context.setFocus(values[0], values[1]));
        from.put();

      case 'camera_zoom':
        addTween(event, [context.getZoom()], [event.value ?? 1], values -> context.setZoom(values[0]));

      case 'camera_shake':
        if (live && context.gameCamera != null) context.gameCamera.shake(event.value ?? 0.01, Math.max(0.01, event.duration ?? 0.5));

      case 'play_anim':
        final target:Null<FlxSprite> = findTarget(event.target);
        if (target == null || event.anim == null) return;
        if (Std.isOfType(target, funkin.play.stage.Bopper))
        {
          final bopper:funkin.play.stage.Bopper = cast target;
          bopper.playAnimation(event.anim, event.flag == true);
        }
        else if (target.animation.exists(event.anim))
        {
          target.animation.play(event.anim, event.flag == true);
        }

      case 'move':
        final target:Null<FlxSprite> = findTarget(event.target);
        if (target == null) return;
        final toX:Float = event.flag == true ? target.x + (event.x ?? 0) : (event.x ?? target.x);
        final toY:Float = event.flag == true ? target.y + (event.y ?? 0) : (event.y ?? target.y);
        addTween(event, [target.x, target.y], [toX, toY], values -> target.setPosition(values[0], values[1]));

      case 'alpha':
        final target:Null<FlxSprite> = findTarget(event.target);
        if (target == null) return;
        addTween(event, [target.alpha], [event.value ?? 1], values -> target.alpha = values[0]);

      case 'visible':
        final target:Null<FlxSprite> = findTarget(event.target);
        if (target != null) target.visible = event.flag == true;

      case 'fade':
        overlay.color = parseColor(event.color, FlxColor.BLACK);
        addTween(event, [overlay.alpha], [event.value ?? 1], values -> overlay.alpha = values[0]);

      case 'flash':
        if (live && context.overlayCamera != null) context.overlayCamera.flash(parseColor(event.color, FlxColor.WHITE), Math.max(0.01, event.duration ?? 0.5), null, true);

      case 'text':
        subtitle.text = event.text ?? '';
        subtitle.color = parseColor(event.color == '#000000' ? '#FFFFFF' : event.color, FlxColor.WHITE);
        subtitle.visible = subtitle.text.length > 0;
        subtitleUntil = event.time + Math.max(0.1, event.duration ?? 2);

      case 'sound':
        if (live && event.path != null && event.path != '') FunkinSound.playOnce(Paths.sound(event.path), event.value ?? 1);

      case 'music':
        if (live && event.path != null && event.path != '')
        {
          FunkinSound.playMusic(event.path, {
            startingVolume: event.value ?? 1,
            overrideExisting: true,
            restartTrack: true
          });
        }

      case 'script':
        if (live && event.target != null && event.anim != null) funkin.modding.MultiSlice.callScript(event.target, event.anim, []);

      default:
    }
  }

  function addTween(event:CutsceneEventData, from:Array<Float>, to:Array<Float>, apply:Array<Float>->Void):Void
  {
    final duration:Float = event.duration ?? 0;
    if (duration <= 0 || event.ease == 'instant')
    {
      apply(to);
      return;
    }
    tweens.push({
      event: event,
      from: from,
      to: to,
      apply: apply
    });
  }

  function updateTweens():Void
  {
    var i:Int = 0;
    while (i < tweens.length)
    {
      final tween:ActiveTween = tweens[i];
      final duration:Float = Math.max(0.0001, tween.event.duration ?? 0);
      final progress:Float = Math.min(1, Math.max(0, (time - tween.event.time) / duration));
      final eased:Float = ModchartEase.get(tween.event.ease)(progress);
      tween.apply([for (j in 0...tween.to.length) tween.from[j] + (tween.to[j] - tween.from[j]) * eased]);
      if (progress >= 1) tweens.splice(i, 1);
      else
        i++;
    }
  }

  function updateSubtitle():Void
  {
    if (subtitle.visible && subtitleUntil >= 0 && time >= subtitleUntil) subtitle.visible = false;
  }

  static function parseColor(value:Null<String>, fallback:FlxColor):FlxColor
  {
    if (value == null || value == '') return fallback;
    final parsed:Null<FlxColor> = FlxColor.fromString(value);
    return parsed ?? fallback;
  }

  override public function destroy():Void
  {
    context.removeOverlay(overlay);
    context.removeOverlay(subtitle);
    overlay.destroy();
    subtitle.destroy();
    tweens = [];
    snapshots = [];
    focusSnapshot?.put();
    focusSnapshot = null;
    super.destroy();
  }
}
