package funkin.ui.debug.cutscene;

#if FEATURE_HAXEUI
import flixel.FlxCamera;
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.group.FlxGroup;
import flixel.math.FlxPoint;
import flixel.util.FlxColor;
import funkin.data.character.CharacterRegistry;
import funkin.data.stage.StageRegistry;
import funkin.graphics.FunkinCamera;
import funkin.modding.events.ScriptEvent;
import funkin.modding.events.ScriptEventDispatcher;
import funkin.play.character.BaseCharacter;
import funkin.play.character.BaseCharacter.CharacterType;
import funkin.play.cutscene.custom.CutsceneData;
import funkin.play.cutscene.custom.CutsceneData.CutsceneEventData;
import funkin.play.cutscene.custom.CutsceneData.CutsceneFileData;
import funkin.play.cutscene.custom.CutscenePlayer;
import funkin.play.stage.Stage;

class CutscenePreview extends FlxGroup
{
  static inline final BEAT_INTERVAL:Float = 0.6;

  static inline final SNAP:Float = 10;

  static final PATH_COLOR:FlxColor = 0xFFFFC94D;

  public var stage(default, null):Null<Stage> = null;

  public var player(default, null):Null<CutscenePlayer> = null;

  public var time(get, never):Float;

  inline function get_time():Float return player?.time ?? 0;

  public var playing(get, never):Bool;

  inline function get_playing():Bool return player?.playing == true;

  public var showGuides:Bool = true;

  public var x(default, null):Float = 0;
  public var y(default, null):Float = 0;
  public var width(default, null):Float = 1280;
  public var height(default, null):Float = 720;

  final editor:CutsceneEditorState;
  final camScene:FunkinCamera;
  final camOverlay:FunkinCamera;
  final scene:FlxGroup = new FlxGroup();
  final overlays:FlxGroup = new FlxGroup();
  final canvas:EditorCanvas = new EditorCanvas();
  final labels:EditorLabels = new EditorLabels();
  final focus:FlxObject = new FlxObject(0, 0, 1, 1);
  final context:CutsceneContext = new CutsceneContext();
  var stageZoom:Float = 1;
  var fit:Float = 1;
  var beatTimer:Float = 0;

  var dragging:Bool = false;
  var dragged:Bool = false;
  var lastX:Float = 0;
  var lastY:Float = 0;
  var pressX:Float = 0;
  var pressY:Float = 0;
  var startX:Float = 0;
  var startY:Float = 0;

  public function new(editor:CutsceneEditorState, camScene:FunkinCamera, camOverlay:FunkinCamera, camCanvas:FlxCamera)
  {
    super();
    this.editor = editor;
    this.camScene = camScene;
    this.camOverlay = camOverlay;
    canvas.cameras = [camCanvas];
    labels.cameras = [camCanvas];
    add(focus);
    add(scene);
    add(overlays);
    add(canvas);
    add(labels);

    context.getTarget = findTarget;
    context.getFocus = () -> FlxPoint.get(focus.x, focus.y);
    context.setFocus = (toX, toY) -> focus.setPosition(toX, toY);
    context.getZoom = () -> stageZoom;
    context.setZoom = value -> stageZoom = value;
    context.gameCamera = camScene;
    context.overlayCamera = camOverlay;
    context.overlayScrollFactor = 1;
    context.addOverlay = basic -> overlays.add(basic);
    context.removeOverlay = basic -> overlays.remove(basic, true);
  }

  public function setArea(left:Float, top:Float, areaWidth:Float, areaHeight:Float):Void
  {
    fit = Math.max(0.05, Math.min(areaWidth / FlxG.width, areaHeight / FlxG.height));
    width = Math.floor(FlxG.width * fit);
    height = Math.floor(FlxG.height * fit);
    x = Math.floor(left + (areaWidth - width) / 2);
    y = Math.floor(top + (areaHeight - height) / 2);
    for (camera in [(camScene : FlxCamera), camOverlay])
    {
      camera.setPosition(x, y);
      camera.setSize(Std.int(width), Std.int(height));
    }
    camOverlay.zoom = fit;
    camOverlay.scroll.set((FlxG.width - width) / 2, (FlxG.height - height) / 2);
  }

  public function findTarget(name:String):Null<FlxSprite>
  {
    final current:Null<Stage> = stage;
    if (current == null) return null;
    return switch (CutsceneEvents.targetId(name))
    {
      case 'bf': current.getBoyfriend();
      case 'dad': current.getDad();
      case 'gf': current.getGirlfriend();
      case other: current.getNamedProp(other);
    };
  }

  public function targets():Array<String>
  {
    final result:Array<String> = CutsceneData.TARGETS.copy();
    final current:Null<Stage> = stage;
    if (current == null) return result;
    @:privateAccess
    final names:Array<String> = [for (name in current.namedProps.keys()) name];
    names.sort(Reflect.compare);
    return result.concat(names);
  }

  public function animationsOf(target:String):Array<String>
  {
    final names:Array<String> = findTarget(target)?.animation?.getNameList() ?? [];
    names.sort(Reflect.compare);
    return names;
  }

  public function rebuild(data:CutsceneFileData):Void
  {
    final before:Float = time;
    clearScene();

    try
    {
      stage = StageRegistry.instance.fetchEntry(data.stage);
    }
    catch (e:Dynamic)
    {
      stage = null;
    }

    final current:Null<Stage> = stage;
    if (current == null) editor.setStatus('The stage ${data.stage} could not be opened.');
    else
    {
      current.revive();
      current.cameras = [camScene];
      scene.add(current);
      try
      {
        current.onCreate(null);
      }
      catch (e:Dynamic)
      {
        editor.setStatus('The script of the stage failed: $e');
      }
      addCharacter(current, data.characters.girlfriend, GF);
      addCharacter(current, data.characters.player, BF);
      addCharacter(current, data.characters.opponent, DAD);
      try
      {
        current.resetStage();
      }
      catch (e:Dynamic) {}
      current.refresh();
      stageZoom = current.camZoom;
    }

    final dad:Null<BaseCharacter> = current?.getDad();
    final bf:Null<BaseCharacter> = current?.getBoyfriend();
    if (dad != null && bf != null) focus.setPosition((dad.cameraFocusPoint.x + bf.cameraFocusPoint.x) / 2, (dad.cameraFocusPoint.y + bf.cameraFocusPoint.y) / 2);
    else if (bf != null || dad != null) focus.setPosition((bf ?? dad).cameraFocusPoint.x, (bf ?? dad).cameraFocusPoint.y);
    else
      focus.setPosition(FlxG.width / 2, FlxG.height / 2);

    final created:CutscenePlayer = new CutscenePlayer(data, context);
    created.catchUpMusic = true;
    player = created;
    seek(Math.min(before, data.length));
  }

  function clearScene():Void
  {
    pause();
    player?.destroy();
    player = null;
    final old:Null<Stage> = stage;
    stage = null;
    if (old == null) return;
    try
    {
      ScriptEventDispatcher.callEvent(old, new ScriptEvent(DESTROY, false));
    }
    catch (e:Dynamic) {}
    scene.remove(old, true);
    old.active = true;
    old.kill();
  }

  function addCharacter(target:Stage, id:String, type:CharacterType):Void
  {
    if (id == null || id == '' || id == 'none') return;
    var character:Null<BaseCharacter> = null;
    try
    {
      character = CharacterRegistry.instance.fetchEntry(id);
    }
    catch (e:Dynamic) {}
    if (character == null)
    {
      editor.setStatus('The character $id could not be opened.');
      return;
    }
    character.currentStage = target;
    try
    {
      character.onCreate(null);
    }
    catch (e:Dynamic) {}
    target.addCharacter(character, type);
    character.cameras = [camScene];
    character.dance(true);
  }

  public function showChanges(data:CutsceneFileData):Void
  {
    player?.setData(data);
    seek(time);
  }

  public function seek(target:Float):Void
  {
    final current:Null<CutscenePlayer> = player;
    if (current == null) return;
    final wasPlaying:Bool = current.playing;
    current.pause();
    camScene.stopFX();
    camOverlay.stopFX();
    current.seek(Math.max(0, target));
    if (wasPlaying) current.start();
  }

  public function play():Void
  {
    player?.start();
  }

  public function pause():Void
  {
    player?.pause();
    if (FlxG.sound.music != null) FlxG.sound.music.stop();
  }

  override public function update(elapsed:Float):Void
  {
    final current:Null<Stage> = stage;
    if (current != null) current.active = playing;
    if (playing) dance(elapsed);
    super.update(elapsed);
    player?.update(elapsed);

    stageZoom = Math.max(0.02, stageZoom);
    camScene.zoom = stageZoom * fit;
    camScene.focusOn(FlxPoint.weak(focus.x, focus.y));

    handleMouse();
    paint();
  }

  function dance(elapsed:Float):Void
  {
    beatTimer += elapsed;
    final current:Null<Stage> = stage;
    if (beatTimer < BEAT_INTERVAL || current == null) return;
    beatTimer = beatTimer % BEAT_INTERVAL;
    for (character in [current.getBoyfriend(), current.getDad(), current.getGirlfriend()])
    {
      if (character == null) continue;
      final name:String = character.getCurrentAnimation() ?? '';
      if (name == '' || name.startsWith('idle') || name.startsWith('dance') || character.isAnimationFinished()) character.dance();
    }
  }

  inline function screenX(worldX:Float):Float return x + width / 2 + (worldX - focus.x) * camScene.zoom;

  inline function screenY(worldY:Float):Float return y + height / 2 + (worldY - focus.y) * camScene.zoom;

  function covers(px:Float, py:Float):Bool
  {
    return px >= x && px < x + width && py >= y && py < y + height;
  }

  function targetAt(px:Float, py:Float):Null<String>
  {
    for (name in ['bf', 'dad', 'gf'])
    {
      final sprite:Null<FlxSprite> = findTarget(name);
      if (sprite == null || !sprite.visible || sprite.alpha <= 0) continue;
      if (px >= screenX(sprite.x) && px <= screenX(sprite.x + sprite.width) && py >= screenY(sprite.y) && py <= screenY(sprite.y + sprite.height)) return name;
    }
    return null;
  }

  function handleMouse():Void
  {
    final px:Float = FlxG.mouse.gameX;
    final py:Float = FlxG.mouse.gameY;
    final event:Null<CutsceneEventData> = editor.current;
    if (!dragging)
    {
      if (playing || !covers(px, py) || !editor.canUseTimeline(px, py)) return;
      #if FLX_MOUSE
      if (FlxG.mouse.wheel != 0 && event != null && editor.uses(event, 'value') && CutsceneEvents.view(event.type).step != null) editor.nudgeValue(FlxG.mouse.wheel > 0 ? 1 : -1);
      #end
      if (!FlxG.mouse.justPressed) return;
      dragging = true;
      dragged = false;
      pressX = px;
      pressY = py;
      startX = event?.x ?? 0;
      startY = event?.y ?? 0;
      return;
    }
    if (FlxG.mouse.pressed)
    {
      if (!dragged && Math.abs(px - pressX) + Math.abs(py - pressY) < 5) return;
      if (event == null || !editor.uses(event, 'x')) return;
      dragged = true;
      final scale:Float = event.type == 'image' ? fit : camScene.zoom;
      final sign:Float = event.type == 'camera_focus' ? -1 : 1;
      var toX:Float = startX + sign * (px - pressX) / scale;
      var toY:Float = startY + sign * (py - pressY) / scale;
      final step:Float = FlxG.keys.pressed.SHIFT ? SNAP : 1;
      toX = Math.round(toX / step) * step;
      toY = Math.round(toY / step) * step;
      if (toX == event.x && toY == event.y) return;
      editor.change('place', () ->
      {
        event.x = toX;
        event.y = toY;
      }, true);
      return;
    }
    dragging = false;
    if (dragged) editor.finishDrag();
    else
    {
      final name:Null<String> = targetAt(px, py);
      if (name != null) editor.chooseTrack(name);
    }
  }

  function box(sprite:FlxSprite, atX:Float, atY:Float, thickness:Float, color:FlxColor):Void
  {
    canvas.frame(screenX(atX), screenY(atY), sprite.width * camScene.zoom, sprite.height * camScene.zoom, thickness, color);
  }

  function paint():Void
  {
    canvas.begin();
    labels.begin();
    if (playing || !showGuides) return;
    final event:Null<CutsceneEventData> = editor.current;
    final targetName:String = event != null && editor.uses(event, 'target') ? event.target ?? '' : editor.chosenTrack;
    final sprite:Null<FlxSprite> = targetName.length > 0 ? findTarget(targetName) : null;
    if (sprite != null && event?.type != 'camera_focus' && event?.type != 'script')
      box(sprite, sprite.x, sprite.y, 1.5, CutsceneEvents.trackColor(CutsceneEvents.targetId(targetName)).withAlpha(200));
    if (event == null) return;

    switch (event.type)
    {
      case 'camera_focus':
        final middleX:Float = x + width / 2;
        final middleY:Float = y + height / 2;
        canvas.circle(middleX, middleY, 12, 1.5, PATH_COLOR, 24);
        canvas.line(middleX - 20, middleY, middleX + 20, middleY, 1.5, PATH_COLOR);
        canvas.line(middleX, middleY - 20, middleX, middleY + 20, 1.5, PATH_COLOR);
        labels.put('Drag to move the camera', middleX, middleY + 24, PATH_COLOR, 12, 0.5);
      case 'move':
        final origin = player?.origins.get(event);
        if (sprite == null || origin == null) return;
        final endX:Float = event.flag == true ? origin.x + (event.x ?? 0) : (event.x ?? 0);
        final endY:Float = event.flag == true ? origin.y + (event.y ?? 0) : (event.y ?? 0);
        final halfX:Float = sprite.width / 2;
        final halfY:Float = sprite.height / 2;
        final fromX:Float = screenX(origin.x + halfX);
        final fromY:Float = screenY(origin.y + halfY);
        final toX:Float = screenX(endX + halfX);
        final toY:Float = screenY(endY + halfY);
        box(sprite, origin.x, origin.y, 1, PATH_COLOR.withAlpha(90));
        box(sprite, endX, endY, 2, PATH_COLOR);
        canvas.dashed(fromX, fromY, toX, toY, 2, PATH_COLOR);
        canvas.disc(fromX, fromY, 4, PATH_COLOR);
        if (Math.abs(toX - fromX) + Math.abs(toY - fromY) > 12) canvas.arrow(toX, toY, Math.atan2(toY - fromY, toX - fromX), 16, PATH_COLOR);
      default:
    }
  }

  override public function destroy():Void
  {
    player?.destroy();
    player = null;
    super.destroy();
  }
}
#end
