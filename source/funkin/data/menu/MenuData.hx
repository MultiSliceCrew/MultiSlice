package funkin.data.menu;

import flixel.util.FlxColor;
import haxe.Json;

class MenuData
{
  public static final MENUS:Array<String> = ['title', 'main-menu', 'story-menu'];

  public static final MENU_NAMES:Map<String, String> = ['title' => 'Title Screen', 'main-menu' => 'Main Menu', 'story-menu' => 'Story Mode'];

  public static final MAIN_MENU_ACTIONS:Array<String> = ['storymode', 'freeplay', 'online', 'upgrade', 'options', 'credits', 'mods', 'url', 'state', 'none'];

  public static final INTRO_ACTIONS:Array<String> = ['create', 'add', 'clear', 'newgrounds', 'hideNewgrounds', 'skip'];

  public static final PATH_PREFIX:String = 'ui/menus/';

  static final cache:Map<String, Dynamic> = [];

  static final previews:Map<String, Dynamic> = [];

  public static var testing:Null<String> = null;

  public static var onTestExit:Null<Void->Void> = null;

  public static function get(id:String):Dynamic
  {
    final preview:Null<Dynamic> = previews.get(id);
    if (preview != null) return preview;
    final cached:Null<Dynamic> = cache.get(id);
    if (cached != null) return cached;
    final loaded:Dynamic = merge(defaults(id), funkin.util.file.JsonUtil.load(PATH_PREFIX + id, null));
    cache.set(id, loaded);
    return loaded;
  }

  public static function fromFile(id:String):Dynamic
  {
    cache.remove(id);
    final preview:Null<Dynamic> = previews.get(id);
    previews.remove(id);
    final result:Dynamic = get(id);
    if (preview != null) previews.set(id, preview);
    return copy(result);
  }

  public static function setPreview(id:String, data:Null<Dynamic>):Void
  {
    if (data == null) previews.remove(id);
    else
      previews.set(id, copy(data));
  }

  public static function clearCache():Void
  {
    cache.clear();
  }

  public static function startTest(id:String, data:Dynamic, onExit:Void->Void):Void
  {
    setPreview(id, data);
    testing = id;
    onTestExit = onExit;
  }

  public static function checkTestExit(back:Bool):Bool
  {
    if (testing == null || !back) return false;
    final callback:Null<Void->Void> = onTestExit;
    previews.clear();
    testing = null;
    onTestExit = null;
    if (callback != null) callback();
    return true;
  }

  public static function defaults(id:String):Dynamic
  {
    final result:Dynamic = switch (id)
    {
      case 'title': ({
          backgroundColor: '#000000',
          backgroundImage: '',
          galaxy: true,
          music: 'ui/main-menu/freaky-menu/freaky-menu',
          logo: {
            image: 'ui/title/logo-bumpin',
            animation: 'logo bumpin',
            x: 20,
            y: 40,
            scale: 0.7,
            visible: true
          },
          girlfriend: {
            image: 'ui/title/gf-dance-title',
            animation: 'gfDance',
            x: 512,
            y: 50,
            scale: 1,
            visible: true,
            danceLeft: [30, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14],
            danceRight: [15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29]
          },
          enterText: {
            x: #if mobile 50 #else 100 #end,
            y: 576,
            scale: 1,
            visible: true
          },
          intro: [
            {beat: 1, action: 'create', text: ['The', 'Funkin Crew Inc']},
            {beat: 3, action: 'add', text: ['presents']},
            {beat: 4, action: 'clear', text: []},
            {beat: 5, action: 'create', text: ['In association', 'with']},
            {beat: 7, action: 'add', text: ['newgrounds']},
            {beat: 7, action: 'newgrounds', text: []},
            {beat: 8, action: 'clear', text: []},
            {beat: 8, action: 'hideNewgrounds', text: []},
            {beat: 9, action: 'create', text: ['{random1}']},
            {beat: 11, action: 'add', text: ['{random2}']},
            {beat: 12, action: 'clear', text: []},
            {beat: 13, action: 'add', text: ['Friday']},
            {beat: 14, action: 'add', text: ['Night']},
            {beat: 15, action: 'add', text: ['Funkin']},
            {beat: 16, action: 'skip', text: []}
          ]
        } : Dynamic);
      case 'main-menu': ({
          background: 'ui/main-menu/menu-bg',
          flashBackground: 'ui/main-menu/menu-bg-magenta',
          galaxy: true,
          backgroundAlpha: 0.4,
          flashing: true,
          music: 'ui/main-menu/freaky-menu/freaky-menu',
          x: 640,
          spacing: 160,
          scale: 1,
          scrollY: 0.4,
          items: [
            {id: 'storymode', image: 'ui/main-menu/items/story-mode', action: 'storymode', value: ''},
            {id: 'freeplay', image: 'ui/main-menu/items/freeplay', action: 'freeplay', value: ''},
            {id: 'online', image: 'ui/main-menu/items/online', action: 'online', value: ''},
            {id: 'upgrade', image: 'ui/main-menu/items/upgrade', action: 'upgrade', value: ''},
            {id: 'options', image: 'ui/main-menu/items/options', action: 'options', value: ''},
            {id: 'credits', image: 'ui/main-menu/items/credits', action: 'credits', value: ''}
          ]
        } : Dynamic);
      case 'story-menu': ({
          music: 'ui/main-menu/freaky-menu/freaky-menu',
          galaxy: true,
          consoleColor: '#1A0F33',
          consoleAlpha: 0.78,
          edgeColor: '#9B5CFF',
          glowColor: '#C77DFF',
          plateColor: '#26174A',
          screenColor: '#0D0820',
          tracksColor: '#FF7AD9',
          labelColor: '#D9C6FF',
          counterColor: '#A48BD6',
          tracksLabel: 'TRACKS:',
          highScoreLabel: 'HIGH SCORE',
          backgroundAlpha: 0.32,
          warpTransition: true,
          pattern: false,
          patternAlpha: 0.08
        } : Dynamic);
      default: ({} : Dynamic);
    }
    return result;
  }

  public static function merge(base:Dynamic, overlay:Dynamic):Dynamic
  {
    if (overlay == null) return base;
    if (base == null || !isObject(base) || !isObject(overlay)) return overlay;
    final result:Dynamic = copy(base);
    for (field in Reflect.fields(overlay))
    {
      final value:Dynamic = Reflect.field(overlay, field);
      final current:Dynamic = Reflect.field(result, field);
      Reflect.setField(result, field, isObject(current) && isObject(value) ? merge(current, value) : value);
    }
    return result;
  }

  public static function copy(value:Dynamic):Dynamic
  {
    return value == null ? null : Json.parse(Json.stringify(value));
  }

  public static function serialize(value:Dynamic):String
  {
    return Json.stringify(value, null, '  ');
  }

  static function isObject(value:Dynamic):Bool
  {
    return value != null && Reflect.isObject(value) && !Std.isOfType(value, String) && !Std.isOfType(value, Array);
  }

  public static function float(source:Dynamic, field:String, fallback:Float):Float
  {
    final value:Dynamic = source == null ? null : Reflect.field(source, field);
    if (value == null) return fallback;
    if (Std.isOfType(value, Float) || Std.isOfType(value, Int)) return (value : Float);
    final parsed:Float = Std.parseFloat(Std.string(value));
    return Math.isNaN(parsed) ? fallback : parsed;
  }

  public static function string(source:Dynamic, field:String, fallback:String):String
  {
    final value:Dynamic = source == null ? null : Reflect.field(source, field);
    return value == null ? fallback : Std.string(value);
  }

  public static function music(source:Dynamic, fallback:String = 'ui/main-menu/freaky-menu'):funkin.assets.Paths.MusicAssetPathBuilder
  {
    var key:String = string(source, 'music', fallback);
    final parts:Array<String> = key.split('/');
    if (parts.length >= 2 && parts[parts.length - 1] == parts[parts.length - 2]) key = parts.slice(0, parts.length - 1).join('/');
    return funkin.assets.Paths.music(key);
  }

  /**
   * Whether a menu draws the galaxy: the menu has to ask for it and the Galaxy Menu option has to be on.
   */
  public static function galaxy(source:Dynamic):Bool
  {
    return Preferences.galaxyMenu && bool(source, 'galaxy', true);
  }

  public static function bool(source:Dynamic, field:String, fallback:Bool):Bool
  {
    final value:Dynamic = source == null ? null : Reflect.field(source, field);
    return value == null ? fallback : value == true;
  }

  public static function color(source:Dynamic, field:String, fallback:FlxColor):FlxColor
  {
    final value:Dynamic = source == null ? null : Reflect.field(source, field);
    if (value == null) return fallback;
    final parsed:Null<FlxColor> = FlxColor.fromString(Std.string(value));
    return parsed ?? fallback;
  }

  public static function object(source:Dynamic, field:String):Dynamic
  {
    final value:Dynamic = source == null ? null : Reflect.field(source, field);
    return isObject(value) ? value : {};
  }

  public static function array(source:Dynamic, field:String):Array<Dynamic>
  {
    final value:Dynamic = source == null ? null : Reflect.field(source, field);
    return Std.isOfType(value, Array) ? value : [];
  }

  public static function ints(source:Dynamic, field:String, fallback:Array<Int>):Array<Int>
  {
    final list:Array<Dynamic> = array(source, field);
    if (list.length == 0) return fallback;
    return [for (entry in list) Std.int(Std.parseFloat(Std.string(entry)))];
  }

  public static function strings(source:Dynamic, field:String):Array<String>
  {
    return [for (entry in array(source, field)) Std.string(entry)];
  }
}
