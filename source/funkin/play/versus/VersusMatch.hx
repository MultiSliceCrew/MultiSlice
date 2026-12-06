package funkin.play.versus;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.input.keyboard.FlxKey;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import funkin.Conductor;
import funkin.Translations;
import funkin.audio.FunkinSound;
import funkin.input.PreciseInputManager;
import funkin.input.PreciseInputManager.PreciseInputEvent;
import funkin.modding.events.ScriptEvent;
import funkin.play.notes.NoteDirection;
import funkin.play.notes.NoteSprite;
import funkin.play.notes.Strumline;
import funkin.play.scoring.Scoring;
import funkin.util.GRhythmUtil;
import haxe.Int64;

class VersusStats
{
  public var score:Float = 0;
  public var combo:Int = 0;
  public var maxCombo:Int = 0;
  public var sick:Int = 0;
  public var good:Int = 0;
  public var bad:Int = 0;
  public var shit:Int = 0;
  public var missed:Int = 0;

  public var hits(get, never):Int;
  public var accuracy(get, never):Float;

  public function new() {}

  public function rate(rating:String):Void
  {
    switch (rating)
    {
      case 'sick':
        sick++;
      case 'good':
        good++;
      case 'bad':
        bad++;
      case 'shit':
        shit++;
      default:
    }
  }

  public function addCombo():Void
  {
    combo++;
    if (combo > maxCombo) maxCombo = combo;
  }

  public function miss():Void
  {
    missed++;
    combo = 0;
  }

  function get_hits():Int
  {
    return sick + good + bad + shit;
  }

  function get_accuracy():Float
  {
    final judged:Int = hits + missed;
    if (judged <= 0) return 100;
    return Math.round((sick + good * 0.75 + bad * 0.4 + shit * 0.15) / judged * 10000) / 100;
  }
}

@:access(funkin.play.PlayState)
class VersusMatch
{
  public static var armed:Bool = false;

  public static var knockouts:Bool = true;

  public static var p2Gamepad:Int = -1;

  public static var p2Keys:Array<Array<FlxKey>> = [[FlxKey.A], [FlxKey.S], [FlxKey.W], [FlxKey.D]];

  public static inline final TOUCH_P2_KEYCODE:Int = 99000;

  public static function image(name:String):Null<FlxSprite>
  {
    final path = funkin.assets.Paths.file('multi/images/versus/' + name, 'png');
    if (!Assets.exists(path.toString())) return null;
    final sprite:FlxSprite = new FlxSprite();
    sprite.loadGraphic(path.toFlxGraphicAsset());
    sprite.antialiasing = true;
    return sprite;
  }

  static inline final GAMEPAD_KEYCODE_BASE:Int = 100000;

  public var state(default, null):PlayState;
  public var p1(default, null):VersusStats = new VersusStats();
  public var p2(default, null):VersusStats = new VersusStats();
  public var finished(default, null):Bool = false;
  public var winner(default, null):Int = 0;
  public var knockout(default, null):Bool = false;

  final pressQueue:Array<PreciseInputEvent> = [];
  final releaseQueue:Array<PreciseInputEvent> = [];
  var polledKeys:Array<{key:FlxKey, direction:NoteDirection}> = [];
  var hudP1:Null<FlxText> = null;
  var hudP2:Null<FlxText> = null;
  var hudCache:String = '';
  var overlay:Null<FlxSpriteGroup> = null;
  var overlayReady:Bool = false;
  var rematchButton:Null<FlxText> = null;
  var exitButton:Null<FlxText> = null;

  public function new(state:PlayState)
  {
    this.state = state;
  }

  public function setup():Void
  {
    refreshPolledKeys();
    state.hideScoreText = true;
    if (state.scoreText != null) state.scoreText.visible = false;
    final font:String = Paths.font('ui/fonts/VCR OSD Mono');
    final opponent:Strumline = state.opponentStrumline;
    final player:Strumline = state.playerStrumline;
    final y:Float = Preferences.downscroll ? opponent.y - 44 : opponent.y + opponent.height + 12;
    hudP2 = makeHudText(font, opponent.x, y, opponent.width, 0xFFFF5A6E);
    hudP1 = makeHudText(font, player.x, y, player.width, 0xFF41B6FF);
    showTags();
  }

  function makeHudText(font:String, x:Float, y:Float, width:Float, color:FlxColor):FlxText
  {
    final text:FlxText = new FlxText(x, y, width, '', 20);
    text.setFormat(font, 20, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
    text.borderSize = 2;
    text.color = color;
    text.cameras = [state.camHUD];
    text.scrollFactor.set();
    text.zIndex = 1100;
    state.add(text);
    return text;
  }

  function showTags():Void
  {
    final font:String = Paths.font('ui/fonts/VCR OSD Mono');
    for (side in [{strum: state.opponentStrumline, label: 'P2', color: 0xFFFF5A6E}, {strum: state.playerStrumline, label: 'P1', color: 0xFF41B6FF}])
    {
      var tag:Null<FlxSprite> = image(side.label.toLowerCase());
      if (tag != null) tag.x = side.strum.x + (side.strum.width - tag.width) / 2;
      else
      {
        final text:FlxText = new FlxText(side.strum.x, 0, side.strum.width, side.label, 64);
        text.setFormat(font, 64, side.color, CENTER, OUTLINE, FlxColor.BLACK);
        text.borderSize = 4;
        tag = text;
      }
      tag.y = Preferences.downscroll ? side.strum.y - tag.height - 70 : side.strum.y + side.strum.height + 60;
      tag.cameras = [state.camHUD];
      tag.scrollFactor.set();
      tag.zIndex = 1101;
      state.add(tag);
      FlxTween.tween(tag, {alpha: 0}, 0.6, {startDelay: 3, onComplete: _ -> tag.destroy()});
    }
  }

  function refreshPolledKeys():Void
  {
    polledKeys = [];
    final controls = PlayerSettings.player1.controls;
    for (index in 0...p2Keys.length)
    {
      final direction:NoteDirection = Strumline.DIRECTIONS[index];
      final bound:Array<FlxKey> = PreciseInputManager.getKeysForDirection(controls, direction);
      for (key in p2Keys[index])
        if (!bound.contains(key)) polledKeys.push({key: key, direction: direction});
    }
  }

  public function reset():Void
  {
    p1 = new VersusStats();
    p2 = new VersusStats();
    finished = false;
    winner = 0;
    knockout = false;
    pressQueue.resize(0);
    releaseQueue.resize(0);
    hudCache = '';
    fightShown = false;
    closeOverlay();
  }

  public function p2GamepadId():Int
  {
    if (p2Gamepad >= 0) return p2Gamepad;
    final pads = FlxG.gamepads.getActiveGamepads();
    if (pads.length == 0) return -1;
    final ids:Array<Int> = [for (pad in pads) pad.id];
    ids.sort((a, b) -> a - b);
    return ids.length >= 2 ? ids[1] : ids[0];
  }

  public function claims(event:PreciseInputEvent):Bool
  {
    final code:Int = event.keyCode;
    if (code == TOUCH_P2_KEYCODE) return true;
    if (code >= GAMEPAD_KEYCODE_BASE) return Std.int((code - GAMEPAD_KEYCODE_BASE) / 1000) == p2GamepadId();
    for (keys in p2Keys)
      if (keys.contains(code)) return true;
    return false;
  }

  public function queuePress(event:PreciseInputEvent):Void
  {
    pressQueue.push(event);
  }

  public function queueRelease(event:PreciseInputEvent):Void
  {
    releaseQueue.push(event);
  }

  function pollKeyboard():Void
  {
    if (polledKeys.length == 0) return;
    final now:Int64 = PreciseInputManager.getCurrentTimestamp();
    final position:Float = Conductor.instance.songPosition;
    for (entry in polledKeys)
    {
      if (FlxG.keys.checkStatus(entry.key, JUST_PRESSED))
        pressQueue.push({noteDirection: entry.direction, timestamp: now, keyCode: entry.key, position: position});
      if (FlxG.keys.checkStatus(entry.key, JUST_RELEASED))
        releaseQueue.push({noteDirection: entry.direction, timestamp: now, keyCode: entry.key, position: position});
    }
  }

  public function processInput():Void
  {
    if (!state.isGamePaused) pollKeyboard();
    final strumline:Strumline = state.opponentStrumline;

    if (state.isInCutscene || state.disableKeys || finished)
    {
      pressQueue.resize(0);
      for (input in releaseQueue)
        strumline.releaseKey(input.noteDirection, input.keyCode);
      releaseQueue.resize(0);
      return;
    }

    if (pressQueue.length > 0)
    {
      final byDirection:Array<Array<NoteSprite>> = [[], [], [], []];
      for (note in strumline.getNotesMayHit())
        byDirection[note.direction].push(note);

      while (pressQueue.length > 0)
      {
        final input:Null<PreciseInputEvent> = pressQueue.shift();
        if (input == null) continue;
        strumline.pressKey(input.noteDirection, input.keyCode);
        final notes:Array<NoteSprite> = byDirection[input.noteDirection];
        if (notes.length == 0)
        {
          strumline.playPress(input.noteDirection);
          if (!Preferences.ghostTapping) ghostMiss(input.noteDirection);
          continue;
        }
        var target:Null<NoteSprite> = notes.find(note -> !note.lowPriority);
        if (target == null) target = notes[0];
        if (funkin.modding.psych.PsychNoteRules.causesMiss(target.noteData))
        {
          notes.remove(target);
          target.hasBeenHit = true;
          target.handledMiss = true;
          strumline.killNote(target);
          missNote(target, Constants.HEALTH_MISS_PENALTY);
          strumline.playPress(input.noteDirection);
          continue;
        }
        hitNote(target, input);
        notes.remove(target);
        strumline.playConfirm(input.noteDirection);
      }
    }

    while (releaseQueue.length > 0)
    {
      final input:Null<PreciseInputEvent> = releaseQueue.shift();
      if (input == null) continue;
      strumline.releaseKey(input.noteDirection, input.keyCode);
      if (!strumline.isKeyHeld(input.noteDirection)) strumline.playStatic(input.noteDirection);
    }
  }

  function hitNote(note:NoteSprite, input:PreciseInputEvent):Void
  {
    final position:Float = input.position ?? Conductor.instance.songPosition;
    final latencyMs:Float = (PreciseInputManager.getCurrentTimestamp() - input.timestamp).toFloat() / Constants.NS_PER_MS;
    final diff:Int = Std.int(position - note.noteData.time - latencyMs);
    final rating:String = Scoring.judgeNote(diff);
    var healthChange:Float = 0;
    var comboBreak:Bool = false;
    switch (rating)
    {
      case 'sick':
        healthChange = Constants.HEALTH_SICK_BONUS;
        comboBreak = Constants.JUDGEMENT_SICK_COMBO_BREAK;
      case 'good':
        healthChange = Constants.HEALTH_GOOD_BONUS;
        comboBreak = Constants.JUDGEMENT_GOOD_COMBO_BREAK;
      case 'bad':
        healthChange = Constants.HEALTH_BAD_BONUS;
        comboBreak = Constants.JUDGEMENT_BAD_COMBO_BREAK;
      case 'shit':
        healthChange = Constants.HEALTH_SHIT_BONUS;
        comboBreak = Constants.JUDGEMENT_SHIT_COMBO_BREAK;
      default:
        return;
    }

    final event:HitNoteScriptEvent = HitNoteScriptEvent.get(note, healthChange, Scoring.scoreNote(diff), rating, comboBreak,
      note.scoreable ? p2.combo + 1 : p2.combo, diff, rating == 'sick');
    state.dispatchEvent(event, false);
    if (event.eventCanceled)
    {
      event.finish();
      return;
    }

    final strumline:Strumline = state.opponentStrumline;
    strumline.hitNote(note, !event.isComboBreak);
    if (event.doesNotesplash) strumline.playNoteSplash(note.noteData.getDirection());
    if (note.isHoldNote && note.holdNoteSprite != null) strumline.playNoteHoldCover(note.holdNoteSprite);
    if (state.vocals != null) state.vocals.opponentVolume = state.opponentVocalsVolume;

    if (note.scoreable)
    {
      p2.rate(event.judgement);
      p2.score += event.score;
      state.health -= event.healthChange;
      if (event.isComboBreak) p2.combo = 0;
      else
        p2.addCombo();
    }
    event.finish();
  }

  function missNote(note:NoteSprite, healthChange:Float):Void
  {
    final event:NoteScriptEvent = NoteScriptEvent.get(NOTE_MISS, note, healthChange, p2.combo, true);
    state.dispatchEvent(event, false);
    if (event.eventCanceled)
    {
      event.finish();
      return;
    }
    p2.miss();
    p2.score -= 10;
    state.health -= event.healthChange;
    if (state.vocals != null) state.vocals.opponentVolume = 0;
    if (event.playSound) FunkinSound.playOnce(Paths.soundRandom('gameplay/general/sounds/miss-note-', 1, 3), FlxG.random.float(0.3, 0.4));
    event.finish();
  }

  function ghostMiss(direction:NoteDirection):Void
  {
    p2.miss();
    p2.score -= 10;
    state.health -= Constants.HEALTH_GHOST_MISS_PENALTY;
    state.currentStage?.getDad()?.playSingAnimation(direction, true);
  }

  public function processNotes(elapsed:Float):Void
  {
    final strumline:Strumline = state.opponentStrumline;
    for (note in strumline.notes.members)
    {
      if (note == null || !note.alive) continue;
      final result = GRhythmUtil.processWindow(note, true);
      if (!result.cont) continue;
      if (note.hasMissed && !note.handledMiss)
      {
        note.handledMiss = true;
        if (funkin.modding.psych.PsychNoteRules.ignored(note.noteData) || funkin.modding.psych.PsychNoteRules.causesMiss(note.noteData)) continue;
        missNote(note, funkin.modding.psych.PsychNoteRules.missHealth(note.noteData, Constants.HEALTH_MISS_PENALTY));
      }
    }

    for (holdNote in strumline.holdNotes.members)
    {
      if (holdNote == null || !holdNote.alive || holdNote.noteData == null) continue;
      if (holdNote.hitNote && !holdNote.missedNote && holdNote.sustainLength > 0)
      {
        final event:HoldNoteScriptEvent = HoldNoteScriptEvent.get(NOTE_HOLD_HIT, holdNote, Constants.HEALTH_HOLD_BONUS_PER_SECOND * elapsed,
          Constants.SCORE_HOLD_BONUS_PER_SECOND * elapsed, false, p2.combo);
        state.dispatchEvent(event, false);
        if (holdNote.scoreable && !finished)
        {
          state.health -= event.healthChange;
          p2.score += event.score;
        }
        if (event.eventCanceled) holdNote.missedNote = true;
        event.finish();
      }
      if (holdNote.missedNote && !holdNote.handledMiss)
      {
        holdNote.handledMiss = true;
        if (holdNote.scoreable)
        {
          final event:HoldNoteScriptEvent = HoldNoteScriptEvent.get(NOTE_HOLD_DROP, holdNote, 0, 0, true, p2.combo);
          state.dispatchEvent(event);
        }
      }
    }
  }

  var fightShown:Bool = false;

  function showFight():Void
  {
    fightShown = true;
    final fight:Null<FlxSprite> = image('fight');
    if (fight == null) return;
    fight.cameras = [state.camHUD];
    fight.scrollFactor.set();
    fight.screenCenter();
    fight.zIndex = 1102;
    fight.scale.set(2.2, 2.2);
    fight.alpha = 0;
    state.add(fight);
    FlxTween.tween(fight, {alpha: 1}, 0.12);
    FlxTween.tween(fight.scale, {x: 1, y: 1}, 0.3, {ease: FlxEase.backOut});
    FlxTween.tween(fight, {alpha: 0, y: fight.y - 40}, 0.35, {startDelay: 0.8, onComplete: _ -> fight.destroy()});
  }

  public function update(elapsed:Float):Void
  {
    if (!fightShown && !state.startingSong && !finished) showFight();
    syncP1();
    updateHud();
    if (overlay != null)
    {
      updateOverlay();
      return;
    }
    if (finished || state.isPracticeMode || !knockouts || state.startingSong || state.isInCutscene) return;
    if (state.health <= Constants.HEALTH_MIN) knockOut(2);
    else if (state.health >= Constants.HEALTH_MAX) knockOut(1);
  }

  function syncP1():Void
  {
    final tallies = Highscore.tallies;
    p1.score = state.songScore;
    p1.combo = tallies.combo;
    p1.maxCombo = tallies.maxCombo;
    p1.sick = tallies.sick;
    p1.good = tallies.good;
    p1.bad = tallies.bad;
    p1.shit = tallies.shit;
    p1.missed = tallies.missed;
  }

  function updateHud():Void
  {
    if (hudP1 == null || hudP2 == null) return;
    final key:String = '${Std.int(p1.score)}|${p1.combo}|${p1.missed}|${Std.int(p2.score)}|${p2.combo}|${p2.missed}';
    if (key == hudCache) return;
    hudCache = key;
    hudP1.text = line('P1', p1);
    hudP2.text = line('P2', p2);
  }

  function line(label:String, stats:VersusStats):String
  {
    final combo:String = stats.combo > 1 ? '  x${stats.combo}' : '';
    return '$label  ${Translations.formatScore(stats.score)}$combo  ${Translations.get('versus.misses', null, 'Misses')}: ${stats.missed}';
  }

  public function knockOut(winnerPlayer:Int):Void
  {
    if (finished) return;
    knockout = true;
    finish(winnerPlayer);
  }

  public function songEnded():Void
  {
    if (finished) return;
    syncP1();
    final p1Score:Int = Std.int(p1.score);
    final p2Score:Int = Std.int(p2.score);
    finish(p1Score > p2Score ? 1 : (p2Score > p1Score ? 2 : 0));
  }

  function finish(winnerPlayer:Int):Void
  {
    finished = true;
    winner = winnerPlayer;
    state.mayPauseGame = false;
    state.disableKeys = true;
    if (FlxG.sound.music != null) FlxG.sound.music.pause();
    state.vocals?.pause();
    #if FEATURE_TOUCH_CONTROLS
    if (state.hitbox != null) state.hitbox.visible = false;
    #end
    if (winner == 1) playAnimation(state.currentStage?.getBoyfriend(), state.currentStage?.getDad());
    else if (winner == 2) playAnimation(state.currentStage?.getDad(), state.currentStage?.getBoyfriend());
    openOverlay();
  }

  function playAnimation(winnerCharacter:Null<funkin.play.character.BaseCharacter>, loserCharacter:Null<funkin.play.character.BaseCharacter>):Void
  {
    if (winnerCharacter != null && winnerCharacter.hasAnimation('hey')) winnerCharacter.playAnimation('hey', true, true);
    if (loserCharacter != null)
    {
      if (knockout && loserCharacter.hasAnimation('firstDeath')) loserCharacter.playAnimation('firstDeath', true, true);
      else if (loserCharacter.hasAnimation('singDOWNmiss')) loserCharacter.playAnimation('singDOWNmiss', true, true);
    }
  }

  function openOverlay():Void
  {
    closeOverlay();
    final font:String = Paths.font('ui/fonts/VCR OSD Mono');
    final group:FlxSpriteGroup = new FlxSpriteGroup();
    group.cameras = [state.camPause];
    group.scrollFactor.set();

    final shade:FlxSprite = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
    shade.setGraphicSize(FlxG.width, FlxG.height);
    shade.updateHitbox();
    shade.alpha = 0;
    group.add(shade);
    FlxTween.tween(shade, {alpha: 0.65}, 0.4);

    if (knockout)
    {
      var ko:Null<FlxSprite> = image('ko');
      if (ko == null)
      {
        final text:FlxText = new FlxText(0, 70, FlxG.width, 'K.O.!', 120);
        text.setFormat(font, 120, 0xFFFFD23F, CENTER, OUTLINE, FlxColor.BLACK);
        text.borderSize = 6;
        ko = text;
      }
      else
      {
        ko.x = (FlxG.width - ko.width) / 2;
        ko.y = 40;
      }
      ko.scale.set(2.5, 2.5);
      group.add(ko);
      FlxTween.tween(ko.scale, {x: 1, y: 1}, 0.35, {ease: FlxEase.backOut});
      FunkinSound.playOnce(Paths.sound('gameplay/general/sounds/miss-note-1'), 1);
    }

    final title:String = switch (winner)
    {
      case 1: Translations.get('versus.p1-wins', null, 'P1 WINS!');
      case 2: Translations.get('versus.p2-wins', null, 'P2 WINS!');
      default: Translations.get('versus.draw', null, 'DRAW!');
    }
    var heading:Null<FlxSprite> = Translations.currentCode() == 'en' ? image(winner == 1 ? 'p1-wins' : (winner == 2 ? 'p2-wins' : 'draw')) : null;
    if (heading == null)
    {
      final text:FlxText = new FlxText(0, knockout ? 200 : 110, FlxG.width, title, 72);
      text.setFormat(font, 72, winner == 1 ? 0xFF41B6FF : (winner == 2 ? 0xFFFF5A6E : FlxColor.WHITE), CENTER, OUTLINE, FlxColor.BLACK);
      text.borderSize = 5;
      heading = text;
    }
    else
    {
      heading.x = (FlxG.width - heading.width) / 2;
      heading.y = knockout ? 220 : 110;
    }
    heading.alpha = 0;
    group.add(heading);
    FlxTween.tween(heading, {alpha: 1}, 0.3, {startDelay: knockout ? 0.5 : 0.1});

    final top:Float = heading.y + heading.height + 30;
    group.add(statsText(font, FlxG.width * 0.08, top, 'P2', p2, 0xFFFF5A6E));
    group.add(statsText(font, FlxG.width * 0.54, top, 'P1', p1, 0xFF41B6FF));

    rematchButton = new FlxText(FlxG.width * 0.18, FlxG.height - 110, FlxG.width * 0.28, Translations.get('versus.rematch', null, 'REMATCH'), 40);
    rematchButton.setFormat(font, 40, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
    rematchButton.borderSize = 3;
    group.add(rematchButton);
    exitButton = new FlxText(FlxG.width * 0.54, FlxG.height - 110, FlxG.width * 0.28, Translations.get('versus.exit', null, 'EXIT'), 40);
    exitButton.setFormat(font, 40, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
    exitButton.borderSize = 3;
    group.add(exitButton);

    overlay = group;
    overlayReady = false;
    state.add(group);
    new flixel.util.FlxTimer().start(knockout ? 1.2 : 0.6, _ -> overlayReady = true);
  }

  function statsText(font:String, x:Float, y:Float, label:String, stats:VersusStats, color:FlxColor):FlxText
  {
    final lines:Array<String> = [
      label,
      '${Translations.get('versus.score', null, 'Score')}: ${Translations.formatScore(stats.score)}',
      '${Translations.get('versus.accuracy', null, 'Accuracy')}: ${stats.accuracy}%',
      '${Translations.get('versus.max-combo', null, 'Max combo')}: ${stats.maxCombo}',
      'Sick ${stats.sick}  Good ${stats.good}',
      'Bad ${stats.bad}  Shit ${stats.shit}',
      '${Translations.get('versus.misses', null, 'Misses')}: ${stats.missed}'
    ];
    final text:FlxText = new FlxText(x, y, FlxG.width * 0.38, lines.join('\n'), 26);
    text.setFormat(font, 26, color, CENTER, OUTLINE, FlxColor.BLACK);
    text.borderSize = 2;
    return text;
  }

  var selection:Int = 0;

  function updateOverlay():Void
  {
    if (!overlayReady || rematchButton == null || exitButton == null) return;
    final controls = PlayerSettings.player1.controls;
    if (controls.UI_LEFT_P || controls.UI_RIGHT_P) selection = 1 - selection;
    final mouseOnRematch:Bool = FlxG.mouse.overlaps(rematchButton, state.camPause);
    final mouseOnExit:Bool = FlxG.mouse.overlaps(exitButton, state.camPause);
    if (mouseOnRematch) selection = 0;
    else if (mouseOnExit) selection = 1;
    rematchButton.alpha = selection == 0 ? 1 : 0.5;
    exitButton.alpha = selection == 1 ? 1 : 0.5;
    if (FlxG.mouse.justReleased && (mouseOnRematch || mouseOnExit)) choose();
    else if (controls.ACCEPT) choose();
    else if (controls.BACK)
    {
      selection = 1;
      choose();
    }
  }

  function choose():Void
  {
    overlayReady = false;
    FunkinSound.playOnce(Paths.sound('ui/menu/confirm'));
    if (selection == 0) rematch();
    else
      exit();
  }

  function rematch():Void
  {
    closeOverlay();
    reset();
    state.disableKeys = false;
    state.mayPauseGame = true;
    state.isSongEnd = false;
    state.needsReset = true;
  }

  function exit():Void
  {
    closeOverlay();
    funkin.ui.transition.Transition.switchState(() -> funkin.ui.freeplay.FreeplayState.build({forceSkipIntro: true}), {
      assetQuery: funkin.ui.freeplay.FreeplayState.queryAssets.bind(_, {forceSkipIntro: true}, funkin.ui.freeplay.FreeplayState.rememberedCharacterId),
      transition: BlackScreen(Fade(North), Fade(South))
    });
  }

  function closeOverlay():Void
  {
    if (overlay == null) return;
    state.remove(overlay, true);
    overlay.destroy();
    overlay = null;
    rematchButton = null;
    exitButton = null;
  }

  public function destroy():Void
  {
    closeOverlay();
    hudP1 = null;
    hudP2 = null;
  }
}
