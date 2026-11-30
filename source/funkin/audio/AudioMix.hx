package funkin.audio;

class AudioMix
{
  public static var music(default, null):Float = 1;

  public static var sfx(default, null):Float = 1;

  public static var voices(default, null):Float = 1;

  public static function refresh():Void
  {
    music = Preferences.musicVolume / 100;
    sfx = Preferences.sfxVolume / 100;
    voices = Preferences.vocalsVolume / 100;
  }

  public static function forSound(sound:FunkinSound):Float
  {
    if (sound == FlxG.sound.music) return music;
    return switch (sound.category)
    {
      case 'music': music;
      case 'voices': voices;
      default: sfx;
    };
  }
}
