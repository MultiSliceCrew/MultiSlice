package funkin.modding.lua.luaj;

#if (FEATURE_LUAJ && FEATURE_FOXLITE)
import flixel.FlxSprite;
import flixel.util.FlxColor;
import foxlite.FoxModel;
import foxlite.FoxObject;
import foxlite.FoxShader;
import foxlite.group.FoxObjectGroup;
import foxlite.lights.FoxAreaLight;
import foxlite.lights.FoxBaseLight;
import foxlite.lights.FoxDirectionalLight;
import foxlite.lights.FoxPointLight;
import foxlite.lights.FoxSpotLight;
import foxlite.material.FoxBlendMode;
import foxlite.material.FoxMaterial;
import foxlite.material.FoxTriangleFace;
import foxlite.mesh.FoxMesh;
import foxlite.sprite.FoxSprite;
import foxlite.texture.FoxTexture;
import funkin.graphics.FunkinSprite;
import funkin.graphics.scene3d.Scene3DInstance;
import funkin.modding.lua.LuaScriptManager;
import funkin.modding.lua.PsychDrawOrder;
import funkin.modding.lua.luaj.LuaJPhysics3D.LuaJBody3D;
import funkin.modding.lua.luaj.LuaJScene3D.LuaJTilt3D;
import funkin.play.PlayState;

/**
 * The 3D functions behind `scene3D` and `turn3D`.
 */
@:access(funkin.modding.lua.LuaFunctions)
class LuaJ3D
{
  static var functions:Null<Map<String, Dynamic>> = null;

  static var loader:Null<Scene3DInstance> = null;

  static final sizes:haxe.ds.WeakMap<FoxObject, {size:Array<Float>, round:Bool}> = new haxe.ds.WeakMap();

  static final scenes:haxe.ds.WeakMap<FoxObject, LuaJScene3D> = new haxe.ds.WeakMap();

  public static function find(name:String):Dynamic
  {
    if (functions == null) functions = [
      'make3DScene' => makeScene, 'add3DScene' => addScene, 'remove3DScene' => removeScene, 'set3DSky' => setSky, 'set3DAmbient' => setAmbient, 'set3DFog' => setFog,
      'make3DCube' => makeCube, 'make3DPlane' => makePlane, 'make3DShape' => makeShape, 'make3DModel' => makeModel, 'make3DSprite' => makeSprite,
      'make3DGroup' => makeGroup, 'add3DLight' => addLight, 'set3DColor' => setColor, 'set3DTexture' => setTexture, 'set3DPosition' => setPosition,
      'set3DAngle' => setAngle, 'set3DScale' => setScale, 'play3DAnimation' => playAnimation, 'stop3DAnimation' => stopAnimation,
      'get3DAnimations' => animationNames, 'remove3DObject' => removeObject, 'add3DPhysics' => addPhysics, 'add3DBody' => addBody, 'tilt3D' => tilt
    ];
    return functions.get(name);
  }

  static function assets():Scene3DInstance
  {
    if (loader == null) loader = new Scene3DInstance({name: 'luaj', objects: []});
    return loader;
  }

  static function keep(tag:Null<String>, object:Dynamic):Void
  {
    if (tag != null && tag.length > 0) MultiSlice.setGlobal('lua:$tag', object);
  }

  static function sceneOf(parent:Dynamic):Null<LuaJScene3D>
  {
    return Std.isOfType(parent, LuaJScene3D) ? cast parent : scenes.get(parent);
  }

  static function place(tag:Null<String>, parent:Dynamic, object:FoxObject, ?size:Array<Float>, round:Bool = false):FoxObject
  {
    final scene:Null<LuaJScene3D> = sceneOf(parent);
    if (Std.isOfType(parent, LuaJScene3D)) (cast parent : LuaJScene3D).add(object);
    else if (Std.isOfType(parent, FoxObjectGroup)) (cast parent : FoxObjectGroup).add(object);
    else
      throw '3D objects go in a scene or in a group';
    if (scene != null) scenes.set(object, scene);
    if (size != null) sizes.set(object, {size: size, round: round});
    if (tag != null) object.name = tag;
    keep(tag, object);
    return object;
  }

  static function isColor(value:Dynamic):Bool
  {
    if (value == null) return false;
    if (!Std.isOfType(value, String)) return Std.isOfType(value, Int) || Std.isOfType(value, Float);
    return ~/^(#|0x)?[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.match(value) || FlxColor.fromString(value) != null;
  }

  static function textureOf(value:Dynamic):Null<FoxTexture>
  {
    if (!Std.isOfType(value, String) || (value : String).length == 0) return null;
    final name:String = value;
    return assets().loadTexture(name) ?? assets().loadTexture('images/$name') ?? assets().loadTexture('shared/images/$name');
  }

  static function material(paint:Dynamic, tile:Dynamic):FoxMaterial
  {
    final texture:Null<FoxTexture> = isColor(paint) ? null : textureOf(paint);
    final flags:Array<String> = texture == null ? ['SOLID', 'FOG'] : ['FOG'];
    final result:FoxMaterial = new FoxMaterial(FoxShader.fromAsset(FoxShader.BASIC, flags));
    result.culling = FoxTriangleFace.NONE;
    result.setRoughness(0.6);
    if (texture != null)
    {
      applyTiling(texture, result, tile);
      result.textures.set('bitmap', texture);
      result.alphaScissor = 0.05;
    }
    else if (isColor(paint)) result.setColor(LuaFunctions.parseColor(paint, FlxColor.WHITE));
    return result;
  }

  static function applyTiling(texture:FoxTexture, material:FoxMaterial, tile:Dynamic):Void
  {
    final amount:Float = LuaFunctions.toFloat(tile, 1);
    if (amount != 1) texture.wrapMode = foxlite.texture.FoxWrapMode.REPEAT;
    material.params.set('uvScale', [amount, amount]);
  }

  static function modelWith(mesh:FoxMesh):FoxModel
  {
    final model:FoxModel = new FoxModel(0, 0, 0);
    model.addMesh(mesh);
    return model;
  }

  static function makeScene(?tag:String, width:Float = 1280, height:Float = 720):LuaJScene3D
  {
    final scene:LuaJScene3D = new LuaJScene3D(Std.int(Math.max(16, width)), Std.int(Math.max(16, height)));
    keep(tag, scene);
    return scene;
  }

  static function addScene(scene:LuaJScene3D, front:Bool = false):Void
  {
    final scripts:Null<LuaScriptManager> = LuaScriptManager.current;
    final game:Null<PlayState> = PlayState.instance;
    if (scripts != null && game != null && scripts.game == game && FlxG.state != null)
    {
      if (front)
      {
        scene.cameras = [game.camCutscene];
        game.add(scene);
        return;
      }
      scene.cameras = [game.camGame];
      final character:Null<FlxSprite> = PsychDrawOrder.lowestCharacter(game);
      if (character == null) scripts.addBehind(scene);
      else
        PsychDrawOrder.insertBehind(game, character, scene);
      scene.scrollFactor.set();
      return;
    }
    if (front) FlxG.state.add(scene);
    else
      FlxG.state.insert(0, scene);
  }

  public static function removeScene(scene:LuaJScene3D):Void
  {
    final game:Null<PlayState> = PlayState.instance;
    if (game != null && PsychDrawOrder.members(game).contains(scene)) PsychDrawOrder.remove(game, scene, true);
    else
      FlxG.state.remove(scene, true);
  }

  static function setSky(scene:LuaJScene3D, value:Dynamic):Void
  {
    final texture:Null<FoxTexture> = isColor(value) ? null : textureOf(value);
    var color:FlxColor = isColor(value) ? LuaFunctions.parseColor(value, FlxColor.BLACK) : FlxColor.BLACK;
    color.alpha = 255;
    scene.setSky(color, texture);
  }

  static function setAmbient(scene:LuaJScene3D, value:Dynamic):Void
  {
    scene.setAmbient(LuaFunctions.parseColor(value, FlxColor.WHITE));
  }

  static function setFog(scene:LuaJScene3D, ?color:Dynamic, from:Float = 1, to:Float = 20):Void
  {
    scene.setFog(color == null ? null : LuaFunctions.parseColor(color, FlxColor.WHITE), from, to);
  }

  static function makeCube(tag:Null<String>, parent:Dynamic, width:Float, height:Float, depth:Float, ?paint:Dynamic, ?tile:Dynamic):FoxObject
  {
    return place(tag, parent, modelWith(new foxlite.mesh.FoxCubeMesh(width, height, depth, material(paint, tile))), [width, height, depth]);
  }

  static function makePlane(tag:Null<String>, parent:Dynamic, width:Float, height:Float, ?paint:Dynamic, ?tile:Dynamic, ?facing:String):FoxObject
  {
    final paintWith:FoxMaterial = material(paint, tile);
    return switch (facing)
    {
      case 'z' | null: place(tag, parent, modelWith(new foxlite.mesh.FoxQuadMesh(width, height, paintWith, foxlite.mesh.FoxQuadFace.Z)), [width, height, 0.02]);
      case 'x': place(tag, parent, modelWith(new foxlite.mesh.FoxQuadMesh(width, height, paintWith, foxlite.mesh.FoxQuadFace.X)), [0.02, height, width]);
      default: place(tag, parent, modelWith(new foxlite.mesh.FoxPlaneMesh(width, height, 1, 1, true, 1, paintWith)), [width, 0.02, height]);
    };
  }

  static function makeShape(tag:Null<String>, parent:Dynamic, shape:String, width:Float = 1, ?height:Null<Float>, ?paint:Dynamic, ?tile:Dynamic,
      sides:Float = 24):FoxObject
  {
    final segments:Int = Std.int(Math.max(3, Math.min(96, sides)));
    final paintWith:FoxMaterial = material(paint, tile);
    final radius:Float = width / 2;
    final tall:Float = height ?? width;
    return switch (shape)
    {
      case 'cylinder': place(tag, parent, modelWith(new foxlite.mesh.FoxCylinderMesh(radius, radius, tall, segments, true, paintWith)), [width, tall, width]);
      case 'cone': place(tag, parent, modelWith(new foxlite.mesh.FoxCylinderMesh(0, radius, tall, segments, true, paintWith)), [width, tall, width]);
      case 'torus':
        final tube:Float = (height ?? width / 3) / 2;
        place(tag, parent, modelWith(new foxlite.mesh.FoxTorusMesh(radius - tube, tube, Std.int(Math.max(3, segments / 2)), segments, paintWith)),
          [width, width, tube * 2]);
      case 'capsule':
        final long:Float = height ?? width * 2;
        place(tag, parent, modelWith(new foxlite.mesh.FoxCapsuleMesh(radius, long, segments, 8, paintWith)), [width, long, width]);
      default:
        place(tag, parent, modelWith(new foxlite.mesh.FoxSphereMesh(radius, segments, Std.int(Math.max(2, segments * 2 / 3)), paintWith)),
          [width, width, width], true);
    };
  }

  static function makeModel(tag:Null<String>, parent:Dynamic, name:String):Null<FoxObject>
  {
    var found:Null<FoxObject> = null;
    final names:Array<String> = haxe.io.Path.extension(name).length > 0 ? [name] : [for (extension in ['glb', 'gltf', 'obj', 'json']) '$name.$extension'];
    for (file in names)
    {
      found = assets().loadModel(file);
      if (found != null) break;
    }
    if (found == null) throw '3D model not found: $name';
    final holder:FoxObjectGroup = new FoxObjectGroup(0, 0, 0, false);
    holder.add(found);
    return place(tag, parent, holder, [1, 1, 1]);
  }

  static function targetSprite(value:Dynamic):Null<FlxSprite>
  {
    if (Std.isOfType(value, FlxSprite)) return cast value;
    if (value == null) return null;
    final name:String = Std.string(value);
    final scripts:Null<LuaScriptManager> = LuaScriptManager.current;
    final known:Null<FlxSprite> = scripts == null ? null : LuaFunctions.getCharacter(scripts.game, name) ?? LuaFunctions.getObject(scripts, name);
    if (known != null) return known;
    final created:FunkinSprite = new FunkinSprite();
    created.loadTexture(funkin.modding.psych.PsychImages.key(name));
    return created;
  }

  static function makeSprite(tag:Null<String>, parent:Dynamic, value:Dynamic, ?size:Null<Float>, x:Float = 0, y:Float = 0, z:Float = 0,
      light:Bool = true):Null<FoxObject>
  {
    final target:Null<FlxSprite> = targetSprite(value);
    if (target == null) return null;
    final tall:Float = Math.max(1, target.height);
    final model:FoxSprite = new FoxSprite(target, foxlite.sprite.FoxBillboard.NONE, size == null ? 0.01 : size / tall);
    model.lit = light;
    model.ignoreVisible = true;
    final inGame:Bool = LuaScriptManager.current != null && target.container != null;
    model.updateTarget = !inGame;
    if (inGame) target.visible = false;
    model.setPosition(x, y, z);
    final units:Float = model.pixelSize;
    return place(tag, parent, model, [target.width * units, target.height * units, 0.05]);
  }

  static function makeGroup(tag:Null<String>, parent:Dynamic):FoxObject
  {
    return place(tag, parent, new FoxObjectGroup(0, 0, 0, false));
  }

  static function addLight(tag:Null<String>, parent:Dynamic, kind:String = 'sun', ?color:Dynamic, power:Float = 1, ?x:Null<Float>, ?y:Null<Float>,
      ?z:Null<Float>, shadow:Bool = false):FoxObject
  {
    final tint:FlxColor = LuaFunctions.parseColor(color, FlxColor.WHITE);
    sceneOf(parent)?.dimForLights();
    final light:FoxBaseLight = switch (kind)
    {
      case 'point': new FoxPointLight(x ?? 0, y ?? 3, z ?? 0, tint, power, 12, 1, shadow);
      case 'spot': new FoxSpotLight(x ?? 0, y ?? 3, z ?? 0, tint, power, 16, 1, 45, shadow);
      case 'area': new FoxAreaLight(x ?? 0, y ?? 3, z ?? 0, tint, power);
      default: new FoxDirectionalLight(0, 0, 0, tint, power, shadow);
    };
    if (kind != 'point' && kind != 'spot' && kind != 'area') light.setAngle(x ?? -50, y ?? 30, z ?? 0);
    return place(tag, parent, light);
  }

  static function eachModel(object:Dynamic, run:FoxModel->Void):Void
  {
    if (Std.isOfType(object, FoxModel)) run(cast object);
    if (Std.isOfType(object, FoxObjectGroup)) for (member in (cast object : FoxObjectGroup).members) eachModel(member, run);
  }

  static function ownMaterial(model:FoxModel, index:Int):Null<FoxMaterial>
  {
    final current:Null<FoxMaterial> = model.perMeshMaterialOverride[index];
    if (current != null) return current;
    final shared:Null<FoxMaterial> = model.getMaterial(index);
    if (shared == null) return null;
    final copy:FoxMaterial = shared.copy();
    model.perMeshMaterialOverride[index] = copy;
    return copy;
  }

  static function setColor(object:Dynamic, value:Dynamic):Void
  {
    final color:FlxColor = LuaFunctions.parseColor(value, FlxColor.WHITE);
    if (Std.isOfType(object, FoxBaseLight))
    {
      (cast object : FoxBaseLight).colorHex = color;
      return;
    }
    if (Std.isOfType(object, FoxSprite))
    {
      final target:Dynamic = (cast object : FoxSprite).target;
      if (Std.isOfType(target, FlxSprite)) (cast target : FlxSprite).color = color;
      return;
    }
    eachModel(object, model ->
    {
      for (index in 0...model.meshes.length)
      {
        final own:Null<FoxMaterial> = ownMaterial(model, index);
        if (own == null) continue;
        own.setColor(color);
        own.blendMode = color.alpha < 255 ? FoxBlendMode.MIX : FoxBlendMode.NONE;
        own.depthWrite = color.alpha == 255;
      }
    });
  }

  static function setTexture(object:Dynamic, name:String, ?tile:Dynamic):Void
  {
    if (Std.isOfType(object, FoxSprite))
    {
      final target:Dynamic = (cast object : FoxSprite).target;
      if (Std.isOfType(target, FunkinSprite)) (cast target : FunkinSprite).loadTexture(funkin.modding.psych.PsychImages.key(name));
      return;
    }
    if (textureOf(name) == null) throw 'image not found: $name';
    eachModel(object, model ->
    {
      for (index in 0...model.meshes.length) model.perMeshMaterialOverride[index] = material(name, tile);
    });
  }

  static function setPosition(object:FoxObject, ?x:Null<Float>, ?y:Null<Float>, ?z:Null<Float>):Void
  {
    object.setPosition(x ?? object.x, y ?? object.y, z ?? object.z);
  }

  static function setAngle(object:FoxObject, ?x:Null<Float>, ?y:Null<Float>, ?z:Null<Float>):Void
  {
    object.setAngle(x ?? object.angleX, y ?? object.angleY, z ?? object.angleZ);
  }

  static function setScale(object:FoxObject, ?x:Null<Float>, ?y:Null<Float>, ?z:Null<Float>):Void
  {
    final first:Float = x ?? 1;
    object.setScale(first, y ?? first, z ?? first);
  }

  static function playerOf(object:Dynamic):Null<foxlite.animation.FoxAnimationPlayer>
  {
    if (object == null) return null;
    final own:Null<foxlite.animation.FoxAnimationPlayer> = (cast object : FoxObject).animation;
    if (own != null) return own;
    if (Std.isOfType(object, FoxObjectGroup)) for (member in (cast object : FoxObjectGroup).members)
    {
      final found:Null<foxlite.animation.FoxAnimationPlayer> = playerOf(member);
      if (found != null) return found;
    }
    return null;
  }

  static function animationNames(object:Dynamic):Array<String>
  {
    final player:Null<foxlite.animation.FoxAnimationPlayer> = playerOf(object);
    if (player == null) return [];
    final names:Array<String> = [for (name in player.library.keys()) name];
    names.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
    return names;
  }

  static function playAnimation(object:Dynamic, ?name:String, loop:Bool = true, speed:Float = 1, reversed:Bool = false):Bool
  {
    final player:Null<foxlite.animation.FoxAnimationPlayer> = playerOf(object);
    if (player == null) return false;
    final chosen:Null<String> = name ?? animationNames(object)[0];
    final animation:Null<foxlite.animation.FoxAnimation> = chosen == null ? null : player.getAnimation(chosen);
    if (animation == null) return false;
    animation.loop = loop;
    player.timeScale = speed;
    player.play(chosen, reversed ? animation.duration : 0, reversed);
    return true;
  }

  static function stopAnimation(object:Dynamic):Void
  {
    playerOf(object)?.stop();
  }

  static function removeObject(object:FoxObject):Void
  {
    final scene:Null<LuaJScene3D> = scenes.get(object);
    scene?.physics?.remove(object);
    if (Std.isOfType(object.parent, FoxObjectGroup)) (cast object.parent : FoxObjectGroup).remove(object, true);
    else
      scene?.remove(object, true);
    object.destroy();
  }

  static function addPhysics(scene:LuaJScene3D, ?gravity:Null<Float>, ?floor:Dynamic):Void
  {
    final physics:LuaJPhysics3D = scene.usePhysics();
    if (gravity != null) physics.gravity = gravity;
    if (floor == false) physics.floor = null;
    else if (floor != null) physics.floor = LuaFunctions.toFloat(floor);
    else if (physics.floor == null) physics.floor = 0;
  }

  static function addBody(object:FoxObject, mass:Float = 1, ?bounce:Null<Float>, ?shape:String):Null<LuaJBody3D>
  {
    final scene:Null<LuaJScene3D> = scenes.get(object);
    if (scene == null) return null;
    if (scene.physics == null) addPhysics(scene);
    final known = sizes.get(object);
    final round:Bool = shape == null ? known?.round == true : (shape == 'sphere' || shape == 'ball' || shape == 'esfera');
    final body:LuaJBody3D = new LuaJBody3D(object, mass, bounce ?? 0.2, known?.size ?? [1, 1, 1], round);
    scene.usePhysics().add(body);
    return body;
  }

  static function tilt(tag:Null<String>, target:Dynamic):Null<LuaJTilt3D>
  {
    final sprite:Null<FlxSprite> = targetSprite(target);
    if (sprite == null) return null;
    final result:LuaJTilt3D = new LuaJTilt3D(sprite);
    keep(tag, result);
    final game:Null<PlayState> = PlayState.instance;
    if (game != null && FlxG.state == game && PsychDrawOrder.members(game).contains(sprite))
    {
      PsychDrawOrder.insertBehind(game, sprite, result.scene);
      result.scene.scrollFactor.set();
      return result;
    }
    final holder:Null<flixel.group.FlxGroup.FlxTypedGroup<flixel.FlxBasic>> = cast sprite.container;
    final index:Int = holder == null ? -1 : holder.members.indexOf(sprite);
    result.scene.zIndex = sprite.zIndex;
    if (index >= 0) holder.insert(index + 1, result.scene);
    else
      FlxG.state.add(result.scene);
    return result;
  }
}
#end
