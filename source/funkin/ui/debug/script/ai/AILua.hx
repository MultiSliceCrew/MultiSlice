package funkin.ui.debug.script.ai;

import funkin.ui.debug.script.ai.SliceAI;

class AILua
{
  public static function build(intents:Array<AIIntent>, luau:Bool):String
  {
    final functions:Array<{name:String, args:String, body:Array<String>}> = [];
    final get = (name:String, args:String) ->
    {
      for (fn in functions) if (fn.name == name) return fn.body;
      final body:Array<String> = [];
      functions.push({name: name, args: args, body: body});
      return body;
    };

    var usesWave:Bool = false;
    for (intent in intents) for (action in intent.actions) if (action.match(Wave(_, _))) usesWave = true;
    if (usesWave)
    {
      final create:Array<String> = get('onCreatePost', '');
      create.push('strumBaseY = {}');
      create.push('for i = 0, 7 do');
      create.push('  strumBaseY[i] = getPropertyFromGroup(\'strumLineNotes\', i, \'y\')');
      create.push('end');
    }

    for (intent in intents)
    {
      final lines:Array<String> = [];
      for (action in intent.actions) for (line in actionLines(action)) lines.push(line);
      if (intent.every > 1)
      {
        final counter:String = intent.trigger == STEP ? 'curStep' : 'curBeat';
        lines.unshift('if $counter % ${intent.every} == 0 then');
        for (i in 1...lines.length) lines[i] = '  ' + lines[i];
        lines.push('end');
      }

      final targets:Array<{name:String, args:String}> = switch (intent.trigger)
      {
        case CREATE: [{name: 'onCreatePost', args: ''}];
        case UPDATE: [{name: 'onUpdate', args: luau ? 'elapsed: number' : 'elapsed'}];
        case BEAT: [{name: 'onBeatHit', args: ''}];
        case STEP: [{name: 'onStepHit', args: ''}];
        case NOTE_HIT:
          final args:String = luau ? 'id: number, direction: number, noteType: string, isSustain: boolean' : 'id, direction, noteType, isSustain';
          switch (intent.side)
          {
            case 'player': [{name: 'goodNoteHit', args: args}];
            case 'opponent': [{name: 'opponentNoteHit', args: args}];
            default: [{name: 'goodNoteHit', args: args}, {name: 'opponentNoteHit', args: args}];
          }
        case NOTE_MISS: [{name: 'noteMiss', args: luau ? 'id: number, direction: number, noteType: string, isSustain: boolean' : 'id, direction, noteType, isSustain'}];
        case SONG_START: [{name: 'onSongStart', args: ''}];
        case SONG_END: [{name: 'onEndSong', args: ''}];
        case COUNTDOWN: [{name: 'onCountdownStarted', args: ''}];
        case PAUSE: [{name: 'onPause', args: ''}];
        case GAME_OVER: [{name: 'onGameOver', args: ''}];
      }
      for (target in targets)
      {
        final body:Array<String> = get(target.name, target.args);
        for (line in lines) body.push(line);
      }
    }

    final out:Array<String> = [];
    for (fn in functions)
    {
      out.push('function ${fn.name}(${fn.args})');
      for (line in fn.body) out.push('  ' + line);
      out.push('end');
      out.push('');
    }
    return out.join('\n');
  }

  static function luaString(value:String):String
  {
    return "'" + StringTools.replace(StringTools.replace(value, '\\', '\\\\'), "'", "\\'") + "'";
  }

  static function number(value:Float):String
  {
    final text:String = Std.string(Math.round(value * 10000) / 10000);
    return text;
  }

  static function objectName(target:String):String
  {
    return switch (target)
    {
      case 'boyfriend', 'bf': 'boyfriend';
      case 'dad': 'dad';
      case 'gf': 'gf';
      default: target;
    }
  }

  static function actionLines(action:AIAction):Array<String>
  {
    return switch (action)
    {
      case CameraZoom(amount): ['setProperty(\'cameraBopMultiplier\', getProperty(\'cameraBopMultiplier\') + ${number(amount)})'];
      case CameraShake(intensity, duration): ['cameraShake(\'game\', ${number(intensity)}, ${number(duration)})'];
      case CameraFlash(color, duration): ['cameraFlash(\'game\', \'$color\', ${number(duration)})'];
      case Sprite(tag, image, x, y, scale, front):
        final lines:Array<String> = ['makeLuaSprite(\'$tag\', ${luaString(image)}, ${number(x)}, ${number(y)})'];
        if (scale != 1) lines.push('scaleObject(\'$tag\', ${number(scale)}, ${number(scale)})');
        lines.push('addLuaSprite(\'$tag\', ${front ? 'true' : 'false'})');
        lines;
      case Text(tag, content, x, y, size, color):
        [
          'makeLuaText(\'$tag\', ${luaString(content)}, ${x == 0 ? 'screenWidth' : '0'}, ${number(x)}, ${number(y)})',
          'setTextSize(\'$tag\', $size)',
          'setTextColor(\'$tag\', \'$color\')',
          'setTextAlignment(\'$tag\', \'center\')',
          'addLuaText(\'$tag\')'
        ];
      case Move(target, axis, value, duration):
        final name:String = objectName(target);
        ['doTween${axis.toUpperCase()}(\'${name}Move${axis.toUpperCase()}\', \'$name\', ${number(value)}, ${number(duration)}, \'quadOut\')'];
      case Fade(target, alpha, duration):
        final name:String = objectName(target);
        ['doTweenAlpha(\'${name}Fade\', \'$name\', ${number(alpha)}, ${number(duration)}, \'linear\')'];
      case Spin(target, degrees, duration):
        final name:String = objectName(target);
        ['doTweenAngle(\'${name}Spin\', \'$name\', getProperty(\'$name.angle\') + ${number(degrees)}, ${number(duration)}, \'quadOut\')'];
      case Health(amount):
        ['setHealth(math.max(0.01, math.min(2, getHealth() + ${number(amount)})))'];
      case PlaySound(name, volume): ['playSound(${luaString(name)}, ${number(volume)})'];
      case ChangeCharacter(slot, id): ['changeCharacter(\'$slot\', ${luaString(id)})'];
      case SpinStrums(duration):
        [
          'for i = 0, 7 do',
          '  noteTweenAngle(\'strumSpin\' .. i, i, getPropertyFromGroup(\'strumLineNotes\', i, \'angle\') + 360, ${number(duration)}, \'quadOut\')',
          'end'
        ];
      case HudAlpha(alpha, duration): ['doTweenAlpha(\'hudFade\', \'camHUD\', ${number(alpha)}, ${number(duration)}, \'linear\')'];
      case Print(message): ['debugPrint(${luaString(message)})'];
      case Wave(amplitude, speed):
        [
          'for i = 0, 7 do',
          '  if strumBaseY ~= nil and strumBaseY[i] ~= nil then',
          '    setPropertyFromGroup(\'strumLineNotes\', i, \'y\', strumBaseY[i] + math.sin(getSongPosition() / 1000 * ${number(speed)} + i) * ${number(amplitude)})',
          '  end',
          'end'
        ];
      case ScrollSpeed(value): ['setProperty(\'songSpeed\', ${number(value)})'];
    }
  }
}
