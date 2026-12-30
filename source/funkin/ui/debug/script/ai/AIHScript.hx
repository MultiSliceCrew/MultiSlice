package funkin.ui.debug.script.ai;

import funkin.ui.debug.script.ai.SliceAI;

class AIHScript
{
  public static function build(intents:Array<AIIntent>, id:String):String
  {
    final className:String = ScriptTemplates.toClassName(id) + 'Module';
    final functions:Array<{name:String, event:String, body:Array<String>}> = [];
    final get = (name:String, event:String) ->
    {
      for (fn in functions) if (fn.name == name) return fn.body;
      final body:Array<String> = [];
      functions.push({name: name, event: event, body: body});
      return body;
    };

    for (intent in intents)
    {
      final lines:Array<String> = [];
      for (action in intent.actions) for (line in AIHaxeLike.actionLines(action, message -> 'FlxG.log.notice($message);')) lines.push(line);
      final wrapped:Array<String> = AIHaxeLike.wrap(intent, lines, 'event.beat', 'event.step', 'event.note.noteData.getMustHitNote()');
      final target = switch (intent.trigger)
      {
        case CREATE, COUNTDOWN: {name: 'onCountdownStart', event: 'CountdownScriptEvent'};
        case UPDATE: {name: 'onUpdate', event: 'UpdateScriptEvent'};
        case BEAT: {name: 'onBeatHit', event: 'SongTimeScriptEvent'};
        case STEP: {name: 'onStepHit', event: 'SongTimeScriptEvent'};
        case NOTE_HIT: {name: 'onNoteHit', event: 'HitNoteScriptEvent'};
        case NOTE_MISS: {name: 'onNoteMiss', event: 'NoteScriptEvent'};
        case SONG_START: {name: 'onSongStart', event: 'ScriptEvent'};
        case SONG_END: {name: 'onSongEnd', event: 'ScriptEvent'};
        case PAUSE: {name: 'onPause', event: 'PauseScriptEvent'};
        case GAME_OVER: {name: 'onGameOver', event: 'ScriptEvent'};
      }
      final body:Array<String> = get(target.name, target.event);
      for (line in wrapped) body.push(line);
    }

    final out:Array<String> = [
      'import flixel.FlxG;',
      'import flixel.text.FlxText;',
      'import flixel.tweens.FlxEase;',
      'import flixel.tweens.FlxTween;',
      'import flixel.util.FlxColor;',
      'import funkin.Conductor;',
      'import funkin.Paths;',
      'import funkin.audio.FunkinSound;',
      'import funkin.graphics.FunkinSprite;',
      'import funkin.modding.events.ScriptEvent;',
      'import funkin.modding.module.Module;',
      'import funkin.play.PlayState;',
      'import funkin.play.event.ChangeCharacterSongEvent;',
      '',
      'class $className extends Module',
      '{'
    ];
    for (field in AIHaxeLike.fields(intents))
    {
      final parts:Array<String> = field.split(':');
      out.push(switch (parts[0])
      {
        case 'sprite': '  var ${parts[1]}:FunkinSprite = null;';
        case 'text': '  var ${parts[1]}:FlxText = null;';
        default: '  var ${parts[1]}:Array<Float> = null;';
      });
      out.push('');
    }
    out.push('  public function new()');
    out.push('  {');
    out.push('    super(${AIHaxeLike.str(id)});');
    out.push('  }');
    for (fn in functions)
    {
      out.push('');
      out.push('  override function ${fn.name}(event:${fn.event}):Void');
      out.push('  {');
      out.push('    super.${fn.name}(event);');
      out.push('    var game:PlayState = PlayState.instance;');
      out.push('    if (game == null) return;');
      for (line in fn.body) out.push('    ' + line);
      out.push('  }');
    }
    out.push('}');
    out.push('');
    return AIHaxeLike.usedOnly(out);
  }
}
