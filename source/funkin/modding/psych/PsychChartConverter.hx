package funkin.modding.psych;

import funkin.data.song.SongData.SongCharacterData;
import funkin.data.song.SongData.SongChartData;
import funkin.data.song.SongData.SongEventData;
import funkin.data.song.SongData.SongMetadata;
import funkin.data.song.SongData.SongNoteData;
import funkin.data.song.SongData.SongTimeChange;

using StringTools;

typedef PsychChartFile =
{
  var difficulty:String;
  var data:Dynamic;
}

typedef PsychConvertedSong =
{
  var metadata:String;
  var chart:String;
  var events:Array<String>;
  var noteTypes:Array<String>;
}

class PsychChartConverter
{
  public static final GENERATED_BY:String = 'MultiSlice Psych Engine Converter';

  static final LEGACY_NOTE_TYPES:Array<String> = ['', 'Alt Animation', 'Hey!', 'Hurt Note', 'GF Sing', 'No Animation'];

  static final BASE_STAGES:Map<String, String> = [
    'stage' => 'mainStage',
    'spooky' => 'spookyMansion',
    'philly' => 'phillyTrain',
    'limo' => 'limoRide',
    'mall' => 'mallXmas',
    'mallEvil' => 'mallEvil',
    'school' => 'school',
    'schoolEvil' => 'schoolEvil',
    'tank' => 'tankmanBattlefield'
  ];

  public static function songBody(raw:Dynamic):Dynamic
  {
    if (raw == null) return null;
    final inner:Dynamic = Reflect.field(raw, 'song');
    if (inner != null && Reflect.isObject(inner) && !Std.isOfType(inner, String)) return inner;
    return raw;
  }

  public static function convert(songId:String, charts:Array<PsychChartFile>, extraEvents:Array<Dynamic>,
      vocals:{player:Bool, split:Bool, single:Bool, ?playerName:String, ?opponentName:String}, customStages:Array<String>,
      ?pixelStages:Array<String>):Null<PsychConvertedSong>
  {
    if (charts.length == 0) return null;

    final main:Dynamic = songBody(charts[0].data);
    final songName:String = stringField(main, 'song', songId);
    final baseBpm:Float = floatField(main, 'bpm', 100);

    final timeChanges:Array<SongTimeChange> = [new SongTimeChange(0, baseBpm)];
    final sectionStarts:Array<{time:Float, mustHit:Bool, gf:Bool}> = [];
    collectTimeline(main, baseBpm, timeChanges, sectionStarts);

    final notes:Map<String, Array<SongNoteData>> = [];
    final scrollSpeed:Map<String, Float> = [];
    final difficulties:Array<String> = [];
    final noteTypes:Array<String> = [];
    final eventNames:Array<String> = [];
    final events:Array<SongEventData> = [];

    for (chart in charts)
    {
      final body:Dynamic = songBody(chart.data);
      if (body == null) continue;
      final difficulty:String = chart.difficulty;
      difficulties.push(difficulty);
      scrollSpeed.set(difficulty, floatField(body, 'speed', 1));
      final list:Array<SongNoteData> = [];
      final isV1:Bool = stringField(body, 'format', '').startsWith('psych_v1');
      readNotes(body, isV1, baseBpm, list, noteTypes, chart == charts[0] ? events : null, eventNames);
      notes.set(difficulty, removeStackedNotes(list));
    }

    final rawEvents:Array<Dynamic> = [];
    final bodyEvents:Dynamic = Reflect.field(main, 'events');
    if (Std.isOfType(bodyEvents, Array)) for (entry in (bodyEvents : Array<Dynamic>)) rawEvents.push(entry);
    for (entry in extraEvents) rawEvents.push(entry);
    for (entry in rawEvents) readEventEntry(entry, timeChanges, events, eventNames);

    var lastFocus:Int = -2;
    for (section in sectionStarts)
    {
      final focus:Int = section.gf ? 2 : (section.mustHit ? 0 : 1);
      if (focus == lastFocus) continue;
      lastFocus = focus;
      events.push(new SongEventData(section.time, 'FocusCamera', {char: focus}));
    }
    events.sort((a, b) -> a.time < b.time ? -1 : (a.time > b.time ? 1 : 0));

    final player:String = stringField(main, 'player1', 'bf');
    final opponent:String = stringField(main, 'player2', 'dad');
    final girlfriend:String = stringField(main, 'gfVersion', stringField(main, 'player3', 'gf'));
    final psychStage:String = stringField(main, 'stage', 'stage');
    final stage:String = customStages.contains(psychStage) ? psychStage : (BASE_STAGES.get(psychStage) ?? psychStage);
    final needsVoices:Bool = Reflect.field(main, 'needsVoices') != false;

    final characters:SongCharacterData = new SongCharacterData(player, girlfriend, opponent, '');
    if (!needsVoices || (!vocals.split && !vocals.single))
    {
      characters.playerVocals = [];
      characters.opponentVocals = [];
    }
    else if (vocals.split)
    {
      characters.playerVocals = [vocals.playerName ?? 'Player'];
      characters.opponentVocals = vocals.player ? [vocals.opponentName ?? 'Opponent'] : [];
    }
    else
    {
      characters.playerVocals = [''];
      characters.opponentVocals = [];
    }

    final charter:String = stringField(main, 'charter', '');
    final metadata:SongMetadata = new SongMetadata(songName, stringField(main, 'artist', 'Unknown'), charter.length > 0 ? charter : null);
    metadata.generatedBy = GENERATED_BY;
    metadata.timeChanges = timeChanges;
    metadata.playData.difficulties = difficulties;
    metadata.playData.characters = characters;
    metadata.playData.stage = stage;
    metadata.playData.noteStyle = isPixelChart(main) || (pixelStages != null && pixelStages.contains(psychStage)) ? 'pixel' : Constants.DEFAULT_NOTE_STYLE;
    for (difficulty in difficulties) metadata.playData.ratings.set(difficulty, 0);
    final gameOverField = (key:String) ->
    {
      final value:String = stringField(main, key, '').trim();
      return value.length > 0 ? value : null;
    };
    final gameOver:funkin.data.song.SongData.SongGameOverData = {
      character: gameOverField('gameOverChar'),
      sound: gameOverField('gameOverSound'),
      loop: gameOverField('gameOverLoop'),
      end: gameOverField('gameOverEnd')
    };
    if (gameOver.character != null || gameOver.sound != null || gameOver.loop != null || gameOver.end != null) metadata.playData.gameOver = gameOver;

    final chart:SongChartData = new SongChartData(scrollSpeed, events, notes);
    chart.generatedBy = GENERATED_BY;

    return {
      metadata: metadata.serialize(true, {ignoreNullOptionals: true, ignoreDefaults: false}),
      chart: chart.serialize(true, {ignoreNullOptionals: true, ignoreDefaults: false}),
      events: eventNames,
      noteTypes: noteTypes
    };
  }

  static function isPixelChart(body:Dynamic):Bool
  {
    final skin:String = stringField(body, 'arrowSkin', '').toLowerCase();
    return skin.contains('pixel');
  }

  static function sectionBeats(section:Dynamic):Float
  {
    final beats:Null<Float> = optionalFloat(section, 'sectionBeats');
    if (beats != null && beats > 0) return beats;
    final steps:Null<Float> = optionalFloat(section, 'lengthInSteps');
    if (steps != null && steps > 0) return steps / 4;
    return 4;
  }

  static function collectTimeline(body:Dynamic, baseBpm:Float, timeChanges:Array<SongTimeChange>, starts:Array<{time:Float, mustHit:Bool, gf:Bool}>):Void
  {
    final sections:Dynamic = Reflect.field(body, 'notes');
    if (!Std.isOfType(sections, Array)) return;
    var bpm:Float = baseBpm;
    var time:Float = 0;
    var beats:Float = 0;
    for (section in (sections : Array<Dynamic>))
    {
      if (section == null) continue;
      if (Reflect.field(section, 'changeBPM') == true)
      {
        final next:Float = floatField(section, 'bpm', bpm);
        if (next > 0 && next != bpm)
        {
          bpm = next;
          timeChanges.push(new SongTimeChange(time, bpm, 4, 4, beats));
        }
      }
      starts.push({
        time: time,
        mustHit: Reflect.field(section, 'mustHitSection') != false,
        gf: Reflect.field(section, 'gfSection') == true
      });
      final length:Float = sectionBeats(section);
      time += length * (60000 / bpm);
      beats += length;
    }
  }

  static function readNotes(body:Dynamic, isV1:Bool, baseBpm:Float, output:Array<SongNoteData>, noteTypes:Array<String>, events:Null<Array<SongEventData>>,
      eventNames:Array<String>):Void
  {
    final sections:Dynamic = Reflect.field(body, 'notes');
    if (!Std.isOfType(sections, Array)) return;
    for (section in (sections : Array<Dynamic>))
    {
      if (section == null) continue;
      final mustHit:Bool = Reflect.field(section, 'mustHitSection') != false;
      final altAnim:Bool = Reflect.field(section, 'altAnim') == true;
      final gfSection:Bool = Reflect.field(section, 'gfSection') == true;
      final sectionNotes:Dynamic = Reflect.field(section, 'sectionNotes');
      if (!Std.isOfType(sectionNotes, Array)) continue;
      for (rawNote in (sectionNotes : Array<Dynamic>))
      {
        if (!Std.isOfType(rawNote, Array)) continue;
        final note:Array<Dynamic> = rawNote;
        if (note.length < 2) continue;
        final time:Float = toFloat(note[0], 0);
        final data:Int = Std.int(toFloat(note[1], 0));
        if (data < 0)
        {
          if (events != null && note.length > 2)
          {
            final converted:Null<SongEventData> = convertEvent(time, Std.string(note[2]), stringOf(note[3]), stringOf(note[4]), null);
            if (converted != null) events.push(converted);
            final name:String = Std.string(note[2]);
            if (!eventNames.contains(name)) eventNames.push(name);
          }
          continue;
        }
        var lane:Int = data % 8;
        if (!isV1 && !mustHit) lane = lane < 4 ? lane + 4 : lane - 4;
        final length:Float = Math.max(0, toFloat(note[2], 0));
        var kind:String = noteKind(note.length > 3 ? note[3] : null);
        final isOpponent:Bool = lane >= 4;
        if (kind == '' && altAnim && isOpponent == !mustHit) kind = 'Alt Animation';
        if (kind == '' && gfSection && isOpponent == !mustHit) kind = 'GF Sing';
        if (kind != '' && !noteTypes.contains(kind)) noteTypes.push(kind);
        output.push(new SongNoteData(time, lane, length, kind));
      }
    }
  }

  public static var removeStacked:Bool = true;

  public static function removeStackedNotes(list:Array<SongNoteData>):Array<SongNoteData>
  {
    if (!removeStacked)
    {
      list.sort((a, b) -> a.time < b.time ? -1 : (a.time > b.time ? 1 : 0));
      return list;
    }
    final basic:Array<moonchart.formats.BasicFormat.BasicNote> = [for (note in list) {time: note.time, lane: note.data, length: note.length, type: note.kind ?? ''}];
    final cleaned = moonchart.backend.ChartTools.cleanupNotes(basic, {trimOverlappingHolds: false});
    return [for (note in cleaned) new SongNoteData(note.time, note.lane, note.length, note.type)];
  }

  static function noteKind(value:Dynamic):String
  {
    if (value == null) return '';
    if (Std.isOfType(value, Int) || Std.isOfType(value, Float))
    {
      final index:Int = Std.int(value);
      return index >= 0 && index < LEGACY_NOTE_TYPES.length ? LEGACY_NOTE_TYPES[index] : '';
    }
    if (Std.isOfType(value, Bool)) return value == true ? 'Alt Animation' : '';
    final text:String = Std.string(value);
    return text == 'null' ? '' : text;
  }

  static function readEventEntry(entry:Dynamic, timeChanges:Array<SongTimeChange>, output:Array<SongEventData>, eventNames:Array<String>):Void
  {
    if (!Std.isOfType(entry, Array)) return;
    final list:Array<Dynamic> = entry;
    if (list.length < 2) return;
    final time:Float = toFloat(list[0], 0);
    if (Std.isOfType(list[1], Array))
    {
      for (sub in (list[1] : Array<Dynamic>))
      {
        if (!Std.isOfType(sub, Array)) continue;
        final values:Array<Dynamic> = sub;
        if (values.length == 0) continue;
        final name:String = Std.string(values[0]);
        final converted:Null<SongEventData> = convertEvent(time, name, stringOf(values[1]), stringOf(values[2]), timeChanges);
        if (converted != null) output.push(converted);
        if (!eventNames.contains(name)) eventNames.push(name);
      }
    }
    else if (list.length >= 3)
    {
      final name:String = Std.string(list[2]);
      final converted:Null<SongEventData> = convertEvent(time, name, stringOf(list[3]), stringOf(list[4]), timeChanges);
      if (converted != null) output.push(converted);
      if (!eventNames.contains(name)) eventNames.push(name);
    }
  }

  static function psychValue(name:String, value1:String, value2:String, extra:Dynamic):Dynamic
  {
    final result:Dynamic = extra ?? {};
    Reflect.setField(result, 'psychName', name);
    Reflect.setField(result, 'psychValue1', value1);
    Reflect.setField(result, 'psychValue2', value2);
    return result;
  }

  static function targetSlot(value:String, fallback:String):String
  {
    return switch (value.trim().toLowerCase())
    {
      case 'bf' | 'boyfriend' | 'player' | '0': 'bf';
      case 'gf' | 'girlfriend' | 'spectator' | '2': 'gf';
      case 'dad' | 'opponent' | '1': 'dad';
      case '': fallback;
      default: fallback;
    };
  }

  public static function convertEvent(time:Float, name:String, value1:String, value2:String, timeChanges:Null<Array<SongTimeChange>>):Null<SongEventData>
  {
    switch (name)
    {
      case 'Change Character':
        final target:String = targetSlot(value1, 'bf');
        final id:String = value2.trim();
        if (id.length == 0) return null;
        return new SongEventData(time, 'ChangeCharacter', psychValue(name, value1, value2, {target: target, char: id, keepAnimation: true}));
      case 'Play Animation':
        final anim:String = value1.trim();
        if (anim.length == 0) return null;
        return new SongEventData(time, 'PlayAnimation', psychValue(name, value1, value2, {target: targetSlot(value2, 'dad'), anim: anim, force: true}));
      case 'Hey!':
        final who:String = value1.trim().toLowerCase();
        final target:String = switch (who)
        {
          case 'bf' | 'boyfriend' | '0': 'bf';
          case 'gf' | 'girlfriend' | '1': 'gf';
          default: 'both';
        };
        return new SongEventData(time, 'PsychEvent', psychValue(name, value1, value2, {name: name, value1: value1, value2: value2, target: target}));
      case 'Add Camera Zoom':
        final game:Float = parseFloatOr(value1, 0.015);
        final hud:Float = parseFloatOr(value2, 0.03);
        return new SongEventData(time, 'BopCameraOnce', psychValue(name, value1, value2, {camGame: game / 0.015, camHUD: hud / 0.03}));
      case 'Change Scroll Speed':
        final multiplier:Float = parseFloatOr(value1, 1);
        final seconds:Float = parseFloatOr(value2, 0);
        final bpm:Float = bpmAt(timeChanges, time);
        final steps:Float = seconds <= 0 ? 0 : seconds * 1000 / (60000 / bpm / 4);
        return new SongEventData(time, 'ScrollSpeed', psychValue(name, value1, value2, {
          scroll: multiplier,
          duration: steps,
          ease: 'linear',
          absolute: false
        }));
      case 'Camera Follow Pos':
        final x:Null<Float> = Std.parseFloat(value1.trim());
        final y:Null<Float> = Std.parseFloat(value2.trim());
        if (value1.trim().length == 0 && value2.trim().length == 0) return new SongEventData(time, 'PsychEvent', psychValue(name, value1, value2, {name: name, value1: value1, value2: value2}));
        return new SongEventData(time, 'FocusCamera', psychValue(name, value1, value2, {
          char: -1,
          x: x == null || Math.isNaN(x) ? 0 : x,
          y: y == null || Math.isNaN(y) ? 0 : y,
          ease: 'CLASSIC'
        }));
      default:
        return new SongEventData(time, 'PsychEvent', psychValue(name, value1, value2, {name: name, value1: value1, value2: value2}));
    }
  }

  static function bpmAt(timeChanges:Null<Array<SongTimeChange>>, time:Float):Float
  {
    if (timeChanges == null || timeChanges.length == 0) return 100;
    var bpm:Float = timeChanges[0].bpm;
    for (change in timeChanges)
    {
      if (change.timeStamp <= time) bpm = change.bpm;
    }
    return bpm;
  }

  static function parseFloatOr(value:String, fallback:Float):Float
  {
    final parsed:Float = Std.parseFloat(value.trim());
    return Math.isNaN(parsed) ? fallback : parsed;
  }

  static function stringOf(value:Dynamic):String
  {
    return value == null ? '' : Std.string(value);
  }

  public static function stringField(target:Dynamic, field:String, fallback:String):String
  {
    if (target == null) return fallback;
    final value:Dynamic = Reflect.field(target, field);
    if (value == null) return fallback;
    final text:String = Std.string(value);
    return text.length == 0 ? fallback : text;
  }

  public static function floatField(target:Dynamic, field:String, fallback:Float):Float
  {
    final value:Null<Float> = optionalFloat(target, field);
    return value == null ? fallback : value;
  }

  static function optionalFloat(target:Dynamic, field:String):Null<Float>
  {
    if (target == null) return null;
    final value:Dynamic = Reflect.field(target, field);
    if (value == null) return null;
    final parsed:Float = toFloat(value, Math.NaN);
    return Math.isNaN(parsed) ? null : parsed;
  }

  public static function toFloat(value:Dynamic, fallback:Float):Float
  {
    if (value == null) return fallback;
    if (Std.isOfType(value, Float) || Std.isOfType(value, Int)) return value;
    final parsed:Float = Std.parseFloat(Std.string(value));
    return Math.isNaN(parsed) ? fallback : parsed;
  }
}
