package funkin.assets.paths;

using StringTools;

/**
 * Sends asset paths somewhere else.
 *
 * - Aliases (`alias`, `aliasFolder`) always win, even when the old file exists. Use them to rename assets without breaking scripts and mods.
 * - Engine rules only run when a path is missing, and look for the file where Psych Engine and Codename Engine mods keep it.
 *
 * Mods can also redirect their own files with `_polymod_redirects.json`.
 */
@:nullSafety
class PathRedirects
{
  /**
   * Turns every alias and rule off.
   */
  public static var enabled:Bool = true;

  /**
   * Look for missing assets where Psych Engine mods keep them.
   */
  public static var psychPaths:Bool = true;

  /**
   * Look for missing assets where Codename Engine mods keep them.
   */
  public static var codenamePaths:Bool = true;

  static final MAX_DEPTH:Int = 8;

  static final aliases:Map<String, String> = [];
  static final folders:Array<FolderAlias> = [];
  static final rules:Array<PathRule> = [];
  static var builtInRulesAdded:Bool = false;

  /**
   * Makes `from` load `to` instead. Both are asset paths with their extension, with or without `assets/`.
   */
  public static function alias(from:String, to:String):Void
  {
    final key:String = normalize(from);
    final target:String = normalize(to);
    if (key == target) return;
    aliases.set(key, target);
    changed();
  }

  /**
   * Removes an alias made with `alias`.
   */
  public static function removeAlias(from:String):Bool
  {
    final removed:Bool = aliases.remove(normalize(from));
    if (removed) changed();
    return removed;
  }

  /**
   * Makes every path inside the `from` folder load from the `to` folder instead.
   */
  public static function aliasFolder(from:String, to:String):Void
  {
    final key:String = folder(from);
    final target:String = folder(to);
    if (key == target) return;
    for (entry in folders)
    {
      if (entry.from == key)
      {
        entry.to = target;
        changed();
        return;
      }
    }
    folders.push({from: key, to: target});
    folders.sort((a, b) -> b.from.length - a.from.length);
    changed();
  }

  /**
   * Removes a folder alias made with `aliasFolder`.
   */
  public static function removeFolderAlias(from:String):Bool
  {
    final key:String = folder(from);
    for (entry in folders)
    {
      if (entry.from == key)
      {
        folders.remove(entry);
        changed();
        return true;
      }
    }
    return false;
  }

  /**
   * Removes every alias and folder alias. Engine rules stay.
   */
  public static function clearAliases():Void
  {
    aliases.clear();
    folders.resize(0);
    changed();
  }

  /**
   * Adds a rule for missing paths. `template` uses `$1`, `$2`... for the pattern's groups.
   * The first rule whose result exists wins.
   *
   * ```haxe
   * PathRedirects.addRule(~/^assets\/images\/old\/(.+)$/, 'assets/images/new/$1');
   * ```
   */
  public static function addRule(pattern:EReg, template:String, engine:String = 'custom'):Void
  {
    addBuiltInRules();
    rules.push({pattern: pattern, templates: [template], engine: engine});
    changed();
  }

  /**
   * Removes the rules added with `addRule` for an engine name, `custom` by default.
   */
  public static function removeRules(engine:String = 'custom'):Int
  {
    var removed:Int = 0;
    var i:Int = rules.length;
    while (i-- > 0)
    {
      if (rules[i].engine == engine)
      {
        rules.splice(i, 1);
        removed++;
      }
    }
    if (removed > 0) changed();
    return removed;
  }

  /**
   * Where an alias sends a path, following chained aliases, or `null` when there is none.
   * @param filePath A full path starting with `assets/`.
   */
  public static function aliasOf(filePath:String):Null<String>
  {
    if (!enabled) return null;
    final moved:Null<String> = MovedAssets.findAsset(filePath);
    if (folders.length == 0 && !aliases.keys().hasNext()) return moved;
    var current:String = moved ?? filePath;
    var found:Null<String> = moved;
    for (_ in 0...MAX_DEPTH)
    {
      var next:Null<String> = aliases.get(current);
      if (next == null)
      {
        for (entry in folders)
        {
          if (current.startsWith(entry.from))
          {
            next = entry.to + current.substr(entry.from.length);
            break;
          }
        }
      }
      if (next == null || next == current || next == filePath) break;
      found = next;
      current = next;
    }
    return found;
  }

  /**
   * Looks for a missing file where other engines keep it.
   * @param filePath A full path starting with `assets/`.
   * @return The first existing path, or `null`.
   */
  public static function engineRedirect(filePath:String):Null<String>
  {
    if (!enabled) return null;
    addBuiltInRules();
    for (rule in rules)
    {
      if (rule.engine == 'psych' && !psychPaths) continue;
      if (rule.engine == 'codename' && !codenamePaths) continue;
      if (rule.engine == 'both' && !psychPaths && !codenamePaths) continue;
      if (!rule.pattern.match(filePath)) continue;
      for (template in rule.templates)
      {
        final candidate:String = fill(rule.pattern, template);
        if (candidate != filePath && funkin.assets.Assets.exists(candidate)) return candidate;
      }
    }
    return null;
  }

  /**
   * Every alias and rule, one per line, for the console.
   */
  public static function describe():String
  {
    addBuiltInRules();
    final lines:Array<String> = [];
    for (from => to in aliases)
      lines.push('alias $from -> $to');
    for (entry in folders)
      lines.push('folder ${entry.from} -> ${entry.to}');
    for (rule in rules)
      lines.push('${rule.engine} rule -> ${rule.templates.join(' | ')}');
    return lines.join('\n');
  }

  static function fill(pattern:EReg, template:String):String
  {
    var result:String = template;
    var i:Int = 9;
    while (i >= 1)
    {
      final token:String = '$' + i;
      if (result.indexOf(token) >= 0)
      {
        var group:String = '';
        try
        {
          group = pattern.matched(i) ?? '';
        }
        catch (_) {}
        result = result.replace(token, group);
      }
      i--;
    }
    return result;
  }

  static function addBuiltInRules():Void
  {
    if (builtInRulesAdded) return;
    builtInRulesAdded = true;

    // Character spritesheets: Psych and Codename keep them in images/characters.
    rules.push({
      pattern: ~/^assets\/gameplay\/characters\/[^\/]+\/(.+)\.(png|xml|txt)$/i,
      templates: ['assets/images/characters/$1.$2'],
      engine: 'both'
    });

    // Stage images: Psych puts them in images or images/<stage>, Codename in images/stages/<stage>.
    rules.push({
      pattern: ~/^assets\/gameplay\/stages\/([^\/]+)\/(.+)\.(png|xml|txt)$/i,
      templates: ['assets/images/$2.$3', 'assets/images/$1/$2.$3'],
      engine: 'psych'
    });
    rules.push({
      pattern: ~/^assets\/gameplay\/stages\/([^\/]+)\/(.+)\.(png|xml|txt)$/i,
      templates: ['assets/images/stages/$1/$2.$3', 'assets/images/stages/$2.$3'],
      engine: 'codename'
    });

    // Health icons: Psych names them icon-<name>.
    rules.push({
      pattern: ~/^assets\/images\/icons\/([^\/]+)\.(png|xml)$/i,
      templates: ['assets/images/icons/icon-$1.$2'],
      engine: 'psych'
    });

    // Sounds and music asked for by their new folders.
    rules.push({
      pattern: ~/^assets\/(?:gameplay|ui)\/(?:.+\/)?([^\/]+)\.(ogg|wav|mp3)$/i,
      templates: ['assets/sounds/$1.$2', 'assets/music/$1.$2'],
      engine: 'both'
    });

    rules.push({
      pattern: ~/^assets\/(?:shared\/)?(images|sounds)\/(.+)$/i,
      templates: ['assets/compat/psych/$1/$2'],
      engine: 'psych'
    });

    // Shaders: Psych and Codename both use a shaders folder at the root.
    rules.push({
      pattern: ~/^assets\/(?:.+\/)?shaders\/([^\/]+)\.(frag|vert)$/i,
      templates: ['assets/shaders/$1.$2'],
      engine: 'both'
    });
  }

  static function normalize(path:String):String
  {
    var result:String = haxe.io.Path.normalize(path.replace('\\', '/'));
    if (result.indexOf(':') >= 0) result = result.substr(result.indexOf(':') + 1);
    if (!result.startsWith('assets/')) result = 'assets/$result';
    return result;
  }

  static function folder(path:String):String
  {
    final result:String = normalize(path);
    return result.endsWith('/') ? result : '$result/';
  }

  static function changed():Void
  {
    funkin.assets.Paths.clearCache();
  }
}

private typedef FolderAlias =
{
  var from:String;
  var to:String;
}

private typedef PathRule =
{
  var pattern:EReg;
  var templates:Array<String>;
  var engine:String;
}
