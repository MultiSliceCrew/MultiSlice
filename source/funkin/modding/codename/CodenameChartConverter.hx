package funkin.modding.codename;

import funkin.data.song.SongData.SongCharacterData;
import funkin.data.song.SongData.SongChartData;
import funkin.data.song.SongData.SongEventData;
import funkin.data.song.SongData.SongMetadata;
import funkin.data.song.SongData.SongNoteData;
import funkin.data.song.SongData.SongTimeChange;
import funkin.modding.psych.PsychChartConverter.toFloat;

using StringTools;

typedef CodenameChartFile =
{
  var difficulty:String;
  var data:Dynamic;
}

typedef CodenameSongAudio =
{
  var single:Bool;
  var suffixes:Array<String>;
}

typedef CodenameConvertedSong =
{
  var metadata:String;
  var chart:String;
  var events:Array<String>;
  var noteTypes:Array<String>;
}

class CodenameChartConverter
{
  public static final GENERATED_BY:String = 'MultiSlice Codename Engine Converter';

  public static final BASE_STAGES:Map<String, String> = [
    'stage' => 'mainStage',
    'spooky' => 'spookyMansion',
    'philly' => 'phillyTrain',
    'limo' => 'limoRide',
    'mall' => 'mallXmas',
    'mall-evil' => 'mallEvil',
    'school' => 'school',
    'school-evil' => 'schoolEvil',
    'tank' => 'tankmanBattlefield'
  ];

  public static function convert(songId:String, meta:Dynamic, charts:Array<CodenameChartFile>, globalEvents:Array<Dynamic>, audio:CodenameSongAudio,
      customStages:Array<String>, pixelStages:Array<String>):Null<CodenameConvertedSong>
  {
    if (charts.length == 0) return null;
    final main:Dynamic = mainChart(charts).data;
    final strumLines:Array<Dynamic> = list(Reflect.field(main, 'strumLines'));

    final bpm:Float = toFloat(Reflect.field(meta, 'bpm'), 100);
    final beatsPerMeasure:Int = Std.int(toFloat(Reflect.field(meta, 'beatsPerMeasure'), 4));
    final timeChanges:Array<SongTimeChange> = [new SongTimeChange(0, bpm, beatsPerMeasure > 0 ? beatsPerMeasure : 4, 4)];

    final rawEvents:Array<Dynamic> = list(Reflect.field(main, 'events')).concat(globalEvents);
    rawEvents.sort((a, b) -> Reflect.compare(toFloat(Reflect.field(a, 'time'), 0), toFloat(Reflect.field(b, 'time'), 0)));
    var lastBpm:Float = bpm;
    var lastTime:Float = 0;
    var lastBeat:Float = 0;
    for (event in rawEvents)
    {
      if (Reflect.field(event, 'name') != 'BPM Change') continue;
      final params:Array<Dynamic> = list(Reflect.field(event, 'params'));
      final next:Float = params.length > 0 ? toFloat(params[0], lastBpm) : lastBpm;
      final time:Float = toFloat(Reflect.field(event, 'time'), 0);
      if (next <= 0 || next == lastBpm) continue;
      lastBeat += (time - lastTime) / (60000 / lastBpm);
      lastTime = time;
      lastBpm = next;
      timeChanges.push(new SongTimeChange(time, next, beatsPerMeasure > 0 ? beatsPerMeasure : 4, 4, lastBeat));
    }

    final playerLine:Null<Dynamic> = findStrumLine(strumLines, 1, 'boyfriend');
    final opponentLine:Null<Dynamic> = findStrumLine(strumLines, 0, 'dad');
    final gfLine:Null<Dynamic> = findStrumLine(strumLines, 2, 'girlfriend');

    final notes:Map<String, Array<SongNoteData>> = [];
    final scrollSpeed:Map<String, Float> = [];
    final difficulties:Array<String> = [];
    final noteTypes:Array<String> = [];

    for (chart in charts)
    {
      final body:Dynamic = chart.data;
      final difficulty:String = chart.difficulty;
      difficulties.push(difficulty);
      scrollSpeed.set(difficulty, toFloat(Reflect.field(body, 'scrollSpeed'), 1));
      final types:Array<String> = [for (item in list(Reflect.field(body, 'noteTypes'))) Std.string(item)];
      final lines:Array<Dynamic> = list(Reflect.field(body, 'strumLines'));
      final result:Array<SongNoteData> = [];
      for (line in lines)
      {
        final type:Int = Std.int(toFloat(Reflect.field(line, 'type'), 2));
        final offset:Int = switch (type)
        {
          case 1: 0;
          case 0: 4;
          default: -1;
        };
        if (offset < 0) continue;
        final keyCount:Int = Std.int(Math.max(1, toFloat(Reflect.field(line, 'keyCount'), 4)));
        for (note in list(Reflect.field(line, 'notes')))
        {
          final id:Int = Std.int(toFloat(Reflect.field(note, 'id'), 0));
          if (id < 0) continue;
          final typeIndex:Int = Std.int(toFloat(Reflect.field(note, 'type'), 0));
          final kind:String = noteKind(typeIndex > 0 && typeIndex <= types.length ? types[typeIndex - 1] : '');
          if (kind.length > 0 && !noteTypes.contains(kind)) noteTypes.push(kind);
          final direction:Int = keyCount == 4 ? id : Std.int(id * 4 / keyCount);
          result.push(new SongNoteData(toFloat(Reflect.field(note, 'time'), 0), (direction % 4) + offset, Math.max(0, toFloat(Reflect.field(note, 'sLen'), 0)), kind));
        }
      }
      result.sort((a, b) -> a.time < b.time ? -1 : (a.time > b.time ? 1 : 0));
      notes.set(difficulty, result);
    }

    final eventNames:Array<String> = [];
    final events:Array<SongEventData> = [];
    for (event in rawEvents)
    {
      final converted:Null<SongEventData> = convertEvent(event, strumLines, timeChanges);
      if (converted == null) continue;
      events.push(converted);
      final name:String = Std.string(Reflect.field(event, 'name'));
      if (!eventNames.contains(name)) eventNames.push(name);
    }
    if (!events.exists(e -> e.eventKind == 'FocusCamera' && e.time <= 10)) events.unshift(new SongEventData(0, 'FocusCamera', {char: 1}));
    events.sort((a, b) -> a.time < b.time ? -1 : (a.time > b.time ? 1 : 0));

    final player:String = firstCharacter(playerLine, 'bf');
    final opponent:String = firstCharacter(opponentLine, 'dad');
    final girlfriend:String = firstCharacter(gfLine, 'gf');
    final rawStage:String = Std.string(Reflect.field(main, 'stage') ?? 'stage');
    final stage:String = customStages.contains(rawStage) ? rawStage : (BASE_STAGES.get(rawStage) ?? rawStage);

    final instSuffix:String = Std.string(Reflect.field(meta, 'instSuffix') ?? '');
    final characters:SongCharacterData = new SongCharacterData(player, girlfriend, opponent, trimDash(instSuffix));
    final needsVoices:Bool = Reflect.field(meta, 'needsVoices') != false;
    final playerSuffix:String = trimDash(Std.string(Reflect.field(playerLine, 'vocalsSuffix') ?? ''));
    final opponentSuffix:String = trimDash(Std.string(Reflect.field(opponentLine, 'vocalsSuffix') ?? ''));
    final metaSuffix:String = trimDash(Std.string(Reflect.field(meta, 'vocalsSuffix') ?? ''));
    if (!needsVoices)
    {
      characters.playerVocals = [];
      characters.opponentVocals = [];
    }
    else if (playerSuffix.length > 0 || opponentSuffix.length > 0)
    {
      characters.playerVocals = playerSuffix.length > 0 && audio.suffixes.contains(playerSuffix) ? [playerSuffix] : [];
      characters.opponentVocals = opponentSuffix.length > 0 && audio.suffixes.contains(opponentSuffix) ? [opponentSuffix] : [];
      if (audio.single && metaSuffix.length == 0) characters.playerVocals.push('');
    }
    else if (metaSuffix.length > 0 && audio.suffixes.contains(metaSuffix))
    {
      characters.playerVocals = [metaSuffix];
      characters.opponentVocals = [];
    }
    else if (audio.single)
    {
      characters.playerVocals = [''];
      characters.opponentVocals = [];
    }
    else
    {
      characters.playerVocals = [];
      characters.opponentVocals = [];
    }

    final customValues:Dynamic = Reflect.field(meta, 'customValues');
    final artist:String = Std.string(Reflect.field(customValues, 'artist') ?? Reflect.field(meta, 'artist') ?? 'Unknown');
    final charter:Null<String> = Reflect.field(customValues, 'charter') ?? Reflect.field(meta, 'charter');
    final songName:String = Std.string(Reflect.field(meta, 'displayName') ?? songId);
    final metadata:SongMetadata = new SongMetadata(songName, artist, charter == null ? null : Std.string(charter));
    metadata.generatedBy = GENERATED_BY;
    metadata.timeChanges = timeChanges;
    metadata.playData.difficulties = difficulties;
    metadata.playData.characters = characters;
    metadata.playData.stage = stage;
    metadata.playData.noteStyle = pixelStages.contains(rawStage) || rawStage.startsWith('school') ? 'pixel' : Constants.DEFAULT_NOTE_STYLE;
    for (difficulty in difficulties) metadata.playData.ratings.set(difficulty, 0);

    final chart:SongChartData = new SongChartData(scrollSpeed, events, notes);
    chart.generatedBy = GENERATED_BY;

    return {
      metadata: metadata.serialize(true, {ignoreNullOptionals: true, ignoreDefaults: false}),
      chart: chart.serialize(true, {ignoreNullOptionals: true, ignoreDefaults: false}),
      events: eventNames,
      noteTypes: noteTypes
    };
  }

  public static function mainChart(charts:Array<CodenameChartFile>):CodenameChartFile
  {
    for (name in ['normal', 'hard'])
      for (chart in charts)
        if (chart.difficulty == name) return chart;
    return charts[0];
  }

  static function trimDash(value:String):String
  {
    final text:String = value == 'null' ? '' : value.trim();
    return text.startsWith('-') ? text.substr(1) : text;
  }

  static function noteKind(name:String):String
  {
    final lower:String = name.toLowerCase();
    if (lower.length == 0) return '';
    if (lower.contains('alt anim')) return 'alt';
    if (lower.contains('no anim')) return 'noanim';
    return name;
  }

  static function list(value:Dynamic):Array<Dynamic>
  {
    return Std.isOfType(value, Array) ? (value : Array<Dynamic>).copy() : [];
  }

  static function findStrumLine(lines:Array<Dynamic>, type:Int, position:String):Null<Dynamic>
  {
    for (line in lines)
      if (Std.int(toFloat(Reflect.field(line, 'type'), -1)) == type) return line;
    for (line in lines)
      if (Reflect.field(line, 'position') == position) return line;
    return null;
  }

  static function firstCharacter(line:Null<Dynamic>, fallback:String):String
  {
    if (line == null) return fallback;
    final characters:Array<Dynamic> = list(Reflect.field(line, 'characters'));
    return characters.length > 0 && characters[0] != null ? Std.string(characters[0]) : fallback;
  }

  public static function slotOf(lines:Array<Dynamic>, index:Int):Int
  {
    final line:Null<Dynamic> = index >= 0 && index < lines.length ? lines[index] : null;
    if (line == null) return index == 0 ? 1 : (index == 1 ? 0 : 2);
    final position:String = Std.string(Reflect.field(line, 'position') ?? '');
    return switch (position)
    {
      case 'boyfriend' | 'bf' | 'player': 0;
      case 'dad' | 'opponent': 1;
      case 'girlfriend' | 'gf': 2;
      default:
        switch (Std.int(toFloat(Reflect.field(line, 'type'), 2)))
        {
          case 1: 0;
          case 0: 1;
          default: 2;
        }
    };
  }

  static function targetName(slot:Int):String
  {
    return switch (slot)
    {
      case 0: 'bf';
      case 1: 'dad';
      default: 'gf';
    };
  }

  static function easeOf(ease:Dynamic, direction:Dynamic):{ease:String, easeDir:String}
  {
    final name:String = ease == null ? 'linear' : Std.string(ease);
    if (name == 'CLASSIC' || name == 'INSTANT') return {ease: 'INSTANT', easeDir: ''};
    final dir:String = direction == null ? '' : Std.string(direction);
    return {ease: name, easeDir: name == 'linear' ? '' : dir};
  }

  static function tagged(name:String, params:Array<Dynamic>, value:Dynamic):Dynamic
  {
    Reflect.setField(value, 'cneName', name);
    Reflect.setField(value, 'cneParams', params);
    return value;
  }

  public static function convertEvent(event:Dynamic, lines:Array<Dynamic>, timeChanges:Array<SongTimeChange>):Null<SongEventData>
  {
    final name:String = Std.string(Reflect.field(event, 'name') ?? '');
    final time:Float = toFloat(Reflect.field(event, 'time'), 0);
    final params:Array<Dynamic> = list(Reflect.field(event, 'params'));
    final param:Int->Dynamic = (index:Int) -> index < params.length ? params[index] : null;

    switch (name)
    {
      case 'BPM Change' | 'Time Signature Change' | 'Unknown':
        return null;
      case 'Camera Movement':
        final slot:Int = slotOf(lines, Std.int(toFloat(param(0), 0)));
        final value:Dynamic = {char: slot, ease: 'CLASSIC'};
        if (param(1) == false) value.ease = 'INSTANT';
        else if (param(3) != null && param(3) != 'CLASSIC')
        {
          final ease = easeOf(param(3), param(4));
          value.ease = ease.ease;
          Reflect.setField(value, 'easeDir', ease.easeDir);
          Reflect.setField(value, 'duration', toFloat(param(2), 4));
        }
        if (param(5) != null) Reflect.setField(value, 'x', toFloat(param(5), 0));
        if (param(6) != null) Reflect.setField(value, 'y', toFloat(param(6), 0));
        return new SongEventData(time, 'FocusCamera', tagged(name, params, value));
      case 'Camera Position':
        return new SongEventData(time, 'FocusCamera', tagged(name, params, {
          char: -1,
          x: toFloat(param(0), 0),
          y: toFloat(param(1), 0),
          ease: param(2) == false ? 'INSTANT' : 'CLASSIC'
        }));
      case 'Play Animation':
        final anim:String = Std.string(param(1) ?? '');
        if (anim.length == 0) return null;
        return new SongEventData(time, 'PlayAnimation', tagged(name, params, {
          target: targetName(slotOf(lines, Std.int(toFloat(param(0), 0)))),
          anim: anim,
          force: param(2) != false
        }));
      case 'Add Camera Zoom':
        final amount:Float = toFloat(param(0), 0.015);
        final hud:Bool = param(1) == 'camHUD';
        return new SongEventData(time, 'BopCameraOnce', tagged(name, params, hud ? {camGame: 0, camHUD: amount / 0.03} : {camGame: amount / 0.015, camHUD: 0}));
      case 'Camera Bop':
        final amount:Float = toFloat(param(0), 1);
        return new SongEventData(time, 'BopCameraOnce', tagged(name, params, {camGame: amount, camHUD: amount}));
      case 'Camera Zoom':
        if (param(2) == 'camHUD') return new SongEventData(time, 'CodenameEvent', tagged(name, params, {name: name, params: params}));
        final ease = param(0) == false ? {ease: 'INSTANT', easeDir: ''} : easeOf(param(4), param(5));
        return new SongEventData(time, 'ZoomCamera', tagged(name, params, {
          zoom: toFloat(param(1), 1),
          duration: toFloat(param(3), 4),
          ease: ease.ease,
          easeDir: ease.easeDir,
          mode: param(6) == 'direct' ? 'direct' : 'stage'
        }));
      case 'Camera Modulo Change':
        return new SongEventData(time, 'SetCameraBop', tagged(name, params, {
          rate: toFloat(param(0), 4),
          intensity: toFloat(param(1), 1)
        }));
      case 'Scroll Speed Change':
        final ease = param(0) == false ? {ease: 'INSTANT', easeDir: ''} : easeOf(param(3), param(4));
        return new SongEventData(time, 'ScrollSpeed', tagged(name, params, {
          scroll: toFloat(param(1), 1),
          duration: param(0) == false ? 0 : toFloat(param(2), 4),
          ease: ease.ease == 'INSTANT' ? 'linear' : ease.ease,
          easeDir: ease.easeDir,
          absolute: param(5) != true
        }));
      case 'Character Change':
        final id:String = Std.string(param(2) ?? '');
        if (id.length == 0) return null;
        return new SongEventData(time, 'ChangeCharacter', tagged(name, params, {
          target: targetName(slotOf(lines, Std.int(toFloat(param(0), 0)))),
          char: id,
          keepAnimation: true
        }));
      default:
        return new SongEventData(time, 'CodenameEvent', tagged(name, params, {name: name, params: params}));
    }
  }
}
