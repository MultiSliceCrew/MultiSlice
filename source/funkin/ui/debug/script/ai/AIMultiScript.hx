package funkin.ui.debug.script.ai;

import funkin.ui.debug.script.ai.SliceAI;

class AIMultiScript
{
  public static function build(intents:Array<AIIntent>):String
  {
    final functions:Array<{name:String, args:String, body:Array<String>}> = [];
    final get = (name:String, args:String) ->
    {
      for (fn in functions) if (fn.name == name) return fn.body;
      final body:Array<String> = [];
      functions.push({name: name, args: args, body: body});
      return body;
    };

    for (intent in intents)
    {
      final lines:Array<String> = [];
      for (action in intent.actions)
      {
        for (line in AIHaxeLike.actionLines(action, message -> 'print($message);'))
        {
          var converted:String = StringTools.endsWith(line, ';') ? line.substr(0, line.length - 1) : line;
          converted = StringTools.replace(converted, 'FlxColor.fromString(', 'color(');
          converted = StringTools.replace(converted, 'Math.', 'math.');
          lines.push(converted);
        }
      }
      final wrapped:Array<String> = AIHaxeLike.wrap(intent, lines, 'beat', 'step', 'event.note.noteData.getMustHitNote()');
      final target = switch (intent.trigger)
      {
        case CREATE: {name: 'onCreate', args: ''};
        case UPDATE: {name: 'onUpdate', args: 'elapsed'};
        case BEAT: {name: 'onBeatHit', args: 'beat'};
        case STEP: {name: 'onStepHit', args: 'step'};
        case NOTE_HIT: {name: 'onNoteHit', args: 'event'};
        case NOTE_MISS: {name: 'onNoteMiss', args: 'event'};
        case SONG_START: {name: 'onSongStart', args: 'event'};
        case SONG_END: {name: 'onSongEnd', args: 'event'};
        case COUNTDOWN: {name: 'onCountdownStart', args: 'event'};
        case PAUSE: {name: 'onPause', args: 'event'};
        case GAME_OVER: {name: 'onGameOver', args: 'event'};
      }
      final body:Array<String> = get(target.name, target.args);
      for (line in wrapped) body.push(line);
    }

    final out:Array<String> = [
      'import funkin.play.event.ChangeCharacterSongEvent',
      ''
    ];
    final fields:Array<String> = AIHaxeLike.fields(intents);
    for (field in fields) out.push('var ' + field.split(':')[1] + ' = null');
    if (fields.length > 0) out.push('');
    for (fn in functions)
    {
      out.push('fun ${fn.name}(${fn.args}) {');
      for (line in fn.body) out.push('  ' + line);
      out.push('}');
      out.push('');
    }
    return AIHaxeLike.usedOnly(out);
  }
}
