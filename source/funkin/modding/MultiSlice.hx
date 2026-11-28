package funkin.modding;

import funkin.play.PlayState;
import funkin.play.modchart.ModchartData;
import funkin.play.modchart.ModchartData.ModchartEventData;
import funkin.play.modchart.ModchartManager;
import funkin.play.notes.Strumline;
import funkin.play.stage.Stage3D;

class MultiSlice
{
  public static final ENGINE_NAME:String = 'MultiSlice';

  public static function getVersion():String
  {
    return Constants.VERSION;
  }

  public static function getPlatform():String
  {
    #if android
    return 'android';
    #elseif ios
    return 'ios';
    #elseif windows
    return 'windows';
    #elseif mac
    return 'mac';
    #elseif linux
    return 'linux';
    #elseif web
    return 'web';
    #else
    return 'unknown';
    #end
  }

  public static function isMobile():Bool
  {
    #if mobile
    return true;
    #else
    return false;
    #end
  }

  public static function isDesktop():Bool
  {
    #if desktop
    return true;
    #else
    return false;
    #end
  }

  public static function has3D():Bool
  {
    return Stage3D.isSupported();
  }

  public static function getPlayState():Null<PlayState>
  {
    return PlayState.instance;
  }

  public static function getStrumline(player:Bool = true):Null<Strumline>
  {
    final state:Null<PlayState> = PlayState.instance;
    if (state == null) return null;
    return player ? state.playerStrumline : state.opponentStrumline;
  }

  public static function setScrollSpeed(speed:Float, player:Bool = true):Void
  {
    final strumline:Null<Strumline> = getStrumline(player);
    if (strumline != null) strumline.scrollSpeed = speed;
  }

  public static function getModchart():Null<ModchartManager>
  {
    final state:Null<PlayState> = PlayState.instance;
    if (state == null || !Preferences.modcharts) return null;
    if (state.modchart == null) state.modchart = new ModchartManager(ModchartData.createEmpty(), state.opponentStrumline, state.playerStrumline);
    return state.modchart;
  }

  public static function addModchartEvent(beat:Float, target:String, lane:Int, modifier:String, value:Float, duration:Float = 0,
      ease:String = 'linear'):Bool
  {
    final manager:Null<ModchartManager> = getModchart();
    if (manager == null || !ModchartData.MODIFIERS.contains(modifier)) return false;
    final event:ModchartEventData = {
      beat: beat,
      duration: Math.max(0, duration),
      target: ModchartData.TARGETS.contains(target) ? target : 'player',
      lane: lane < -1 || lane > 3 ? -1 : lane,
      modifier: modifier,
      value: value,
      ease: ease
    };
    manager.data.events.push(event);
    manager.refresh();
    return true;
  }

  public static function clearModchart():Void
  {
    final manager:Null<ModchartManager> = getModchart();
    if (manager == null) return;
    manager.reset();
    manager.setData(ModchartData.createEmpty());
  }

  public static function getModchartValue(modifier:String, player:Bool = true, lane:Int = 0):Float
  {
    final manager:Null<ModchartManager> = getModchart();
    if (manager == null) return ModchartData.getDefaultValue(modifier);
    return manager.timeline.getValue(player ? 1 : 0, lane, modifier, Conductor.instance.currentBeatTime);
  }

  public static function getStage3D():Null<Stage3D>
  {
    return Stage3D.current;
  }

  public static function tweenCamera3D(values:Dynamic, duration:Float = 0, ?ease:Float->Float):Void
  {
    Stage3D.current?.tweenCamera(values, duration, ease);
  }

  public static function resetCamera3D():Void
  {
    Stage3D.current?.resetCamera();
  }

  public static function addModel(name:String, assetPath:String, x:Float = 0, y:Float = 0, depth:Float = 0, zIndex:Int = 0, scale:Float = 1):Dynamic
  {
    #if FEATURE_FOXLITE
    final target:Null<Stage3D> = Stage3D.current;
    if (target == null) return null;
    return target.addModel({
      name: name,
      assetPath: assetPath,
      position: [x, y],
      depth: depth,
      rotation: [0, 0, 0],
      scale: [scale, scale, scale],
      zIndex: zIndex,
      visible: true
    });
    #else
    return null;
    #end
  }

  public static function getModel(name:String):Dynamic
  {
    #if FEATURE_FOXLITE
    return Stage3D.current?.getModel(name);
    #else
    return null;
    #end
  }

  public static function setPropPerspective(prop:flixel.FlxSprite, rotationX:Float, rotationY:Float, rotationZ:Float, depth:Float = 0):Void
  {
    #if FEATURE_FOXLITE
    final target:Null<Stage3D> = Stage3D.current;
    if (target == null || prop == null) return;
    if (target.hasPerspectiveSprite(prop))
    {
      target.setPropRotation(prop, rotationX, rotationY, rotationZ);
      target.setPropDepth(prop, depth);
    }
    else
    {
      target.addPerspectiveSprite(prop, [rotationX, rotationY, rotationZ], depth, prop.zIndex, true);
    }
    #end
  }

  public static function hasGifSupport():Bool
  {
    #if FEATURE_GIFS
    return true;
    #else
    return false;
    #end
  }

  public static function createGif(x:Float, y:Float, path:String, ?frameRate:Float, ?looped:Bool):funkin.graphics.FunkinSprite
  {
    final sprite:funkin.graphics.FunkinSprite = new funkin.graphics.FunkinSprite(x, y);
    sprite.loadGif(path, null, 'gif', frameRate, looped);
    return sprite;
  }

  public static function loadShader(key:String):Null<flixel.addons.display.FlxRuntimeShader>
  {
    final pair = funkin.assets.Paths.shaderPair(key);
    final fragment:Null<String> = pair.fragment != null ? openfl.utils.Assets.getText(pair.fragment.toString()) : null;
    final vertex:Null<String> = pair.vertex != null ? openfl.utils.Assets.getText(pair.vertex.toString()) : null;
    if (fragment == null && vertex == null) return null;
    return new flixel.addons.display.FlxRuntimeShader(fragment, vertex);
  }

  public static function applyShaderToCamera(camera:flixel.FlxCamera, shader:Null<openfl.display.Shader>):Void
  {
    if (camera == null) return;
    camera.filters = shader == null ? [] : [new openfl.filters.ShaderFilter(shader)];
  }

  public static function callScript(className:String, functionName:String, ?args:Array<Dynamic>):Dynamic
  {
    return CppiaScripts.call(className, functionName, args);
  }
}
