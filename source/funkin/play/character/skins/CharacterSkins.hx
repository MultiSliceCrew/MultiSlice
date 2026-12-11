package funkin.play.character.skins;

import funkin.data.character.CharacterRegistry;
import haxe.Json;

using StringTools;

typedef CharacterSkinPair =
{
  var player:Null<String>;
  var opponent:Null<String>;
}

typedef CharacterSkin =
{
  var id:String;
  var name:String;
  var mod:String;
  var player:String;
  var opponent:String;
  var variants:Map<String, CharacterSkinPair>;
}

typedef DetectedSkin =
{
  var base:String;
  var player:String;
  var opponent:String;
  var variants:Map<String, CharacterSkinPair>;
}

/**
 * Character skins, in the Psych Online format: a character with an opponent and a playable version, picked once and used in every song.
 */
class CharacterSkins
{
  public static final OPPONENT_SUFFIXES:Array<String> = ['-opponent', '-left'];
  public static final PLAYER_SUFFIXES:Array<String> = ['-player', '-playable', '-right'];
  public static final VARIANTS:Array<String> = ['pixel', 'christmas', 'car', 'blazin'];
  public static final DATA_PATH:String = 'data/skins/';

  static final BLACKLIST:Array<String> = ['default'];

  public static var list(default, null):Array<CharacterSkin> = [];

  public static var selected(get, never):Null<CharacterSkin>;

  static function get_selected():Null<CharacterSkin>
  {
    final id:String = Preferences.characterSkin;
    if (id == '') return null;
    if (list.length == 0) reload();
    return find(id);
  }

  /**
   * Finds every skin pair in a list of character ids, like Psych Online does.
   * `name` with `name-player`, `name-opponent` with `name`, `name` with `name-playable`, and `name-left` with `name-right` all count.
   */
  public static function detect(names:Array<String>):Array<DetectedSkin>
  {
    final known:Map<String, Bool> = [for (name in names) name => true];
    final taken:Map<String, Bool> = [];
    final results:Array<DetectedSkin> = [];
    final sorted:Array<String> = names.copy();
    sorted.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));

    function add(base:String, opponent:String, player:String):Bool
    {
      if (BLACKLIST.contains(base)) return false;
      for (variant in VARIANTS)
        if (base.endsWith('-$variant')) return false;
      for (result in results)
        if (result.base == base) return false;

      final variants:Map<String, CharacterSkinPair> = [];
      for (variant in VARIANTS)
      {
        final pair:CharacterSkinPair = {player: findVariant(known, base, variant, player, PLAYER_SUFFIXES), opponent: findVariant(known, base, variant, opponent, OPPONENT_SUFFIXES)};
        if (pair.player != null || pair.opponent != null) variants.set(variant, pair);
      }

      results.push({base: base, player: player, opponent: opponent, variants: variants});
      taken.set(player, true);
      taken.set(opponent, true);
      return true;
    }

    for (name in sorted)
    {
      if (taken.exists(name)) continue;

      var added:Bool = false;
      for (suffix in PLAYER_SUFFIXES)
      {
        if (!name.endsWith(suffix)) continue;
        final base:String = name.substr(0, name.length - suffix.length);
        var opponent:Null<String> = known.exists(base) ? base : null;
        for (opponentSuffix in OPPONENT_SUFFIXES)
          if (opponent == null && known.exists(base + opponentSuffix)) opponent = base + opponentSuffix;
        if (opponent != null) added = add(base, opponent, name);
        break;
      }
      if (added) continue;

      for (suffix in OPPONENT_SUFFIXES)
      {
        if (!name.endsWith(suffix)) continue;
        final base:String = name.substr(0, name.length - suffix.length);
        var player:Null<String> = known.exists(base) ? base : null;
        for (playerSuffix in PLAYER_SUFFIXES)
          if (known.exists(base + playerSuffix)) player = base + playerSuffix;
        if (player != null) add(base, name, player);
        break;
      }
    }

    return results;
  }

  static function findVariant(known:Map<String, Bool>, base:String, variant:String, chosen:String, suffixes:Array<String>):Null<String>
  {
    final suffix:String = chosen.substr(base.length);
    final candidates:Array<String> = ['$base-$variant$suffix'];
    for (other in suffixes)
      candidates.push('$base-$variant$other');
    if (suffix == '') candidates.push('$base-$variant');
    for (candidate in candidates)
      if (known.exists(candidate)) return candidate;
    return null;
  }

  /**
   * Turns detected skins into the skin file a mod ships at `data/skins/<mod>.json`.
   * @param rename Maps a character id from the mod to the id it was given in the game.
   */
  public static function serialize(modId:String, skins:Array<DetectedSkin>, ?rename:String->String):String
  {
    final map = (id:Null<String>) -> id == null ? null : (rename != null ? rename(id) : id);
    return Json.stringify({
      version: '1.0.0',
      mod: modId,
      skins: [
        for (skin in skins)
          {
            id: skin.base,
            name: prettify(skin.base),
            player: map(skin.player),
            opponent: map(skin.opponent),
            variants: [
              for (variant => pair in skin.variants)
                {variant: variant, player: map(pair.player), opponent: map(pair.opponent)}
            ]
          }
      ]
    }, null, '\t');
  }

  public static function prettify(id:String):String
  {
    return [for (word in id.replace('_', '-').split('-')) if (word.length > 0) word.charAt(0).toUpperCase() + word.substr(1)].join(' ');
  }

  /**
   * Reads the skin files of every loaded mod.
   */
  public static function reload():Array<CharacterSkin>
  {
    final found:Array<CharacterSkin> = [];
    for (file in funkin.assets.Assets.listDataFilesInPath(DATA_PATH))
    {
      try
      {
        final raw:Dynamic = Json.parse(openfl.utils.Assets.getText('assets/$DATA_PATH$file.json'));
        final modId:String = Std.string(raw.mod ?? file);
        final entries:Array<Dynamic> = Std.isOfType(raw.skins, Array) ? raw.skins : [];
        for (entry in entries)
        {
          final player:Null<String> = entry.player;
          final opponent:Null<String> = entry.opponent;
          if (player == null || !CharacterRegistry.instance.hasEntry(player)) continue;
          final variants:Map<String, CharacterSkinPair> = [];
          final rawVariants:Array<Dynamic> = Std.isOfType(entry.variants, Array) ? entry.variants : [];
          for (variant in rawVariants)
          {
            if (variant?.variant == null) continue;
            variants.set(Std.string(variant.variant), {player: existing(variant.player), opponent: existing(variant.opponent)});
          }
          final id:String = '$modId:${entry.id ?? player}';
          if (find(id, found) != null) continue;
          found.push({
            id: id,
            name: Std.string(entry.name ?? prettify(player)),
            mod: modId,
            player: player,
            opponent: existing(opponent) ?? player,
            variants: variants
          });
        }
      }
      catch (e:Dynamic)
      {
        trace(' WARNING '.warning() + ' Could not read the skins in $file: $e');
      }
    }
    list = found;
    return found;
  }

  static function existing(id:Null<String>):Null<String>
  {
    return id != null && CharacterRegistry.instance.hasEntry(id) ? id : null;
  }

  public static function find(id:String, ?within:Array<CharacterSkin>):Null<CharacterSkin>
  {
    for (skin in within ?? list)
      if (skin.id == id) return skin;
    return null;
  }

  /**
   * The character to use in place of the song's character, or the song's own if no skin applies.
   * @param songCharacter The character the chart asks for.
   * @param playable Whether it is the side the player controls.
   */
  public static function resolve(songCharacter:Null<String>, playable:Bool = true):Null<String>
  {
    final skin:Null<CharacterSkin> = selected;
    if (skin == null || songCharacter == null || songCharacter == '') return songCharacter;
    if (songCharacter == skin.player || songCharacter == skin.opponent) return songCharacter;

    var variant:Null<String> = null;
    for (candidate in VARIANTS)
      if (songCharacter.endsWith('-$candidate') || songCharacter.indexOf('-$candidate-') >= 0) variant = candidate;

    if (variant != null)
    {
      final pair:Null<CharacterSkinPair> = skin.variants.get(variant);
      final picked:Null<String> = pair == null ? null : (playable ? pair.player ?? pair.opponent : pair.opponent ?? pair.player);
      return picked ?? (variant == 'blazin' ? songCharacter : (playable ? skin.player : skin.opponent));
    }

    return playable ? skin.player : skin.opponent;
  }
}
