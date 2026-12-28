package funkin.play.stage;

import flixel.tweens.FlxEase.EaseFunction;
import flixel.tweens.FlxTween;
import funkin.data.stage.StageData.StageDataModel;
import funkin.data.stage.StageData.StageDataProp;

using StringTools;

class Stage3DCamera
{
  public var x:Float = 0;

  public var y:Float = 0;

  public var z:Float = 0;

  public var pitch:Float = 0;

  public var yaw:Float = 0;

  public var roll:Float = 0;

  public var fov:Float = Stage3D.DEFAULT_FOV;

  public function new() {}

  public function reset():Void
  {
    x = 0;
    y = 0;
    z = 0;
    pitch = 0;
    yaw = 0;
    roll = 0;
    fov = Stage3D.DEFAULT_FOV;
  }
}

/**
 * A camera that an editor puts in place of the one of the game, in units of the stage.
 */
typedef Stage3DView =
{
  x:Float,
  y:Float,
  z:Float,
  pitch:Float,
  yaw:Float,
  roll:Float,
  fov:Float,

  /**
   * How far from the middle of the screen the middle of the picture is, as a part of the screen. Up is negative.
   */
  shiftX:Float,

  shiftY:Float
}

#if FEATURE_FOXLITE
class Stage3DLayer
{
  public var zIndex(default, null):Int;

  public var scene(default, null):foxlite.FoxScene;

  public var camera(default, null):foxlite.FoxCamera;

  public function new(zIndex:Int)
  {
    this.zIndex = zIndex;
    scene = new foxlite.FoxScene(FlxG.width, FlxG.height);
    scene.zIndex = zIndex;
    scene.antialiasing = true;
    camera = new foxlite.FoxCamera(0, 0, 0, 0x00000000);
    camera.near = 0.05;
    camera.far = 5000;
    scene.foxCameras.push(camera);
  }
}

typedef Stage3DSprite =
{
  var prop:flixel.FlxSprite;
  var hideSource:Bool;
  var sprite:foxlite.sprite.FoxSprite;
  var depth:Float;
  var rotation:Array<Float>;
  var parallax:Float;
  var diorama:Bool;
  var wasVisible:Bool;
  var source:flixel.FlxSprite;
  var capture:Null<flixel.addons.display.FlxCaptureSprite>;
}

typedef Stage3DCharacterModel =
{
  var character:funkin.play.character.BaseCharacter;
  var instance:funkin.graphics.scene3d.Scene3DInstance;
  var settings:funkin.data.character.CharacterData.CharacterModel3DData;
  var target:String;
  var animations:Dynamic;
  var lastAnimation:String;
  var wasVisible:Bool;
}
#end

class Stage3D
{
  public static final PIXELS_PER_UNIT:Float = 100;

  public static final DEFAULT_FOV:Float = 90;

  public static final DIORAMA_LAYER:Int = 100000;

  public static final MIN_PARALLAX:Float = 0.05;

  public static var current(default, null):Null<Stage3D> = null;

  public final cameraState:Stage3DCamera = new Stage3DCamera();

  public var stageId(default, null):String;

  var addSprite:flixel.FlxSprite->Void;

  var removeSprite:flixel.FlxSprite->Void;

  var cameraTween:Null<FlxTween> = null;

  var collectSprites:Null<Void->Array<flixel.FlxSprite>>;

  public var dioramaActive(default, null):Bool = false;

  public var lastViewHeight(default, null):Float = 0;

  /**
   * Shows the stage from somewhere else than the camera of the game, for editors.
   */
  public var viewOverride:Null<Stage3DView> = null;

  /**
   * Keeps the whole stage in 3D, or out of it, whatever the events of the song say.
   */
  public var dioramaLock(default, set):Null<Bool> = null;

  function set_dioramaLock(value:Null<Bool>):Null<Bool>
  {
    dioramaLock = value;
    if (value != null) applyDiorama(value);
    else
      applyDiorama(dioramaWanted);
    return value;
  }

  var dioramaWanted:Bool = false;

  #if FEATURE_FOXLITE
  var layers:Map<Int, Stage3DLayer> = [];

  var sprites:Array<Stage3DSprite> = [];

  public var models(default, null):Map<String, foxlite.FoxObject> = [];

  public var scenes(default, null):Map<String, funkin.graphics.scene3d.Scene3DInstance> = [];

  var characterModels:Array<Stage3DCharacterModel> = [];
  #end

  public function new(stageId:String, addSprite:flixel.FlxSprite->Void, removeSprite:flixel.FlxSprite->Void, ?collectSprites:Void->Array<flixel.FlxSprite>)
  {
    this.stageId = stageId;
    this.addSprite = addSprite;
    this.removeSprite = removeSprite;
    this.collectSprites = collectSprites;
    current = this;
    #if FEATURE_FOXLITE
    if (!rendererGuardAdded)
    {
      rendererGuardAdded = true;
      FlxG.signals.preDraw.add(repairRenderer);
    }
    FlxG.signals.preDraw.add(captureSprites);
    #end
  }

  #if FEATURE_FOXLITE
  static var rendererGuardAdded:Bool = false;

  public static function ensureRenderer():Void
  {
    if (rendererGuardAdded) return;
    rendererGuardAdded = true;
    FlxG.signals.preDraw.add(repairRenderer);
  }

  static function repairRenderer():Void
  {
    if (!foxlite.renderer.FoxRenderer.initialized || foxlite.renderer.FoxRenderer.context == null) return;
    final black:Null<foxlite.texture.FoxTexture> = foxlite.renderer.FoxRenderer.BLACK_PIXEL;
    if (black == null || black.glTexture == null)
    {
      final texture:foxlite.texture.FoxTexture = foxlite.texture.FoxTexture.wrapGL(foxlite.renderer.FoxRenderer.createTextureStorage(1, 1, 'r8'));
      texture.filter = foxlite.texture.FoxTextureFilter.NEAREST;
      foxlite.renderer.FoxRenderer.BLACK_PIXEL = texture;
    }
    final missing:Null<foxlite.texture.FoxTexture> = foxlite.renderer.FoxRenderer.MISSING_TEXTURE;
    if (missing == null || missing.glTexture == null)
    {
      final texture:foxlite.texture.FoxTexture = foxlite.texture.FoxTexture.create(2, 2, 'rgba', 'UNSIGNED_SHORT_4_4_4_4');
      texture.assetsKey = 'Missing texture';
      texture.filter = foxlite.texture.FoxTextureFilter.NEAREST;
      texture.wrapMode = foxlite.texture.FoxWrapMode.REPEAT;
      foxlite.renderer.FoxRenderer.MISSING_TEXTURE = texture;
      final material = foxlite.renderer.FoxRenderer.MISSING_MATERIAL;
      if (material != null) material.textures.set('bitmap', texture);
    }
  }
  #end

  public static function isSupported():Bool
  {
    #if FEATURE_FOXLITE
    return true;
    #else
    return false;
    #end
  }

  public function hasContent():Bool
  {
    #if FEATURE_FOXLITE
    return layers.keys().hasNext();
    #else
    return false;
    #end
  }

  public function tweenCamera(values:Dynamic, duration:Float, ?ease:EaseFunction):Void
  {
    cameraTween?.cancel();
    cameraTween = null;
    if (duration <= 0)
    {
      for (field in Reflect.fields(values))
      {
        Reflect.setProperty(cameraState, field, Reflect.field(values, field));
      }
      return;
    }
    cameraTween = FlxTween.tween(cameraState, values, duration, {ease: ease});
  }

  public function resetCamera():Void
  {
    cameraTween?.cancel();
    cameraTween = null;
    cameraState.reset();
  }

  public static function cameraDistance(fov:Float, viewHeight:Float):Float
  {
    final clamped:Float = Math.max(1, Math.min(170, fov));
    return (viewHeight / 2) / Math.tan(clamped * Math.PI / 360);
  }

  public function viewHeight():Float
  {
    return lastViewHeight > 0 ? lastViewHeight : FlxG.height;
  }

  public static function orbitValues(yaw:Float, pitch:Float, roll:Float, fov:Float, dolly:Float, panX:Float, panY:Float, viewHeight:Float):Dynamic
  {
    final distance:Float = cameraDistance(fov, viewHeight);
    final radius:Float = Math.max(1, distance + dolly);
    final a:Float = yaw * Math.PI / 180;
    final b:Float = pitch * Math.PI / 180;
    return {
      x: panX + radius * Math.sin(a) * Math.cos(b),
      y: panY + radius * Math.sin(b),
      z: radius * Math.cos(a) * Math.cos(b) - distance,
      pitch: pitch,
      yaw: yaw,
      roll: roll,
      fov: fov
    };
  }

  public function setDiorama(enabled:Bool):Void
  {
    dioramaWanted = enabled;
    if (dioramaLock == null) applyDiorama(enabled);
  }

  function applyDiorama(enabled:Bool):Void
  {
    #if FEATURE_FOXLITE
    if (enabled == dioramaActive) return;
    dioramaActive = enabled;
    if (!enabled)
    {
      final kept:Array<Stage3DSprite> = [];
      for (entry in sprites)
      {
        if (!entry.diorama)
        {
          kept.push(entry);
          continue;
        }
        if (entry.source != null) entry.source.visible = entry.wasVisible;
        entry.capture?.destroy();
        final layer:Null<Stage3DLayer> = layers.get(DIORAMA_LAYER);
        if (layer != null) layer.scene.remove(entry.sprite);
        try
        {
          entry.sprite.destroy();
        }
        catch (e:Dynamic) {}
      }
      sprites = kept;
      final layer:Null<Stage3DLayer> = layers.get(DIORAMA_LAYER);
      if (layer != null)
      {
        layers.remove(DIORAMA_LAYER);
        try
        {
          removeSprite(layer.scene);
          layer.scene.destroy();
        }
        catch (e:Dynamic) {}
      }
      return;
    }
    final source:Array<flixel.FlxSprite> = collectSprites != null ? collectSprites() : [];
    var order:Int = 0;
    for (prop in source)
    {
      order++;
      if (prop == null || !prop.visible || !canRender(prop) || hasPerspectiveSprite(prop)) continue;
      if (Std.isOfType(prop, foxlite.FoxScene)) continue;
      final parallax:Float = Math.max(MIN_PARALLAX, Math.min(1.5, prop.scrollFactor.x));
      final depth:Float = cameraDistance(DEFAULT_FOV, FlxG.height) * (1 / parallax - 1) - order * 0.25;
      addDioramaSprite(prop, depth, parallax);
    }
    #end
  }

  #if FEATURE_FOXLITE
  static function createSprite(target:flixel.FlxSprite):foxlite.sprite.FoxSprite
  {
    final sprite:foxlite.sprite.FoxSprite = new StageSprite3D(target, 1 / PIXELS_PER_UNIT);
    sprite.updateTarget = false;
    sprite.ignoreVisible = true;
    sprite.lit = true;
    sprite.scattering = 0;
    return sprite;
  }

  function addDioramaSprite(prop:flixel.FlxSprite, depth:Float, parallax:Float):Void
  {
    final capture:Null<flixel.addons.display.FlxCaptureSprite> = createCapture(prop);
    final render:flixel.FlxSprite = capture ?? prop;
    final sprite:foxlite.sprite.FoxSprite = createSprite(render);
    final entry:Stage3DSprite = {
      prop: render,
      hideSource: true,
      sprite: sprite,
      depth: depth,
      rotation: [0, 0, 0],
      parallax: parallax,
      diorama: true,
      wasVisible: prop.visible,
      source: prop,
      capture: capture
    };
    sprites.push(entry);
    prop.visible = false;
    getLayer(DIORAMA_LAYER).scene.add(sprite);
    updatePerspectiveSprite(entry);
  }
  #end

  public static function needsPerspective(data:StageDataProp):Bool
  {
    if (data.depth != null && data.depth != 0) return true;
    return isNonZero(data.rotation3D);
  }

  public static function isNonZero(values:Null<Array<Float>>):Bool
  {
    if (values == null) return false;
    for (value in values)
    {
      if (value != 0) return true;
    }
    return false;
  }

  public static function resolveModelPath(path:String, stageId:String):String
  {
    if (lime.utils.Assets.exists('assets/$path')) return path;
    final relative:String = 'gameplay/stages/$stageId/$path';
    if (lime.utils.Assets.exists('assets/$relative')) return relative;
    return path;
  }

  #if FEATURE_FOXLITE
  function getLayer(zIndex:Int):Stage3DLayer
  {
    var layer:Null<Stage3DLayer> = layers.get(zIndex);
    if (layer != null) return layer;
    final created:Stage3DLayer = new Stage3DLayer(zIndex);
    created.scene.onPreDraw.add(() -> syncLayer(created));
    layers.set(zIndex, created);
    addSprite(created.scene);
    return created;
  }

  public function addModel(data:StageDataModel):Null<foxlite.FoxObject>
  {
    if (data.visible == false) return null;
    final path:String = resolveModelPath(data.assetPath, stageId);
    final extension:String = haxe.io.Path.extension(path).toLowerCase();
    var root:Null<foxlite.FoxObject> = null;
    final sceneData:Null<Dynamic> = extension == 'json' && lime.utils.Assets.exists('assets/$path') ? funkin.data.scene3d.Scene3DData.parse(lime.utils.Assets.getText('assets/$path')) : null;
    if (sceneData != null)
    {
      final instance:funkin.graphics.scene3d.Scene3DInstance = new funkin.graphics.scene3d.Scene3DInstance(sceneData, haxe.io.Path.directory(path));
      scenes.set(data.name ?? data.assetPath, instance);
      root = instance.root;
      applyModelTransform(root, data);
      getLayer(data.zIndex).scene.add(root);
      models.set(data.name ?? data.assetPath, root);
      return root;
    }
    try
    {
      switch (extension)
      {
        case 'glb':
          root = foxlite.loaders.FoxGLTFLoader.loadBinary(path)?.scenes[0];
        case 'gltf':
          root = foxlite.loaders.FoxGLTFLoader.load(path)?.scenes[0];
        case 'obj':
          final model:foxlite.FoxModel = new foxlite.FoxModel();
          if (model.loadOBJ(path) != null) root = model;
        case 'json':
          final model:foxlite.FoxModel = new foxlite.FoxModel();
          if (model.loadJSON(path) != null) root = model;
        default:
      }
    }
    catch (e:Dynamic)
    {
      root = null;
    }
    if (root == null) return null;

    applyModelTransform(root, data);
    getLayer(data.zIndex).scene.add(root);
    models.set(data.name ?? data.assetPath, root);
    return root;
  }

  public static function applyModelTransform(root:foxlite.FoxObject, data:StageDataModel):Void
  {
    final position:Array<Float> = data.position ?? [0, 0];
    root.setPosition((position[0] ?? 0) / PIXELS_PER_UNIT, -(position[1] ?? 0) / PIXELS_PER_UNIT, -(data.depth ?? 0) / PIXELS_PER_UNIT);
    final rotation:Array<Float> = data.rotation ?? [0, 0, 0];
    root.setAngle(rotation[0] ?? 0, rotation[1] ?? 0, rotation[2] ?? 0);
    final scale:Array<Float> = data.scale ?? [1, 1, 1];
    root.setScale(scale[0] ?? 1, scale[1] ?? scale[0] ?? 1, scale[2] ?? scale[0] ?? 1);
  }

  public function getModel(name:String):Null<foxlite.FoxObject>
  {
    return models.get(name);
  }

  public function getScene(name:String):Null<funkin.graphics.scene3d.Scene3DInstance>
  {
    return scenes.get(name);
  }

  public function attachCharacter(character:funkin.play.character.BaseCharacter):Bool
  {
    if (character == null || character._data == null) return false;
    final settings:Null<funkin.data.character.CharacterData.CharacterModel3DData> = character._data.model3D;
    if (settings == null || settings.scene == null || settings.scene.length == 0) return false;
    detachCharacter(character);
    final instance:Null<funkin.graphics.scene3d.Scene3DInstance> = funkin.graphics.scene3d.Scene3DInstance.fromId(settings.scene);
    if (instance == null) return false;
    final info:Dynamic = Reflect.field(instance.data, 'character');
    var target:String = funkin.data.scene3d.Scene3DData.string(info, 'model', '');
    if (target.length == 0 || instance.get(target) == null) target = instance.names()[0] ?? '';
    final entry:Stage3DCharacterModel = {
      character: character,
      instance: instance,
      settings: settings,
      target: target,
      animations: Reflect.field(info, 'animations') ?? {},
      lastAnimation: '',
      wasVisible: character.visible
    };
    characterModels.push(entry);
    getLayer(character.zIndex).scene.add(instance.root);
    if (settings.hideSprite != false) character.alpha = 0.00001;
    updateCharacterModel(entry);
    return true;
  }

  public function detachCharacter(character:funkin.play.character.BaseCharacter):Void
  {
    for (entry in characterModels.copy())
    {
      if (entry.character != character) continue;
      characterModels.remove(entry);
      for (layer in layers) layer.scene.remove(entry.instance.root);
      if (entry.settings.hideSprite != false && character.alpha <= 0.00001) character.alpha = 1;
      entry.instance.destroy();
    }
  }

  public static function characterClip(animations:Dynamic, animation:String):String
  {
    if (animations == null || animation == null) return '';
    var key:String = animation;
    for (attempt in 0...4)
    {
      final value:Dynamic = Reflect.field(animations, key);
      if (value != null && Std.string(value).length > 0) return Std.string(value);
      if (key.startsWith('dance')) key = 'idle';
      else if (key.indexOf('-') > 0) key = key.substr(0, key.lastIndexOf('-'));
      else if (key.endsWith('miss')) key = key.substr(0, key.length - 4);
      else
        break;
    }
    return '';
  }

  function updateCharacterModel(entry:Stage3DCharacterModel):Void
  {
    final character:funkin.play.character.BaseCharacter = entry.character;
    final settings = entry.settings;
    final root:foxlite.FoxObject = entry.instance.root;
    root.visible = character.visible && character.exists;
    final offset:Array<Float> = settings.offset ?? [0, 0];
    final x:Float = character.x + character.width / 2 + (offset[0] ?? 0);
    final y:Float = character.y + character.height + (offset[1] ?? 0);
    root.setPosition(x / PIXELS_PER_UNIT, -y / PIXELS_PER_UNIT, -(settings.depth ?? 0) / PIXELS_PER_UNIT);
    final rotation:Array<Float> = settings.rotation ?? [0, 0, 0];
    final flip:Float = settings.faceFlip != false && character.flipX != character.getDataFlipX() ? 180 : 0;
    root.setAngle(rotation[0] ?? 0, (rotation[1] ?? 0) + flip, rotation[2] ?? 0);
    final scale:Float = (settings.scale ?? 1) * character.scale.x / Math.max(0.0001, character.getBaseScale());
    root.setScale(scale, scale, scale);
    final animation:String = character.getCurrentAnimation() ?? '';
    if (animation != entry.lastAnimation)
    {
      entry.lastAnimation = animation;
      final clip:String = characterClip(entry.animations, animation);
      if (clip.length > 0) entry.instance.play(entry.target, clip, animation.startsWith('idle') || animation.startsWith('dance'));
    }
  }

  public function addPerspectiveProp(prop:flixel.FlxSprite, data:StageDataProp):Void
  {
    addPerspectiveSprite(prop, data.rotation3D ?? [0, 0, 0], data.depth ?? 0, data.zIndex, true);
  }

  public static function needsCapture(prop:flixel.FlxSprite):Bool
  {
    return canRender(prop) && prop.shader != null;
  }

  static function createCapture(prop:flixel.FlxSprite):Null<flixel.addons.display.FlxCaptureSprite>
  {
    if (!needsCapture(prop)) return null;
    final capture:flixel.addons.display.FlxCaptureSprite = new flixel.addons.display.FlxCaptureSprite(prop);
    capture.autoCapture = false;
    capture.antialiasing = prop.antialiasing;
    StageSprite3D.capture(capture);
    return capture;
  }

  function captureSprites():Void
  {
    for (entry in sprites)
    {
      if (entry.capture == null || entry.source == null || !entry.source.exists) continue;
      StageSprite3D.capture(entry.capture);
    }
  }

  static function membersOf(prop:flixel.FlxSprite):Null<Array<flixel.FlxSprite>>
  {
    if (Std.isOfType(prop, funkin.graphics.FunkinGroup)) return (cast prop : funkin.graphics.FunkinGroup<flixel.FlxSprite>).children;
    if (Std.isOfType(prop, flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup)) return (cast prop : flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup<flixel.FlxSprite>).members;
    return null;
  }

  public static function canRender(prop:flixel.FlxSprite):Bool
  {
    if (prop == null) return false;
    if (Std.isOfType(prop, animate.FlxAnimate) && cast(prop, animate.FlxAnimate).isAnimate) return true;
    final members:Null<Array<flixel.FlxSprite>> = membersOf(prop);
    if (members != null) return Lambda.exists(members, member -> member != null && member.exists && canRender(member));
    return prop.pixels != null && prop.frame != null && prop.frame.frame != null;
  }

  public function describe():String
  {
    final lines:Array<String> = ['Diorama: ${dioramaActive ? "on" : "off"}, ${sprites.length} sprites, ${characterModels.length} character models'];
    final skipped:Array<String> = [];
    if (collectSprites != null) for (prop in collectSprites())
      if (prop != null && prop.visible && !canRender(prop) && !Std.isOfType(prop, foxlite.FoxScene)) skipped.push(prop.toString());
    var captured:Int = 0;
    for (entry in sprites)
      if (entry.capture != null) captured++;
    if (captured > 0) lines.push('Sprites with shaders copied into 3D: $captured');
    if (skipped.length > 0) lines.push('Kept in 2D: ${skipped.length}');
    for (zIndex => layer in layers)
    {
      lines.push('');
      lines.push('Layer $zIndex:');
      lines.push(layer.scene.describe());
    }
    return lines.join('\n');
  }

  public function addPerspectiveSprite(prop:flixel.FlxSprite, rotation:Array<Float>, depth:Float, zIndex:Int, hideSource:Bool):Void
  {
    if (!canRender(prop)) return;
    final capture:Null<flixel.addons.display.FlxCaptureSprite> = createCapture(prop);
    final render:flixel.FlxSprite = capture ?? prop;
    final sprite:foxlite.sprite.FoxSprite = createSprite(render);
    final entry:Stage3DSprite = {
      prop: render,
      hideSource: hideSource,
      sprite: sprite,
      depth: depth,
      rotation: rotation.copy(),
      parallax: 1,
      diorama: false,
      wasVisible: prop.visible,
      source: prop,
      capture: capture
    };
    sprites.push(entry);
    if (hideSource) prop.visible = false;
    getLayer(zIndex).scene.add(sprite);
    updatePerspectiveSprite(entry);
  }

  public function hasPerspectiveSprite(prop:flixel.FlxSprite):Bool
  {
    for (entry in sprites)
    {
      if (entry.source == prop) return true;
    }
    return false;
  }

  public function setPropRotation(prop:flixel.FlxSprite, x:Float, y:Float, z:Float):Void
  {
    for (entry in sprites)
    {
      if (entry.source != prop) continue;
      entry.rotation = [x, y, z];
      updatePerspectiveSprite(entry);
    }
  }

  public function setPropDepth(prop:flixel.FlxSprite, depth:Float):Void
  {
    for (entry in sprites)
    {
      if (entry.source != prop) continue;
      entry.depth = depth;
      updatePerspectiveSprite(entry);
    }
  }

  function updatePerspectiveSprite(entry:Stage3DSprite):Void
  {
    final prop:flixel.FlxSprite = entry.prop;
    var centerX:Float = prop.x + prop.width / 2;
    var centerY:Float = prop.y + prop.height / 2;
    if (entry.parallax != 1)
    {
      centerX = (centerX + FlxG.width / 2 * (entry.parallax - 1)) / entry.parallax;
      centerY = (centerY + FlxG.height / 2 * (entry.parallax - 1)) / entry.parallax;
      final scale:Float = 1 / entry.parallax;
      entry.sprite.setScale(scale, scale, 1);
    }
    final source:flixel.FlxSprite = entry.source ?? prop;
    if (entry.diorama)
    {
      entry.sprite.visible = entry.wasVisible && source.alive && source.exists;
    }
    entry.sprite.setPosition(centerX / PIXELS_PER_UNIT, -centerY / PIXELS_PER_UNIT, -entry.depth / PIXELS_PER_UNIT);
    entry.sprite.setAngle(entry.rotation[0] ?? 0, entry.rotation[1] ?? 0, entry.rotation[2] ?? 0);
  }

  function syncLayer(layer:Stage3DLayer):Void
  {
    final view:Null<flixel.FlxCamera> = layer.scene.camera;
    if (view == null) return;

    for (entry in sprites) updatePerspectiveSprite(entry);
    for (entry in characterModels) updateCharacterModel(entry);

    layer.scene.scrollFactor.set(1, 1);
    layer.scene.setGraphicSize(view.viewWidth, view.viewHeight);
    layer.scene.updateHitbox();
    layer.scene.setPosition(view.viewX, view.viewY);

    lastViewHeight = view.viewHeight;
    final other:Null<Stage3DView> = viewOverride;
    if (other != null)
    {
      final aspect:Float = view.viewWidth / Math.max(1, view.viewHeight);
      final moved:foxlite.FoxCamera = layer.camera;
      moved.fov = Math.max(1, Math.min(170, other.fov));
      moved.setPosition(other.x, other.y, other.z);
      moved.setAngle(other.pitch, other.yaw, other.roll);
      moved.projectionOrigin.set(-other.shiftX * Math.min(1, aspect), other.shiftY / Math.max(1, aspect));
      moved.update(0);
      return;
    }
    layer.camera.projectionOrigin.set(0, 0);
    final fov:Float = Math.max(1, Math.min(170, cameraState.fov));
    final halfTan:Float = Math.tan(fov * Math.PI / 360);
    final distance:Float = (view.viewHeight / 2) / halfTan / PIXELS_PER_UNIT;
    final centerX:Float = view.viewX + view.viewWidth / 2;
    final centerY:Float = view.viewY + view.viewHeight / 2;

    final camera:foxlite.FoxCamera = layer.camera;
    camera.fov = fov;
    camera.setPosition((centerX + cameraState.x) / PIXELS_PER_UNIT, -(centerY + cameraState.y) / PIXELS_PER_UNIT, distance + cameraState.z / PIXELS_PER_UNIT);
    camera.setAngle(cameraState.pitch, cameraState.yaw, cameraState.roll);
    camera.update(0);
  }
  #end

  public function destroy():Void
  {
    cameraTween?.cancel();
    cameraTween = null;
    #if FEATURE_FOXLITE
    FlxG.signals.preDraw.remove(captureSprites);
    for (entry in sprites)
    {
      if (entry.source != null && entry.hideSource) entry.source.visible = entry.diorama ? entry.wasVisible : true;
      entry.capture?.destroy();
    }
    dioramaActive = false;
    sprites = [];
    for (entry in characterModels)
    {
      if (entry.settings.hideSprite != false && entry.character.alpha <= 0.00001) entry.character.alpha = 1;
    }
    characterModels = [];
    scenes.clear();
    for (layer in layers)
    {
      try
      {
        removeSprite(layer.scene);
        layer.scene.destroy();
      }
      catch (e:Dynamic) {}
    }
    layers.clear();
    models.clear();
    #end
    if (current == this) current = null;
  }
}
