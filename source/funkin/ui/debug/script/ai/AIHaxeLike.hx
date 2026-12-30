package funkin.ui.debug.script.ai;

import funkin.ui.debug.script.ai.SliceAI;

class AIHaxeLike
{
  public static function str(value:String):String
  {
    return '"' + StringTools.replace(StringTools.replace(value, '\\', '\\\\'), '"', '\\"') + '"';
  }

  public static function usedOnly(lines:Array<String>):String
  {
    final imports:EReg = ~/^import [\w.]*?(\w+);?$/;
    final code:String = [for (line in lines) if (!imports.match(line)) line].join('\n');
    return [
      for (line in lines) if (!imports.match(line) || new EReg('\\b' + imports.matched(1) + '\\b', '').match(code)) line
    ].join('\n');
  }

  public static function number(value:Float):String
  {
    final text:String = Std.string(Math.round(value * 10000) / 10000);
    return text.indexOf('.') < 0 && text.indexOf('e') < 0 ? text + '.0' : text;
  }

  public static function target(name:String):String
  {
    return switch (name)
    {
      case 'boyfriend', 'bf': 'game.currentStage.getBoyfriend()';
      case 'dad': 'game.currentStage.getDad()';
      case 'gf': 'game.currentStage.getGirlfriend()';
      case 'camGame': 'FlxG.camera';
      case 'camHUD': 'game.camHUD';
      default: name;
    }
  }

  public static function actionLines(action:AIAction, statement:String->String):Array<String>
  {
    return switch (action)
    {
      case CameraZoom(amount): ['game.cameraBopMultiplier += ${number(amount)};'];
      case CameraShake(intensity, duration): ['FlxG.camera.shake(${number(intensity)}, ${number(duration)});'];
      case CameraFlash(color, duration): ['FlxG.camera.flash(FlxColor.fromString("#$color"), ${number(duration)});'];
      case Sprite(tag, image, x, y, scale, front):
        final lines:Array<String> = ['$tag = FunkinSprite.create(${number(x)}, ${number(y)}, ${str(image)});'];
        if (scale != 1)
        {
          lines.push('$tag.scale.set(${number(scale)}, ${number(scale)});');
          lines.push('$tag.updateHitbox();');
        }
        lines.push('$tag.zIndex = ${front ? 1000 : -100};');
        lines.push('game.currentStage.add($tag);');
        lines.push('game.currentStage.refresh();');
        lines;
      case Text(tag, content, x, y, size, color):
        [
          '$tag = new FlxText(${number(x)}, ${number(y)}, ${x == 0 ? 'FlxG.width' : '0'}, ${str(content)}, $size);',
          '$tag.alignment = "center";',
          '$tag.color = FlxColor.fromString("#$color");',
          '$tag.cameras = [game.camHUD];',
          'game.add($tag);'
        ];
      case Move(name, axis, value, duration):
        ['FlxTween.tween(${target(name)}, {$axis: ${number(value)}}, ${number(duration)}, {ease: FlxEase.quadOut});'];
      case Fade(name, alpha, duration):
        ['FlxTween.tween(${target(name)}, {alpha: ${number(alpha)}}, ${number(duration)});'];
      case Spin(name, degrees, duration):
        ['FlxTween.tween(${target(name)}, {angle: ${target(name)}.angle + ${number(degrees)}}, ${number(duration)}, {ease: FlxEase.quadOut});'];
      case Health(amount): ['game.health = Math.max(0.01, Math.min(2.0, game.health + ${number(amount)}));'];
      case PlaySound(name, volume): ['FunkinSound.playOnce(Paths.sound(${str(name)}), ${number(volume)});'];
      case ChangeCharacter(slot, id): ['ChangeCharacterSongEvent.changeCharacter(${str(slot)}, ${str(id)});'];
      case SpinStrums(duration):
        [
          'for (strumline in [game.playerStrumline, game.opponentStrumline])',
          '{',
          '  for (strum in strumline.strumlineNotes.members) FlxTween.tween(strum, {angle: strum.angle + 360}, ${number(duration)}, {ease: FlxEase.quadOut});',
          '}'
        ];
      case HudAlpha(alpha, duration): ['FlxTween.tween(game.camHUD, {alpha: ${number(alpha)}}, ${number(duration)});'];
      case Print(message): [statement(str(message))];
      case Wave(amplitude, speed):
        [
          'var strums = game.playerStrumline.strumlineNotes.members.concat(game.opponentStrumline.strumlineNotes.members);',
          'if (strumBaseY == null)',
          '{',
          '  strumBaseY = [];',
          '  for (strum in strums) strumBaseY.push(strum.y);',
          '}',
          'for (i in 0...strums.length) strums[i].y = strumBaseY[i] + Math.sin(Conductor.instance.songPosition / 1000 * ${number(speed)} + i) * ${number(amplitude)};'
        ];
      case ScrollSpeed(value):
        [
          'game.playerStrumline.scrollSpeed = ${number(value)};',
          'game.opponentStrumline.scrollSpeed = ${number(value)};'
        ];
    }
  }

  public static function fields(intents:Array<AIIntent>):Array<String>
  {
    final result:Array<String> = [];
    var wave:Bool = false;
    for (intent in intents)
    {
      for (action in intent.actions)
      {
        switch (action)
        {
          case Sprite(tag, _, _, _, _, _): result.push('sprite:$tag');
          case Text(tag, _, _, _, _, _): result.push('text:$tag');
          case Wave(_, _): wave = true;
          default:
        }
      }
    }
    if (wave) result.push('wave:strumBaseY');
    return result;
  }

  public static function wrap(intent:AIIntent, lines:Array<String>, beatVar:String, stepVar:String, mustHit:String):Array<String>
  {
    var condition:Null<String> = null;
    if (intent.every > 1) condition = '${intent.trigger == STEP ? stepVar : beatVar} % ${intent.every} == 0';
    if (intent.trigger == NOTE_HIT && intent.side != 'any')
    {
      final side:String = intent.side == 'player' ? mustHit : '!$mustHit';
      condition = condition == null ? side : '$condition && $side';
    }
    if (condition == null) return lines;
    final result:Array<String> = ['if ($condition)', '{'];
    for (line in lines) result.push('  ' + line);
    result.push('}');
    return result;
  }
}
