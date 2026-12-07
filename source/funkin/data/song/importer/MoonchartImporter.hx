package funkin.data.song.importer;

import funkin.data.song.SongData.SongChartData;
import funkin.data.song.SongData.SongMetadata;
import moonchart.backend.ChartStats;
import moonchart.backend.Converter;
import moonchart.backend.FormatData.Format;

typedef MoonchartImportResult =
{
  metadata:SongMetadata,
  chartData:SongChartData,
  formatName:String,
  summary:String
}

class MoonchartImporter
{
  static final UNSUPPORTED:Array<Format> = [MIDI, FNF_LUDUM_DARE];

  public static var extensions(get, never):Array<String>;

  static function get_extensions():Array<String>
  {
    return Converter.extensions().filter(ext -> ext != 'mid');
  }

  public static function supports(extension:Null<String>):Bool
  {
    return extensions.contains((extension ?? '').toLowerCase());
  }

  public static function detectFormatName(content:String, extension:String):Null<String>
  {
    final format:Null<Format> = Converter.detect(content, extension, UNSUPPORTED);
    return format == null ? null : Converter.info(format).name;
  }

  public static function importChart(content:String, extension:String, ?metaContent:String):Null<MoonchartImportResult>
  {
    final format:Null<Format> = Converter.detect(content, extension, UNSUPPORTED);
    if (format == null) return null;

    moonchart.Moonchart.DEFAULT_DIFF = Constants.DEFAULT_DIFFICULTY;
    final source = Converter.load(format, content, metaContent);
    final stats = ChartStats.analyze(source);
    final cleaned = moonchart.backend.ChartTools.convert(source, FNF_VSLICE, {minHoldLength: 10});
    final converted = Converter.stringify(cleaned.chart);
    if (converted.data == null || converted.meta == null) return null;

    final metadata:Null<SongMetadata> = SongRegistry.instance.parseEntryMetadataRaw(converted.meta, 'moonchart');
    final chartData:Null<SongChartData> = SongRegistry.instance.parseEntryChartDataRaw(converted.data, 'moonchart');
    if (metadata == null || chartData == null) return null;

    return {
      metadata: metadata,
      chartData: chartData,
      formatName: Converter.info(format).name,
      summary: ChartStats.summary(stats) + ' | ' + moonchart.backend.ChartRating.summary(moonchart.backend.ChartRating.rateChart(source)) + ' | '
        + moonchart.backend.ChartTools.summary(cleaned.report)
    };
  }
}
