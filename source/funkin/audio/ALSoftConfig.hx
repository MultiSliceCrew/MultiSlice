package funkin.audio;

#if (cpp && (desktop || android))
import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;
#end

@:keep
class ALSoftConfig
{
  #if (cpp && (desktop || android))
  static final CONFIG_NAME:String = 'multislice-alsoft.conf';

  public static var limiterEnabled:Bool = true;

  static function __init__():Void
  {
    try
    {
      final directory:Null<String> = getConfigDirectory();
      if (directory == null || directory.length == 0) return;
      if (!FileSystem.exists(directory)) FileSystem.createDirectory(directory);
      final path:String = Path.join([directory, CONFIG_NAME]);
      File.saveContent(path, buildConfig());
      Sys.putEnv('ALSOFT_CONF', path);
    }
    catch (e:Dynamic) {}
  }

  static function getConfigDirectory():Null<String>
  {
    #if android
    final packageName:Null<String> = haxe.macro.Compiler.getDefine('APP_PACKAGE_NAME');
    if (packageName == null || packageName.length == 0) return null;
    return '/data/data/$packageName/files';
    #elseif windows
    final temp:Null<String> = Sys.getEnv('TEMP') ?? Sys.getEnv('TMP');
    return temp == null ? null : Path.join([temp, 'MultiSlice']);
    #else
    final temp:String = Sys.getEnv('TMPDIR') ?? '/tmp';
    return Path.join([temp, 'MultiSlice']);
    #end
  }

  static function buildConfig():String
  {
    final lines:Array<String> = [
      '[general]',
      'channels=stereo',
      'sample-type=float32',
      'stereo-mode=speakers',
      'stereo-encoding=panpot',
      'hrtf=false',
      'cf_level=0',
      'resampler=bsinc24',
      'front-stablizer=false',
      'output-limiter=' + (limiterEnabled ? 'true' : 'false'),
      'volume-adjust=0',
      'sources=512',
      #if android
      'frequency=48000',
      'period_size=480',
      'periods=3',
      #else
      'frequency=44100',
      'period_size=441',
      'periods=3',
      #end
      '',
      '[decoder]',
      'hq-mode=false',
      'distance-comp=false',
      'nfc=false',
      ''
    ];
    return lines.join('\n');
  }
  #end
}
