package funkin.ui.freeplay.dj;

import funkin.ui.freeplay.charselect.PlayableCharacter;

using StringTools;

class FreeplayDJBuilder
{
  public static function build(character:Null<PlayableCharacter>, x:Float, y:Float):Null<BaseFreeplayDJ>
  {
    if (character == null || character.getFreeplayDJData() == null) return null;
    final id:String = character.id;
    final script:String = scriptOf(character);
    return switch (renderTypeOf(character))
    {
      case 'animateatlas':
        script != '' ? AnimateAtlasFreeplayDJ.scriptInit(script, x, y, id) : new AnimateAtlasFreeplayDJ(x, y, id);
      case 'sparrow':
        script != '' ? SparrowFreeplayDJ.scriptInit(script, x, y, id) : new SparrowFreeplayDJ(x, y, id);
      case 'multisparrow':
        script != '' ? MultiSparrowFreeplayDJ.scriptInit(script, x, y, id) : new MultiSparrowFreeplayDJ(x, y, id);
      case 'packer':
        script != '' ? PackerFreeplayDJ.scriptInit(script, x, y, id) : new PackerFreeplayDJ(x, y, id);
      case 'custom':
        script != '' ? BaseFreeplayDJ.scriptInit(script, x, y, id) : new BaseFreeplayDJ(x, y, id);
      default:
        null;
    };
  }

  public static function canPlayIntro(character:Null<PlayableCharacter>):Bool
  {
    return character != null && (renderTypeOf(character) != 'custom' || scriptOf(character) != '');
  }

  static function renderTypeOf(character:PlayableCharacter):String
  {
    return (character.getFreeplayDJData()?.renderType ?? 'animateatlas').trim().toLowerCase();
  }

  static function scriptOf(character:PlayableCharacter):String
  {
    return (character.getFreeplayDJData()?.scriptClass ?? '').trim();
  }
}
