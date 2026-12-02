package funkin.ui.scene3d;

import flixel.FlxState;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.data.scene3d.Scene3DData;
import funkin.graphics.scene3d.Scene3DOrbit;

class Scene3DPlayState extends FlxState
{
  public var sceneId(default, null):String;

  public var data(default, null):Dynamic;

  public var game(default, null):Null<Scene3DGame> = null;

  #if FEATURE_FOXLITE
  public var instance(default, null):Null<funkin.graphics.scene3d.Scene3DInstance> = null;

  public var foxScene(default, null):Null<foxlite.FoxScene> = null;

  public var camera3D(default, null):Null<foxlite.FoxCamera> = null;
  #end

  public var orbit(default, null):Scene3DOrbit = new Scene3DOrbit();

  var mode:String = 'fixed';

  var onExitCallback:Null<Void->Void>;

  var dirty:Bool = false;

  var leaving:Bool = false;

  var hint:Null<FlxText> = null;

  public function new(id:String, ?data:Dynamic, ?onExit:Void->Void)
  {
    super();
    sceneId = id;
    this.data = data != null ? Scene3DData.normalize(Scene3DData.copy(data)) : Scene3DData.load(id);
    onExitCallback = onExit;
  }

  public static function start(id:String):Void
  {
    funkin.ui.transition.Transition.switchState(() -> new Scene3DPlayState(id), {assetQuery: funkin.ui.transition.Transition.NO_ASSETS});
  }

  override public function create():Void
  {
    super.create();
    FlxG.sound.music?.stop();
    #if FEATURE_FOXLITE
    final scene:foxlite.FoxScene = new foxlite.FoxScene(FlxG.width, FlxG.height);
    scene.antialiasing = true;
    final settings:Dynamic = Reflect.field(data, 'camera');
    mode = Scene3DData.string(settings, 'mode', 'fixed');
    final camera:foxlite.FoxCamera = mode == 'fps' ? new foxlite.extras.FoxFPSCamera(0, 0, 0, 0xFF000000) : new foxlite.FoxCamera(0, 0, 0, 0xFF000000);
    camera.near = 0.05;
    camera.far = 2000;
    scene.foxCameras.push(camera);
    foxScene = scene;
    camera3D = camera;
    instance = new funkin.graphics.scene3d.Scene3DInstance(data, 'data/${Scene3DData.PATH_PREFIX}');
    scene.add(instance.root);
    instance.applyEnvironment(scene, camera);
    instance.applyCamera(camera);
    setupCamera(camera, settings);
    add(scene);
    #else
    final warning:FlxText = new FlxText(0, FlxG.height / 2 - 20, FlxG.width, '3D scenes are not supported on this platform.', 24);
    warning.alignment = CENTER;
    add(warning);
    #end

    hint = new FlxText(10, FlxG.height - 30, FlxG.width - 20, 'ESC: exit', 16);
    hint.setBorderStyle(OUTLINE, FlxColor.BLACK, 1);
    hint.alpha = 0.6;
    add(hint);

    final music:String = Scene3DData.string(Reflect.field(data, 'game'), 'music', '');
    if (music.length > 0) funkin.modding.HScript.music(music);

    createGame();
  }

  #if FEATURE_FOXLITE
  function setupCamera(camera:foxlite.FoxCamera, settings:Dynamic):Void
  {
    final rotation:Array<Float> = Scene3DData.vector(settings, 'rotation', 0);
    if (mode == 'fps')
    {
      final fps:foxlite.extras.FoxFPSCamera = cast camera;
      fps.speed = Scene3DData.float(Reflect.field(data, 'game'), 'playerSpeed', 5);
      fps.targetAngle.setTo(rotation[0] * Math.PI / 180, rotation[1] * Math.PI / 180, 0);
    }
    else if (mode == 'orbit')
    {
      final position:Array<Float> = Scene3DData.vector(settings, 'position', 0);
      final targetName:String = Scene3DData.string(settings, 'target', '');
      final target:Array<Float> = targetName.length > 0 ? Scene3DData.vector(Scene3DData.findObject(data, targetName), 'position', 0) : [0, 0, 0];
      final dx:Float = position[0] - target[0];
      final dy:Float = position[1] - target[1];
      final dz:Float = position[2] - target[2];
      orbit.focus(target[0], target[1], target[2], Math.max(0.5, Math.sqrt(dx * dx + dy * dy + dz * dz)));
      orbit.yaw = rotation[1];
      orbit.pitch = rotation[0];
      orbit.apply(camera);
    }
  }
  #end

  function createGame():Void
  {
    final className:String = Scene3DData.string(data, 'script', '');
    if (className.length == 0) return;
    try
    {
      game = Scene3DGame.scriptInit(className);
    }
    catch (_:Dynamic)
    {
      game = null;
    }
    if (game == null) return;
    game.state = this;
    funkin.modding.ScriptGuard.run(game, 'a 3D game start', game.onCreate);
  }

  public function refreshScene():Void
  {
    dirty = true;
  }

  public function cameraPosition():Array<Float>
  {
    #if FEATURE_FOXLITE
    final camera:Null<foxlite.FoxCamera> = camera3D;
    if (camera != null) return [camera.x, camera.y, camera.z];
    #end
    return [0, 0, 0];
  }

  override public function update(elapsed:Float):Void
  {
    if (game != null) funkin.modding.ScriptGuard.run(game, 'a 3D game update', () -> game.onUpdate(elapsed));
    if (dirty)
    {
      dirty = false;
      #if FEATURE_FOXLITE
      instance?.sync();
      #end
    }
    #if FEATURE_FOXLITE
    if (mode == 'orbit' && camera3D != null) updateOrbit();
    #end
    super.update(elapsed);
    if (game != null) funkin.modding.ScriptGuard.run(game, 'a 3D game update', () -> game.onPostUpdate(elapsed));
    if (FlxG.keys.justPressed.ESCAPE #if android || FlxG.android.justReleased.BACK #end) exit(false);
  }

  #if FEATURE_FOXLITE
  function updateOrbit():Void
  {
    final targetName:String = Scene3DData.string(Reflect.field(data, 'camera'), 'target', '');
    if (targetName.length > 0)
    {
      final target:Null<openfl.geom.Vector3D> = instance?.worldPosition(targetName);
      if (target != null) orbit.focus(target.x, target.y, target.z);
    }
    if (FlxG.mouse.pressed) orbit.orbit(-FlxG.mouse.deltaViewX * 0.3, -FlxG.mouse.deltaViewY * 0.3);
    if (FlxG.mouse.wheel != 0) orbit.zoom(FlxG.mouse.wheel > 0 ? 0.9 : 1.1);
    final camera:Null<foxlite.FoxCamera> = camera3D;
    if (camera != null) orbit.apply(camera);
  }
  #end

  public function exit(force:Bool):Void
  {
    if (leaving) return;
    if (!force && game != null)
    {
      var allowed:Bool = true;
      funkin.modding.ScriptGuard.run(game, 'a 3D game exit', () -> allowed = game.onExit());
      if (!allowed) return;
    }
    leaving = true;
    final callback:Null<Void->Void> = onExitCallback;
    if (callback != null) callback();
    else
      funkin.ui.debug.DebugMenuState.leaveEditor();
  }

  override public function destroy():Void
  {
    if (game != null) funkin.modding.ScriptGuard.run(game, 'a 3D game end', game.onDestroy);
    game = null;
    #if FEATURE_FOXLITE
    instance?.destroy();
    instance = null;
    #end
    super.destroy();
  }
}
