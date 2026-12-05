package funkin.graphics.scene3d;

#if FEATURE_FOXLITE
import flixel.util.FlxColor;
import foxlite.FoxCamera;
import foxlite.FoxModel;
import foxlite.FoxObject;
import foxlite.FoxScene;
import foxlite.FoxShader;
import foxlite.group.FoxObjectGroup;
import foxlite.lights.FoxBaseLight;
import foxlite.lights.FoxDirectionalLight;
import foxlite.lights.FoxPointLight;
import foxlite.lights.FoxSpotLight;
import foxlite.material.FoxBlendMode;
import foxlite.material.FoxMaterial;
import foxlite.material.FoxTriangleFace;
import foxlite.mesh.FoxCubeMesh;
import foxlite.mesh.FoxQuadFace;
import foxlite.mesh.FoxQuadMesh;
import foxlite.texture.FoxTexture;
import funkin.data.scene3d.Scene3DData;
import openfl.geom.Vector3D;

using StringTools;

class Scene3DNode
{
  public var name:String;

  public var node:FoxObjectGroup;

  public var content:Null<FoxObject> = null;

  public var signature:String = '';

  public var materials:Array<FoxMaterial> = [];

  public var ownsContent:Bool = true;

  public var animation:String = '';

  public function new(name:String)
  {
    this.name = name;
    node = new FoxObjectGroup(0, 0, 0, false);
    node.name = name;
  }
}

class Scene3DInstance
{
  public var data(default, null):Dynamic;

  public var root(default, null):FoxObjectGroup;

  public var basePath:String;

  public var nodes(default, null):Map<String, Scene3DNode> = [];

  /**
   * Objects that could not be built, with the reason.
   */
  public var errors(default, null):Array<String> = [];

  var order:Array<String> = [];

  var sky:Null<foxlite.sky.FoxPanoramaSky> = null;

  var skyPath:String = '';

  public function new(data:Dynamic, basePath:String = '')
  {
    funkin.play.stage.Stage3D.ensureRenderer();
    this.data = data;
    this.basePath = basePath;
    root = new FoxObjectGroup(0, 0, 0, false);
    root.name = Scene3DData.string(data, 'name', 'Scene3D');
    sync();
  }

  public static function fromId(id:String):Null<Scene3DInstance>
  {
    if (!Scene3DData.exists(id)) return null;
    final base:String = id.endsWith('.json') ? haxe.io.Path.directory(id) : 'data/${Scene3DData.PATH_PREFIX}${haxe.io.Path.directory(id)}';
    return new Scene3DInstance(Scene3DData.load(id), base);
  }

  public function setData(value:Dynamic):Void
  {
    data = value;
    sync();
  }

  public function get(name:String):Null<FoxObject>
  {
    return nodes.get(name)?.node;
  }

  public function getContent(name:String):Null<FoxObject>
  {
    return nodes.get(name)?.content;
  }

  public function names():Array<String>
  {
    return order.copy();
  }

  public function sync():Void
  {
    errors = [];
    final list:Array<Dynamic> = Scene3DData.objects(data);
    final seen:Map<String, Bool> = [];
    order = [];
    for (entry in list)
    {
      final name:String = Scene3DData.string(entry, 'name', '');
      if (name.length == 0 || seen.exists(name)) continue;
      seen.set(name, true);
      order.push(name);
      var target:Null<Scene3DNode> = nodes.get(name);
      if (target == null)
      {
        target = new Scene3DNode(name);
        nodes.set(name, target);
      }
      updateNode(target, entry);
    }
    for (name in [for (key in nodes.keys()) key])
    {
      if (seen.exists(name)) continue;
      final removed:Null<Scene3DNode> = nodes.get(name);
      nodes.remove(name);
      if (removed != null) destroyNode(removed);
    }
    for (name in order)
    {
      final target:Null<Scene3DNode> = nodes.get(name);
      if (target == null) continue;
      final entry:Null<Dynamic> = Scene3DData.findObject(data, name);
      final parentName:String = Scene3DData.string(entry, 'parent', '');
      var parent:FoxObjectGroup = root;
      final parentNode:Null<Scene3DNode> = parentName.length > 0 && parentName != name ? nodes.get(parentName) : null;
      if (parentNode != null && !isAncestor(target, parentNode)) parent = parentNode.node;
      if (target.node.parent != parent)
      {
        detach(target.node);
        parent.add(target.node);
      }
    }
    updateSky();
  }

  function isAncestor(candidate:Scene3DNode, of:Scene3DNode):Bool
  {
    var current:Null<FoxObject> = of.node;
    while (current != null)
    {
      if (current == candidate.node) return true;
      current = current.parent;
    }
    return false;
  }

  function detach(object:FoxObject):Void
  {
    final parent:Null<FoxObject> = object.parent;
    if (parent != null && Std.isOfType(parent, FoxObjectGroup)) (cast parent : FoxObjectGroup).remove(object, true);
    object.parent = null;
  }

  function destroyNode(target:Scene3DNode):Void
  {
    for (child in target.node.members.copy())
    {
      if (child != target.content) detach(child);
    }
    detach(target.node);
    clearContent(target);
    try
    {
      target.node.destroy();
    }
    catch (_:Dynamic) {}
  }

  function clearContent(target:Scene3DNode):Void
  {
    final content:Null<FoxObject> = target.content;
    target.content = null;
    target.materials = [];
    if (content == null) return;
    target.node.remove(content, true);
    content.parent = null;
    if (!target.ownsContent) return;
    try
    {
      content.destroy();
    }
    catch (_:Dynamic) {}
  }

  static function signatureOf(entry:Dynamic):String
  {
    final type:String = Scene3DData.string(entry, 'type', 'empty');
    final parts:Array<String> = [type, Scene3DData.string(entry, 'asset', '')];
    if (!Scene3DData.isLight(type))
    {
      parts.push(Scene3DData.vector(entry, 'size', 1).join(','));
      parts.push(Std.string(Scene3DData.bool(entry, 'unshaded', false)));
      parts.push(Std.string(Scene3DData.bool(entry, 'billboard', false)));
      parts.push(Std.string(Scene3DData.float(entry, 'segments', 24)));
      parts.push(Std.string(Scene3DData.float(entry, 'tiling', 1)));
    }
    else
    {
      parts.push(Std.string(Scene3DData.bool(entry, 'shadow', false)));
    }
    return parts.join('|');
  }

  function updateNode(target:Scene3DNode, entry:Dynamic):Void
  {
    final signature:String = signatureOf(entry);
    if (signature != target.signature)
    {
      clearContent(target);
      target.signature = signature;
      target.animation = '';
      try
      {
        createContent(target, entry);
      }
      catch (e:Dynamic)
      {
        clearContent(target);
        errors.push('${target.name}: $e');
      }
    }
    applyTransform(target.node, entry);
    target.node.visible = Scene3DData.bool(entry, 'visible', true);
    try
    {
      applyLook(target, entry);
    }
    catch (e:Dynamic)
    {
      errors.push('${target.name}: $e');
    }
  }

  public static function applyTransform(object:FoxObject, entry:Dynamic):Void
  {
    final position:Array<Float> = Scene3DData.vector(entry, 'position', 0);
    final rotation:Array<Float> = Scene3DData.vector(entry, 'rotation', 0);
    final scale:Array<Float> = Scene3DData.vector(entry, 'scale', 1);
    object.setPosition(position[0], position[1], position[2]);
    object.setAngle(rotation[0], rotation[1], rotation[2]);
    object.setScale(scale[0], scale[1], scale[2]);
  }

  function shaderFlags(entry:Dynamic, textured:Bool):Array<String>
  {
    final flags:Array<String> = [];
    if (!textured) flags.push('SOLID');
    if (Scene3DData.bool(entry, 'unshaded', false)) flags.push('UNSHADED');
    if (Scene3DData.bool(entry, 'billboard', false)) flags.push('BILLBOARD');
    final environment:Dynamic = Reflect.field(data, 'environment');
    if (Scene3DData.bool(environment, 'fog', false)) flags.push('FOG');
    return flags;
  }

  function createMaterial(entry:Dynamic, ?texture:FoxTexture):FoxMaterial
  {
    final material:FoxMaterial = new FoxMaterial(FoxShader.fromAsset(FoxShader.BASIC, shaderFlags(entry, texture != null)));
    material.culling = FoxTriangleFace.NONE;
    if (texture != null)
    {
      material.textures.set('bitmap', texture);
      material.alphaScissor = 0.05;
    }
    return material;
  }

  function createContent(target:Scene3DNode, entry:Dynamic):Void
  {
    final type:String = Scene3DData.string(entry, 'type', 'empty');
    final size:Array<Float> = Scene3DData.vector(entry, 'size', 1);
    target.ownsContent = true;
    var content:Null<FoxObject> = null;
    switch (type)
    {
      case 'cube':
        final material:FoxMaterial = createMaterial(entry);
        final model:FoxModel = new FoxModel(0, 0, 0);
        model.addMesh(new FoxCubeMesh(size[0], size[1], size[2], material));
        target.materials.push(material);
        content = model;
      case 'plane':
        final material:FoxMaterial = createMaterial(entry);
        final model:FoxModel = new FoxModel(0, 0, 0);
        model.addMesh(new FoxQuadMesh(size[0], size[1], material, FoxQuadFace.Z));
        target.materials.push(material);
        content = model;
      case 'sphere' | 'cylinder' | 'cone' | 'torus' | 'floor':
        final texture:Null<FoxTexture> = loadTexture(Scene3DData.string(entry, 'asset', ''));
        if (texture != null && type == 'floor' && Scene3DData.float(entry, 'tiling', 1) != 1) texture.wrapMode = foxlite.texture.FoxWrapMode.REPEAT;
        final material:FoxMaterial = createMaterial(entry, texture);
        final segments:Int = Std.int(Math.max(3, Math.min(128, Scene3DData.float(entry, 'segments', 24))));
        final model:FoxModel = new FoxModel(0, 0, 0);
        model.addMesh(switch (type)
        {
          case 'sphere': new foxlite.mesh.FoxSphereMesh(size[0] / 2, segments, Std.int(Math.max(2, segments * 2 / 3)), material);
          case 'cylinder': new foxlite.mesh.FoxCylinderMesh(size[0] / 2, size[0] / 2, size[1], segments, true, material);
          case 'cone': new foxlite.mesh.FoxCylinderMesh(0, size[0] / 2, size[1], segments, true, material);
          case 'torus': new foxlite.mesh.FoxTorusMesh(size[0] / 2, size[1] / 2, Std.int(Math.max(3, segments / 2)), segments, material);
          default: new foxlite.mesh.FoxPlaneMesh(size[0], size[2], segments, segments, true, Scene3DData.float(entry, 'tiling', 1), material);
        });
        target.materials.push(material);
        content = model;
      case 'sprite':
        final texture:Null<FoxTexture> = loadTexture(Scene3DData.string(entry, 'asset', ''));
        final material:FoxMaterial = createMaterial(entry, texture);
        var width:Float = size[0];
        var height:Float = size[1];
        if (texture != null && texture.width > 0 && height <= 0) height = width * texture.height / texture.width;
        final model:FoxModel = new FoxModel(0, 0, 0);
        model.addMesh(new FoxQuadMesh(width, Math.max(0.001, height), material, FoxQuadFace.Z));
        target.materials.push(material);
        content = model;
      case 'model':
        content = loadModel(Scene3DData.string(entry, 'asset', ''));
        target.ownsContent = false;
      case 'pointLight':
        content = new FoxPointLight(0, 0, 0, 0xFFFFFFFF, 1, 8, 1, Scene3DData.bool(entry, 'shadow', false));
      case 'spotLight':
        content = new FoxSpotLight(0, 0, 0, 0xFFFFFFFF, 1, 12, 1, 45, Scene3DData.bool(entry, 'shadow', false));
      case 'directionalLight':
        content = new FoxDirectionalLight(0, 0, 0, 0xFFFFFFFF, 1, Scene3DData.bool(entry, 'shadow', false));
      default:
    }
    if (content == null) return;
    content.name = target.name;
    target.content = content;
    target.node.add(content);
  }

  function applyLook(target:Scene3DNode, entry:Dynamic):Void
  {
    final content:Null<FoxObject> = target.content;
    if (content == null) return;
    final color:FlxColor = Scene3DData.color(entry, 'color', FlxColor.WHITE);
    if (Std.isOfType(content, FoxBaseLight))
    {
      final light:FoxBaseLight = cast content;
      light.colorHex = color;
      light.energy = Scene3DData.float(entry, 'energy', 1);
      if (Std.isOfType(content, FoxPointLight)) (cast content : FoxPointLight).range = Math.max(0.01, Scene3DData.float(entry, 'range', 8));
      else if (Std.isOfType(content, FoxSpotLight)) (cast content : FoxSpotLight).range = Math.max(0.01, Scene3DData.float(entry, 'range', 12));
      return;
    }
    final alpha:Float = Scene3DData.float(entry, 'alpha', 1);
    for (material in target.materials)
    {
      material.setColor(color);
      material.setAlpha(alpha);
      material.blendMode = alpha < 1 ? FoxBlendMode.MIX : FoxBlendMode.NONE;
      material.depthWrite = alpha >= 1;
      material.setEmissiveColor(Scene3DData.color(entry, 'emissive', FlxColor.BLACK));
      material.setRoughness(Scene3DData.float(entry, 'roughness', 0.5));
      material.setMetallic(Scene3DData.float(entry, 'metallic', 0));
    }
    if (Std.isOfType(content, FoxModel)) (cast content : FoxModel).castShadows = Scene3DData.bool(entry, 'castShadows', true);
    final clip:String = Scene3DData.string(entry, 'animation', '');
    if (clip != target.animation)
    {
      target.animation = clip;
      playOn(content, clip, true);
    }
  }

  public function play(name:String, clip:String, loop:Bool = true):Bool
  {
    final target:Null<Scene3DNode> = nodes.get(name);
    if (target == null || target.content == null) return false;
    target.animation = clip;
    return playOn(target.content, clip, loop);
  }

  public function animationNames(name:String):Array<String>
  {
    final player:Null<foxlite.animation.FoxAnimationPlayer> = nodes.get(name)?.content?.animation;
    if (player == null) return [];
    final result:Array<String> = [for (key in player.library.keys()) key];
    result.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
    return result;
  }

  static function playOn(content:FoxObject, clip:String, loop:Bool):Bool
  {
    final player:Null<foxlite.animation.FoxAnimationPlayer> = content.animation;
    if (player == null) return false;
    if (clip.length == 0)
    {
      player.stop();
      return true;
    }
    final animation:Null<foxlite.animation.FoxAnimation> = player.getAnimation(clip);
    if (animation == null) return false;
    animation.loop = loop;
    player.play(clip, 0);
    return true;
  }

  public function resolveAsset(path:String):Null<String>
  {
    if (path == null || path.length == 0) return null;
    final candidates:Array<String> = [path];
    if (basePath.length > 0) candidates.push(haxe.io.Path.join([basePath, path]));
    candidates.push('models/$path');
    candidates.push('images/$path');
    for (candidate in candidates)
    {
      if (lime.utils.Assets.exists('assets/$candidate')) return candidate;
    }
    return null;
  }

  public function loadModel(path:String):Null<FoxObject>
  {
    final resolved:Null<String> = resolveAsset(path);
    if (resolved == null) return null;
    final extension:String = haxe.io.Path.extension(resolved).toLowerCase();
    try
    {
      switch (extension)
      {
        case 'glb':
          return foxlite.loaders.FoxGLTFLoader.loadBinary(resolved)?.scenes[0];
        case 'gltf':
          return foxlite.loaders.FoxGLTFLoader.load(resolved)?.scenes[0];
        case 'obj':
          final model:FoxModel = new FoxModel();
          return model.loadOBJ(resolved) != null ? model : null;
        case 'json':
          final model:FoxModel = new FoxModel();
          return model.loadJSON(resolved) != null ? model : null;
        default:
      }
    }
    catch (_:Dynamic) {}
    return null;
  }

  public function loadTexture(path:String):Null<FoxTexture>
  {
    if (path == null || path.length == 0) return null;
    var full:Null<String> = null;
    final withExtension:String = haxe.io.Path.extension(path).length > 0 ? path : '$path.png';
    for (candidate in [
      withExtension,
      'assets/$withExtension',
      'assets/images/$withExtension',
      basePath.length > 0 ? 'assets/${haxe.io.Path.join([basePath, withExtension])}' : ''
    ])
    {
      if (candidate.length > 0 && lime.utils.Assets.exists(candidate))
      {
        full = candidate;
        break;
      }
    }
    if (full == null) return null;
    try
    {
      return FoxTexture.fromImageRaw(full, true);
    }
    catch (_:Dynamic)
    {
      return null;
    }
  }

  function updateSky():Void
  {
    final environment:Dynamic = Reflect.field(data, 'environment');
    final path:String = Scene3DData.string(environment, 'sky', '');
    if (path == skyPath) return;
    skyPath = path;
    if (sky != null)
    {
      root.remove(sky, true);
      try
      {
        sky.destroy();
      }
      catch (_:Dynamic) {}
      sky = null;
    }
    final texture:Null<FoxTexture> = loadTexture(path);
    if (texture == null) return;
    try
    {
      sky = new foxlite.sky.FoxPanoramaSky(null, texture);
      root.insert(0, sky);
    }
    catch (e:Dynamic)
    {
      sky = null;
      errors.push('sky: $e');
    }
  }

  public function applyEnvironment(scene:FoxScene, camera:FoxCamera):Void
  {
    final environment:Dynamic = Reflect.field(data, 'environment');
    camera.bgColor = Scene3DData.color(environment, 'background', 0xFF202028);
    scene.environment.ambientLight = Scene3DData.color(environment, 'ambient', 0xFF5A5A66);
    scene.environment.fogColor = Scene3DData.color(environment, 'fogColor', 0xFF202028);
    scene.environment.fogStart = Scene3DData.float(environment, 'fogStart', 10);
    scene.environment.fogEnd = Scene3DData.float(environment, 'fogEnd', 60);
    camera.environment = scene.environment;
  }

  public function applyCamera(camera:FoxCamera):Void
  {
    final settings:Dynamic = Reflect.field(data, 'camera');
    final position:Array<Float> = Scene3DData.vector(settings, 'position', 0);
    final rotation:Array<Float> = Scene3DData.vector(settings, 'rotation', 0);
    camera.setPosition(position[0], position[1], position[2]);
    camera.setAngle(rotation[0], rotation[1], rotation[2]);
    camera.fov = Math.max(10, Math.min(150, Scene3DData.float(settings, 'fov', 70)));
  }

  public function worldPosition(name:String):Null<Vector3D>
  {
    final target:Null<FoxObject> = get(name);
    if (target == null) return null;
    final position:Null<Vector3D> = target.globalPosition;
    if (position == null) return new Vector3D(target.x, target.y, target.z);
    return new Vector3D(position.x, position.y, position.z);
  }

  public function destroy():Void
  {
    for (target in nodes) destroyNode(target);
    nodes.clear();
    order = [];
    if (sky != null)
    {
      root.remove(sky, true);
      try
      {
        sky.destroy();
      }
      catch (_:Dynamic) {}
      sky = null;
    }
    try
    {
      root.destroy();
    }
    catch (_:Dynamic) {}
  }
}
#end
