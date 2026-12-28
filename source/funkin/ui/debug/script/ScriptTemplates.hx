package funkin.ui.debug.script;

enum abstract ScriptLanguage(String) to String
{
  var HSCRIPT = 'HScript';
  var LUA = 'Lua';
  var LUAU = 'Luau';
  var LUAJ = 'LuaJ';
  var MULTISCRIPT = 'MultiScript';
  var PYTHON = 'Python';
  var JAVASCRIPT = 'JavaScript';

  public static function fromPath(path:String):ScriptLanguage
  {
    final lower:String = path.toLowerCase();
    if (lower.endsWith('.luau')) return LUAU;
    if (haxe.io.Path.extension(lower).startsWith('luaj')) return LUAJ;
    if (lower.endsWith('.py')) return PYTHON;
    if (lower.endsWith('.js')) return JAVASCRIPT;
    if (lower.endsWith('.ms') || lower.endsWith('.mss')) return MULTISCRIPT;
    if (lower.endsWith('.lua')) return LUA;
    return HSCRIPT;
  }

  public function extension():String
  {
    return switch (cast this : ScriptLanguage)
    {
      case LUA: 'lua';
      case LUAU: 'luau';
      case LUAJ: 'luajx';
      case MULTISCRIPT: 'ms';
      case PYTHON: 'py';
      case JAVASCRIPT: 'js';
      default: 'hxc';
    };
  }
}

class ScriptTemplates
{
  public static final EXTENSIONS:Array<String> = ['.hxc', '.hx', '.hxs', '.hscript', '.lua', '.luau', '.luaj', '.luajx', '.luajxx', '.luajg', '.luajgx', '.ms', '.py', '.js'];

  public static final NAMES:Array<String> = [
    'HScript Song',
    'HScript Module',
    'HScript Stage',
    'HScript Character',
    'Lua Song Script',
    'Lua Stage Script',
    'Luau Song Script',
    'LuaJ Song Script',
    'LuaJ Modchart',
    'LuaJ Global Script',
    'MultiScript Song Script',
    'Python Song Script',
    'JavaScript Song Script'
  ];

  public static final MULTISCRIPT_CALLBACKS:Array<{name:String, args:String}> = [
    {name: 'onCreate', args: ''},
    {name: 'onCreatePost', args: ''},
    {name: 'onUpdate', args: 'elapsed'},
    {name: 'onUpdatePost', args: 'elapsed'},
    {name: 'onBeatHit', args: 'beat'},
    {name: 'onStepHit', args: 'step'},
    {name: 'onNoteHit', args: 'event'},
    {name: 'onNoteMiss', args: 'event'},
    {name: 'onSongStart', args: 'event'},
    {name: 'onSongEnd', args: 'event'},
    {name: 'onCountdownStart', args: 'event'},
    {name: 'onPause', args: 'event'},
    {name: 'onGameOver', args: 'event'},
    {name: 'onDestroy', args: ''}
  ];

  public static final API_FUNCTION_NAMES:Array<String> = [
    'getProperty', 'setProperty', 'getPropertyFromClass', 'setPropertyFromClass', 'callMethod', 'callMethodFromClass', 'makeLuaSprite',
    'makeAnimatedLuaSprite', 'makeGraphic', 'addAnimationByPrefix', 'addAnimationByIndices', 'playAnim', 'characterPlayAnim', 'addLuaSprite',
    'removeLuaSprite', 'luaSpriteExists', 'setObjectCamera', 'scaleObject', 'setGraphicSize', 'updateHitbox', 'screenCenter', 'setScrollFactor',
    'makeLuaText', 'addLuaText', 'removeLuaText', 'setTextString', 'setTextSize', 'setTextColor', 'setTextAlignment', 'doTweenX', 'doTweenY',
    'doTweenAlpha', 'doTweenAngle', 'doTweenZoom', 'doTweenColor', 'noteTweenX', 'noteTweenY', 'noteTweenAlpha', 'noteTweenAngle', 'cancelTween',
    'runTimer', 'cancelTimer', 'getStrumProperty', 'setStrumProperty', 'playSound', 'playMusic', 'cameraShake', 'cameraFlash', 'cameraFade',
    'cameraSetTarget', 'triggerEvent', 'getSongPosition', 'getRandomInt', 'getRandomFloat', 'getRandomBool', 'keyJustPressed', 'keyPressed',
    'keyReleased', 'keyboardJustPressed', 'keyboardPressed', 'keyboardReleased', 'touchJustPressed', 'touchPressed', 'touchJustReleased', 'setGlobal',
    'getGlobal', 'emitEvent', 'getModOption', 'setVar', 'getVar', 'callOnLuas', 'initLuaShader', 'setSpriteShader', 'removeSpriteShader',
    'setCameraShader', 'removeCameraShader', 'setShaderFloat', 'setShaderInt', 'setShaderBool', 'setShaderFloatArray', 'getShaderFloat', 'addModchartEvent', 'setModifier', 'tweenModifier', 'getModifier', 'clearModchart', 'listModifiers',
    'modchartsEnabled', 'registerModifier', 'addLuaScript', 'removeLuaScript', 'isRunning', 'getRunningScripts', 'isModLoaded', 'getModVersion',
    'getModTitle', 'getEnabledMods', 'getModSave', 'setModSave', 'readModFile', 'changeCharacter', 'precacheCharacter'
  ];

  public static final CALLBACK_LIST_LUA:Array<{name:String, args:String}> = [
    {name: 'onCreate', args: ''},
    {name: 'onCreatePost', args: ''},
    {name: 'onUpdate', args: 'elapsed'},
    {name: 'onUpdatePost', args: 'elapsed'},
    {name: 'onBeatHit', args: 'beat'},
    {name: 'onStepHit', args: 'step'},
    {name: 'onSectionHit', args: 'section'},
    {name: 'goodNoteHit', args: 'id, direction, noteType, isSustain, judgement'},
    {name: 'opponentNoteHit', args: 'id, direction, noteType, isSustain, judgement'},
    {name: 'noteMiss', args: 'id, direction, noteType, isSustain'},
    {name: 'noteMissPress', args: 'direction'},
    {name: 'onSongStart', args: ''},
    {name: 'onEndSong', args: ''},
    {name: 'onCountdownStarted', args: ''},
    {name: 'onStartCountdown', args: ''},
    {name: 'onMoveCamera', args: 'focus'},
    {name: 'onUpdateScore', args: 'miss'},
    {name: 'onSoundFinished', args: 'tag'},
    {name: 'onCountdownTick', args: 'counter, step'},
    {name: 'onPause', args: ''},
    {name: 'onResume', args: ''},
    {name: 'onGameOver', args: ''},
    {name: 'onRestart', args: ''},
    {name: 'onEvent', args: 'name, value1, value2, time'},
    {name: 'onTweenCompleted', args: 'tag'},
    {name: 'onTimerCompleted', args: 'tag, loops, loopsLeft'},
    {name: 'onCustomEvent', args: 'name, ...'},
    {name: 'onDestroy', args: ''}
  ];

  public static final HSCRIPT_MODULE_HOOKS:Array<{name:String, args:String}> = [
    {name: 'onReady', args: ''},
    {name: 'onActivate', args: ''},
    {name: 'onDeactivate', args: ''},
    {name: 'onModuleMessage', args: 'sender:String, name:String, data:Dynamic'}
  ];

  public static final HSCRIPT_CALLBACKS:Array<{name:String, event:String}> = [
    {name: 'onCreate', event: 'ScriptEvent'},
    {name: 'onUpdate', event: 'UpdateScriptEvent'},
    {name: 'onBeatHit', event: 'SongTimeScriptEvent'},
    {name: 'onStepHit', event: 'SongTimeScriptEvent'},
    {name: 'onNoteHit', event: 'HitNoteScriptEvent'},
    {name: 'onNoteMiss', event: 'NoteScriptEvent'},
    {name: 'onSongStart', event: 'ScriptEvent'},
    {name: 'onSongEnd', event: 'ScriptEvent'},
    {name: 'onSongEvent', event: 'SongEventScriptEvent'},
    {name: 'onCountdownStart', event: 'CountdownScriptEvent'},
    {name: 'onPause', event: 'PauseScriptEvent'},
    {name: 'onGameOver', event: 'ScriptEvent'},
    {name: 'onDestroy', event: 'ScriptEvent'}
  ];

  /**
   * The file extension of a template, for languages that have more than one.
   */
  public static function extensionOf(name:String):String
  {
    return switch (name)
    {
      case 'LuaJ Modchart': 'luajxx';
      case 'LuaJ Global Script': 'luajg';
      default: language(name).extension();
    };
  }

  public static function language(name:String):ScriptLanguage
  {
    if (name.startsWith('LuaJ')) return LUAJ;
    if (name.startsWith('Luau')) return LUAU;
    if (name.startsWith('Python')) return PYTHON;
    if (name.startsWith('JavaScript')) return JAVASCRIPT;
    if (name.startsWith('MultiScript')) return MULTISCRIPT;
    if (name.startsWith('Lua')) return LUA;
    return HSCRIPT;
  }

  public static function get(name:String, id:String):String
  {
    final className:String = toClassName(id);
    return switch (name)
    {
      case 'MultiScript Song Script': 'fun onCreate() {
  print("Loaded ${id} with MultiScript")
}

fun onBeatHit(beat) {
  if (beat % 4 == 0) game.cameraBopMultiplier += 0.02
}

fun onNoteHit(event) {
}

fun onNoteMiss(event) {
}
';
      case 'HScript Module': 'import funkin.modding.module.Module;
import funkin.modding.events.ScriptEvent;

class ${className}Module extends Module
{
  public function new()
  {
    super(\'${className}Module\');
  }

  override function onReady():Void
  {
  }

  override function onModuleMessage(sender:String, name:String, data:Dynamic):Void
  {
  }

  override function onUpdate(event:UpdateScriptEvent):Void
  {
    super.onUpdate(event);
  }
}
';
      case 'HScript Stage': 'import funkin.play.stage.Stage;
import funkin.modding.events.ScriptEvent;

class ${className}Stage extends Stage
{
  public function new()
  {
    super(\'$id\');
  }

  override function onCreate(event:ScriptEvent):Void
  {
    super.onCreate(event);
  }

  override function onBeatHit(event:SongTimeScriptEvent):Void
  {
    super.onBeatHit(event);
  }
}
';
      case 'HScript Character': 'import funkin.play.character.SparrowCharacter;
import funkin.modding.events.ScriptEvent;

class ${className}Character extends SparrowCharacter
{
  public function new()
  {
    super(\'$id\');
  }

  override function onNoteHit(event:HitNoteScriptEvent):Void
  {
    super.onNoteHit(event);
  }
}
';
      case 'Python Song Script': '# runs on song $id

hits = 0

def onCreate():
    print("Loaded $id with Python")

def onBeatHit(beat):
    pass

def goodNoteHit(id, direction, noteType, isSustain, judgement):
    global hits
    if not isSustain:
        hits += 1

def onEvent(name, value1, value2, time):
    pass
';
      case 'JavaScript Song Script': 'let hits = 0;

function onCreate() {
  console.log("Loaded $id with JavaScript");
}

function onBeatHit(beat) {
}

function goodNoteHit(id, direction, noteType, isSustain, judgement) {
  if (!isSustain) hits++;
}

function onEvent(name, value1, value2, time) {
}
';
      case 'Lua Song Script': '-- runs on song $id

function onCreate()
end

function onBeatHit(beat)
end

function goodNoteHit(id, direction, noteType, isSustain, judgement)
end

function onEvent(name, value1, value2, time)
end
';
      case 'Lua Stage Script': '-- stage $id

function onCreate()
  makeLuaSprite(\'bg\', \'stages/$id/bg\', -600, -200)
  setScrollFactor(\'bg\', 0.9, 0.9)
  addLuaSprite(\'bg\', false)
end

function onBeatHit(beat)
end
';
      case 'LuaJ Song Script': '-- runs on song $id

local label

function onCreatePost()
  label = new FlxText(0, 80, FlxG.width, "$id", 32)
  label.alignment = "center"
  label.cameras = [camHUD]
  add(label)

  untilBeat(8)
  FlxTween.tween(label, {alpha: 0}, 1, {onComplete: t -> label:kill()})
end

function onBeatHit(beat)
  switch beat
    case 16...32 then camGame.zoom += 0.03
    case 32 then cameraFlash("game", "FFFFFF", 1)
  end
end

function goodNoteHit(id, direction, noteType, isSustain, judgement)
end
';
      case 'LuaJ Modchart': '-- modchart of $id

ease {8, 4, "quadOut", 1, "drunk"}
ease {16, 2, "expoOut", 1, "reverse", player = 1}
set {32, 0, "drunk", 0.5, "tipsy"}
add {32, 1, "cubeOut", 360, "confusion"}
func {40, () -> cameraFlash("game", "FFFFFF", 1)}
reset {48, 2, "quadOut"}
';
      case 'LuaJ Global Script': '-- runs in every menu and song

local seconds, label = 0, nil

function onStateCreatePost(state)
  label = new FlxText(0, FlxG.height - 24, FlxG.width - 8, "", 16)
  label.alignment = "right"
  label.scrollFactor.set(0, 0)
  label.cameras = [FlxG.cameras.list[#FlxG.cameras.list]]
  add(label)
end

function onStateSwitch() label = nil end

every(1, () -> do
  seconds++
  if label then label.text = string.format("%02d:%02d", seconds // 60, seconds % 60) end
end)
';
      case 'Luau Song Script': '--!strict
-- runs on song $id

local hits: number = 0

function onCreate()
  print(`script ready on {songId}`)
end

function goodNoteHit(id: number, direction: number, noteType: string, isSustain: boolean, judgement: string)
  if isSustain then return end
  hits += 1
end
';
      default: 'import funkin.play.song.Song;
import funkin.modding.events.ScriptEvent;

class ${className}Song extends Song
{
  public function new()
  {
    super(\'$id\');
  }

  override function onCreate(event:ScriptEvent):Void
  {
    super.onCreate(event);
  }

  override function onBeatHit(event:SongTimeScriptEvent):Void
  {
    super.onBeatHit(event);
  }
}
';
    };
  }

  public static function snippetNames(language:ScriptLanguage):Array<String>
  {
    return switch (language)
    {
      case HSCRIPT: [for (entry in HSCRIPT_CALLBACKS) entry.name].concat([for (entry in HSCRIPT_MODULE_HOOKS) entry.name]);
      case MULTISCRIPT: [for (entry in MULTISCRIPT_CALLBACKS) entry.name];
      default: [for (entry in CALLBACK_LIST_LUA) entry.name];
    };
  }

  public static function snippet(language:ScriptLanguage, name:String):String
  {
    if (language == HSCRIPT)
    {
      for (entry in HSCRIPT_CALLBACKS)
      {
        if (entry.name == name) return '\n  override function $name(event:${entry.event}):Void\n  {\n    super.$name(event);\n  }\n';
      }
      for (entry in HSCRIPT_MODULE_HOOKS)
      {
        if (entry.name == name) return '\n  override function $name(${entry.args}):Void\n  {\n  }\n';
      }
      return '';
    }
    if (language == MULTISCRIPT)
    {
      for (entry in MULTISCRIPT_CALLBACKS) if (entry.name == name) return '\nfun $name(${entry.args}) {\n}\n';
      return '';
    }
    if (language == JAVASCRIPT)
    {
      for (entry in CALLBACK_LIST_LUA)
      {
        if (entry.name != name) continue;
        final args:String = entry.args == 'name, ...' ? 'name, ...args' : entry.args;
        return '\nfunction $name($args) {\n}\n';
      }
      return '';
    }
    if (language == PYTHON)
    {
      for (entry in CALLBACK_LIST_LUA)
      {
        if (entry.name != name) continue;
        final args:String = entry.args == 'name, ...' ? 'name, *args' : entry.args;
        return '\ndef $name($args):\n    pass\n';
      }
      return '';
    }
    for (entry in CALLBACK_LIST_LUA)
    {
      if (entry.name != name) continue;
      if (language == LUAU && entry.args.length > 0 && entry.args != 'name, ...') return '\nfunction $name(${typedArgs(entry.args)})\nend\n';
      return '\nfunction $name(${entry.args})\nend\n';
    }
    return '';
  }

  static function typedArgs(args:String):String
  {
    return [
      for (arg in args.split(','))
      {
        final trimmed:String = arg.trim();
        final type:String = switch (trimmed)
        {
          case 'kind' | 'noteType' | 'judgement' | 'name' | 'tag' | 'value1' | 'value2' | 'step': 'string';
          case 'isSustain': 'boolean';
          case 'value': 'any';
          default: 'number';
        };
        '$trimmed: $type';
      }
    ].join(', ');
  }

  public static function toClassName(id:String):String
  {
    final parts:Array<String> = ~/[^A-Za-z0-9]+/g.split(id);
    final result:String = [for (part in parts) if (part.length > 0) part.charAt(0).toUpperCase() + part.substr(1)].join('');
    if (result.length == 0) return 'Custom';
    return ~/^[0-9]/.match(result) ? 'S$result' : result;
  }
}
