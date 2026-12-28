package funkin.modding.lua.luaj;

#if FEATURE_LUAJ
import funkin.data.song.SongData.SongChartData;
import funkin.data.song.SongData.SongNoteData;
import funkin.data.song.SongData.SongTimeChange;
import funkin.play.PlayState;

/**
 * Gives scripts the notes of the current song, or of a chart file, as a plain list.
 */
class LuaJChart
{
  public static function read(?path:String, ?difficulty:String):Dynamic
  {
    return path == null || path.length == 0 ? ofSong() : ofFile(path, difficulty);
  }

  static function ofSong():Dynamic
  {
    final game:Null<PlayState> = PlayState.instance;
    final chart = game?.currentChart;
    if (chart == null) return null;
    return describe(chart.notes, chart.timeChanges ?? [], chart.scrollSpeed);
  }

  static function ofFile(path:String, ?difficulty:String):Dynamic
  {
    final file:Null<String> = [path, 'assets/$path', 'assets/data/$path', 'assets/songs/$path'].find(candidate -> openfl.utils.Assets.exists(candidate));
    if (file == null) return null;
    final result = funkin.data.song.importer.MoonchartImporter.importChart(openfl.utils.Assets.getText(file), haxe.io.Path.extension(file));
    if (result == null) return null;
    final name:Null<String> = pickDifficulty(result.chartData, difficulty);
    if (name == null) return null;
    return describe(result.chartData.notes.get(name) ?? [], result.metadata.timeChanges ?? [], result.chartData.getScrollSpeed(name));
  }

  static function pickDifficulty(chart:SongChartData, wanted:Null<String>):Null<String>
  {
    final names:Array<String> = [for (name in chart.notes.keys()) name];
    if (wanted != null)
    {
      final lower:String = wanted.toLowerCase();
      final found:Null<String> = names.find(name -> name.toLowerCase() == lower);
      if (found != null) return found;
    }
    return names.contains(Constants.DEFAULT_DIFFICULTY) ? Constants.DEFAULT_DIFFICULTY : names[0];
  }

  static function beatAt(time:Float, changes:Array<SongTimeChange>):Float
  {
    var beat:Float = 0;
    for (index in 0...changes.length)
    {
      final change:SongTimeChange = changes[index];
      if (index > 0 && change.timeStamp > time) break;
      final next:Null<SongTimeChange> = changes[index + 1];
      final end:Float = next == null || next.timeStamp > time ? time : next.timeStamp;
      beat += (end - change.timeStamp) * change.bpm / 60000;
    }
    return beat;
  }

  static function describe(notes:Array<SongNoteData>, changes:Array<SongTimeChange>, speed:Float):Dynamic
  {
    return {
      bpm: changes.length > 0 ? changes[0].bpm : Conductor.instance.bpm,
      speed: speed,
      notes: [
        for (note in notes)
          {
            time: note.time,
            beat: beatAt(note.time, changes),
            lane: note.getDirection(),
            length: note.length,
            player: note.getMustHitNote() ? 1 : 0,
            type: note.kind ?? ''
          }
      ]
    };
  }
}
#end
