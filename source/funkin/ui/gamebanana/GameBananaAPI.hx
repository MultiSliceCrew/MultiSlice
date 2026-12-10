package funkin.ui.gamebanana;

import haxe.Json;
import openfl.events.Event;
import openfl.events.IOErrorEvent;
import openfl.events.SecurityErrorEvent;
import openfl.net.URLLoader;
import openfl.net.URLLoaderDataFormat;
import openfl.net.URLRequest;
import openfl.utils.ByteArray;

using StringTools;

enum GameBananaSort
{
  Featured;
  Newest;
  Updated;
  MostDownloaded;
  MostLiked;
  MostViewed;
  Alphabetical;
}

typedef GameBananaTag =
{
  id:Int,
  name:String,
  ?count:Int
}

typedef GameBananaMod =
{
  id:Int,
  name:String,
  author:String,
  category:String,
  subCategory:String,
  thumbnail:Null<String>,
  likes:Int,
  views:Int,
  dateAdded:Float,
  dateModified:Float,
  tags:Array<String>,
  mature:Bool,
  hasFiles:Bool,
  url:String
}

typedef GameBananaFile =
{
  id:Int,
  name:String,
  size:Int,
  downloads:Int,
  description:String,
  downloadUrl:String,
  installable:Bool,
  dateAdded:Float,
  archived:Bool,
  problem:Null<String>
}

typedef GameBananaDetails =
{
  mod:GameBananaMod,
  description:String,
  downloads:Int,
  files:Array<GameBananaFile>,
  screenshots:Array<String>,
  requirements:Array<String>,
  version:String,
  license:String,
  credits:Array<String>,
  updates:Int,
  alternateSources:Array<String>,
  videos:Array<String>,
  latestFile:Float
}

typedef GameBananaPage =
{
  mods:Array<GameBananaMod>,
  page:Int,
  total:Int,
  complete:Bool
}

class GameBananaAPI
{
  public static final GAME_ID:Int = 8694;

  public static final BASE_URL:String = 'https://gamebanana.com/apiv11';

  public static final PER_PAGE:Int = 15;

  public static final ROOT_CATEGORIES:Array<Int> = [43771, 29202];

  public static final INSTALLABLE:Array<String> = ['.zip', '.fnfmod', '.rar', '.7z'];

  static final YOUTUBE_ID:EReg = ~/(?:youtube(?:-nocookie)?\.com\/(?:embed\/|watch\?(?:[^"'<>\s]*&(?:amp;)?)?v=|shorts\/|v\/)|youtu\.be\/)([A-Za-z0-9_-]{11})/;

  static final CACHE_SECONDS:Float = 300;

  static final DISK_FRESH_SECONDS:Float = 600;

  static final DISK_STALE_SECONDS:Float = 7 * 24 * 60 * 60;

  static final MAX_PARALLEL:Int = 8;

  static final MAX_MEMORY_IMAGES:Int = 300;

  static final cache:Map<String, {time:Float, data:Dynamic}> = [];

  static final imageCache:Map<String, ByteArray> = [];

  static final imageOrder:Array<String> = [];

  static final inFlight:Map<String, Array<{onSuccess:Dynamic->Void, onError:String->Void}>> = [];

  static final pending:Array<Array<{url:String, format:URLLoaderDataFormat, onSuccess:Dynamic->Void, onError:String->Void}>> = [[], [], []];

  static var running:Int = 0;

  static var categoriesLoaded:Null<Array<GameBananaTag>> = null;

  static function encode(value:String):String
  {
    return StringTools.urlEncode(value);
  }

  public static function sortName(sort:GameBananaSort):String
  {
    return switch (sort)
    {
      case Featured: 'Featured';
      case Newest: 'Newest';
      case Updated: 'Recently updated';
      case MostDownloaded: 'Most downloaded';
      case MostLiked: 'Most liked';
      case MostViewed: 'Most viewed';
      case Alphabetical: 'A to Z';
    };
  }

  public static function allSorts():Array<GameBananaSort>
  {
    return [Featured, Newest, Updated, MostDownloaded, MostLiked, MostViewed, Alphabetical];
  }

  static function indexSort(sort:GameBananaSort):Null<String>
  {
    return switch (sort)
    {
      case MostDownloaded: 'Generic_MostDownloaded';
      case MostLiked: 'Generic_MostLiked';
      case MostViewed: 'Generic_MostViewed';
      case Alphabetical: 'Generic_Alphabetically';
      case Newest: 'Generic_Newest';
      default: null;
    };
  }

  public static function browseUrl(page:Int, sort:GameBananaSort, categoryId:Int):String
  {
    if (categoryId <= 0 && (sort == Featured || sort == Updated))
    {
      final order:String = sort == Updated ? 'updated' : 'default';
      return '$BASE_URL/Game/$GAME_ID/Subfeed?_nPage=$page&_sSort=$order&_csvModelInclusions=Mod';
    }
    final filter:String = categoryId > 0 ? '_aFilters%5BGeneric_Category%5D=$categoryId' : '_aFilters%5BGeneric_Game%5D=$GAME_ID';
    final alias:Null<String> = indexSort(sort);
    final order:String = alias == null ? '' : '&_sSort=$alias';
    return '$BASE_URL/Mod/Index?_nPerpage=$PER_PAGE&_nPage=$page$order&$filter';
  }

  public static function searchUrl(query:String, page:Int):String
  {
    return '$BASE_URL/Util/Search/Results?_sSearchString=${encode(query)}&_idGameRow=$GAME_ID&_sModelName=Mod&_sOrder=best_match&_nPage=$page';
  }

  public static function browse(page:Int, sort:GameBananaSort, categoryId:Int, onSuccess:GameBananaPage->Void, onError:String->Void):Void
  {
    requestJson(browseUrl(page, sort, categoryId), data -> onSuccess(parsePage(data, page)), onError);
  }

  public static function search(query:String, page:Int, onSuccess:GameBananaPage->Void, onError:String->Void):Void
  {
    requestJson(searchUrl(query, page), data -> onSuccess(parsePage(data, page)), onError);
  }

  public static function details(id:Int, onSuccess:GameBananaDetails->Void, onError:String->Void):Void
  {
    requestJson('$BASE_URL/Mod/$id/ProfilePage', data ->
    {
      final parsed:Null<GameBananaDetails> = parseDetails(data);
      if (parsed == null) onError('GameBanana sent a page that could not be read.');
      else
        onSuccess(parsed);
    }, onError);
  }

  public static function categories(onReady:Array<GameBananaTag>->Void):Void
  {
    if (categoriesLoaded != null)
    {
      onReady(categoriesLoaded);
      return;
    }
    final result:Array<GameBananaTag> = [];
    var remaining:Int = ROOT_CATEGORIES.length;
    final finish = () ->
    {
      remaining--;
      if (remaining > 0) return;
      result.sort((a, b) -> Reflect.compare(a.name.toLowerCase(), b.name.toLowerCase()));
      categoriesLoaded = result;
      onReady(result);
    };
    for (root in ROOT_CATEGORIES)
    {
      requestJson('$BASE_URL/Mod/Categories?_sSort=a_to_z&_bShowEmpty=false&_idCategoryRow=$root', data ->
      {
        if (Std.isOfType(data, Array))
        {
          for (entry in (data : Array<Dynamic>))
          {
            final id:Int = int(Reflect.field(entry, '_idRow'));
            final name:String = string(Reflect.field(entry, '_sName'));
            if (id <= 0 || name.length == 0 || result.exists(tag -> tag.id == id)) continue;
            result.push({id: id, name: name, count: int(Reflect.field(entry, '_nItemCount'))});
          }
        }
        finish();
      }, _ -> finish());
    }
  }

  public static function image(url:String, onSuccess:ByteArray->Void, ?onError:String->Void):Void
  {
    final cached:Null<ByteArray> = imageCache.get(url);
    if (cached != null)
    {
      onSuccess(cached);
      return;
    }
    #if sys
    final path:Null<String> = diskPath('images', url, '.bin');
    final stored:Null<haxe.io.Bytes> = path == null ? null : readDisk(path, -1);
    if (stored != null)
    {
      final bytes:ByteArray = ByteArray.fromBytes(stored);
      rememberImage(url, bytes);
      onSuccess(bytes);
      return;
    }
    #end
    request(url, BINARY, 1, data ->
    {
      final bytes:ByteArray = data;
      rememberImage(url, bytes);
      #if sys
      if (path != null) writeDisk(path, bytes);
      #end
      onSuccess(bytes);
    }, onError ?? (_ -> {}));
  }

  static function rememberImage(url:String, bytes:ByteArray):Void
  {
    if (!imageCache.exists(url)) imageOrder.push(url);
    imageCache.set(url, bytes);
    while (imageOrder.length > MAX_MEMORY_IMAGES) imageCache.remove(imageOrder.shift());
  }

  public static function cancelImages():Void
  {
    pending[1].resize(0);
  }

  public static function prefetchPage(page:Int, sort:GameBananaSort, categoryId:Int, ?query:String):Void
  {
    final url:String = query != null && query.length > 0 ? searchUrl(query, page) : browseUrl(page, sort, categoryId);
    requestJson(url, _ -> {}, _ -> {}, 2);
  }

  public static function prefetchDetails(id:Int):Void
  {
    requestJson('$BASE_URL/Mod/$id/ProfilePage', _ -> {}, _ -> {}, 2);
  }

  #if sys
  static function diskPath(kind:String, url:String, extension:String):Null<String>
  {
    try
    {
      final root:String = haxe.io.Path.join([lime.system.System.applicationStorageDirectory, 'gamebanana', kind]);
      if (!sys.FileSystem.exists(root)) sys.FileSystem.createDirectory(root);
      return haxe.io.Path.join([root, haxe.crypto.Md5.encode(url) + extension]);
    }
    catch (e:Dynamic)
    {
      return null;
    }
  }

  static function diskAge(path:String):Float
  {
    try
    {
      if (!sys.FileSystem.exists(path)) return -1;
      return (Date.now().getTime() - sys.FileSystem.stat(path).mtime.getTime()) / 1000;
    }
    catch (e:Dynamic)
    {
      return -1;
    }
  }

  static function readDisk(path:String, maxAge:Float):Null<haxe.io.Bytes>
  {
    final age:Float = diskAge(path);
    if (age < 0 || (maxAge >= 0 && age > maxAge)) return null;
    try
    {
      return sys.io.File.getBytes(path);
    }
    catch (e:Dynamic)
    {
      return null;
    }
  }

  static function writeDisk(path:String, bytes:haxe.io.Bytes):Void
  {
    try
    {
      sys.io.File.saveBytes(path, bytes);
    }
    catch (e:Dynamic) {}
  }
  #end

  static function requestJson(url:String, onSuccess:Dynamic->Void, onError:String->Void, priority:Int = 0):Void
  {
    final cached = cache.get(url);
    if (cached != null && haxe.Timer.stamp() - cached.time < CACHE_SECONDS)
    {
      onSuccess(cached.data);
      return;
    }
    #if sys
    final path:Null<String> = diskPath('api', url, '.json');
    if (path != null)
    {
      final fresh:Null<haxe.io.Bytes> = readDisk(path, DISK_FRESH_SECONDS);
      if (fresh != null)
      {
        try
        {
          final data:Dynamic = Json.parse(fresh.toString());
          cache.set(url, {time: haxe.Timer.stamp(), data: data});
          onSuccess(data);
          return;
        }
        catch (e:Dynamic) {}
      }
    }
    final fallback = (reason:String) ->
    {
      final stale:Null<haxe.io.Bytes> = path == null ? null : readDisk(path, DISK_STALE_SECONDS);
      if (stale != null)
      {
        try
        {
          onSuccess(Json.parse(stale.toString()));
          return;
        }
        catch (e:Dynamic) {}
      }
      onError(reason);
    };
    #else
    final fallback = onError;
    #end
    final waiting = inFlight.get(url);
    if (waiting != null)
    {
      waiting.push({onSuccess: onSuccess, onError: fallback});
      return;
    }
    inFlight.set(url, [{onSuccess: onSuccess, onError: fallback}]);
    final finishAll = (data:Dynamic, reason:Null<String>) ->
    {
      final listeners = inFlight.get(url) ?? [];
      inFlight.remove(url);
      for (listener in listeners)
      {
        if (reason == null) listener.onSuccess(data);
        else
          listener.onError(reason);
      }
    };
    request(url, TEXT, priority, raw ->
    {
      final onSuccess = (data:Dynamic) -> finishAll(data, null);
      final onError = (reason:String) -> finishAll(null, reason);
      var data:Dynamic = null;
      try
      {
        data = Json.parse(Std.string(raw));
      }
      catch (e:Dynamic)
      {
        onError('GameBanana sent something that is not JSON.');
        return;
      }
      if (data != null && Reflect.hasField(data, '_sErrorCode'))
      {
        onError(string(Reflect.field(data, '_sErrorMessage'), 'GameBanana returned an error.'));
        return;
      }
      cache.set(url, {time: haxe.Timer.stamp(), data: data});
      #if sys
      if (path != null) writeDisk(path, haxe.io.Bytes.ofString(Std.string(raw)));
      #end
      onSuccess(data);
    }, reason -> finishAll(null, reason));
  }

  static function request(url:String, format:URLLoaderDataFormat, priority:Int, onSuccess:Dynamic->Void, onError:String->Void):Void
  {
    pending[Std.int(Math.max(0, Math.min(2, priority)))].push({url: url, format: format, onSuccess: onSuccess, onError: onError});
    pump();
  }

  static function nextJob()
  {
    for (queue in pending)
    {
      if (queue.length > 0) return queue.shift();
    }
    return null;
  }

  static function pump():Void
  {
    while (running < MAX_PARALLEL)
    {
      final job = nextJob();
      if (job == null) break;
      running++;
      start(job.url, job.format, data ->
      {
        running--;
        job.onSuccess(data);
        pump();
      }, reason ->
      {
        running--;
        job.onError(reason);
        pump();
      });
    }
  }

  static function start(url:String, format:URLLoaderDataFormat, onSuccess:Dynamic->Void, onError:String->Void):Void
  {
    final loader:URLLoader = new URLLoader();
    loader.dataFormat = format;
    var finished:Bool = false;
    final done = () ->
    {
      finished = true;
      @:privateAccess loader.__removeAllListeners();
    };
    loader.addEventListener(Event.COMPLETE, _ ->
    {
      if (finished) return;
      final data:Dynamic = loader.data;
      done();
      onSuccess(data);
    });
    loader.addEventListener(IOErrorEvent.IO_ERROR, (event:IOErrorEvent) ->
    {
      if (finished) return;
      done();
      onError('Could not reach GameBanana (${event.text}).');
    });
    loader.addEventListener(SecurityErrorEvent.SECURITY_ERROR, (event:SecurityErrorEvent) ->
    {
      if (finished) return;
      done();
      onError('Could not reach GameBanana (${event.text}).');
    });
    try
    {
      loader.load(new URLRequest(url));
    }
    catch (e:Dynamic)
    {
      if (finished) return;
      done();
      onError('Could not reach GameBanana ($e).');
    }
  }

  static function parsePage(data:Dynamic, page:Int):GameBananaPage
  {
    final records:Array<Dynamic> = Std.isOfType(Reflect.field(data, '_aRecords'), Array) ? Reflect.field(data, '_aRecords') : [];
    final metadata:Dynamic = Reflect.field(data, '_aMetadata');
    final mods:Array<GameBananaMod> = [];
    for (record in records)
    {
      if (record == null) continue;
      final model:String = string(Reflect.field(record, '_sModelName'), 'Mod');
      if (model != 'Mod') continue;
      final game:Dynamic = Reflect.field(record, '_aGame');
      if (game != null && int(Reflect.field(game, '_idRow')) != 0 && int(Reflect.field(game, '_idRow')) != GAME_ID) continue;
      final parsed:Null<GameBananaMod> = parseMod(record);
      if (parsed != null) mods.push(parsed);
    }
    return {
      mods: mods,
      page: page,
      total: metadata == null ? mods.length : int(Reflect.field(metadata, '_nRecordCount')),
      complete: metadata == null || Reflect.field(metadata, '_bIsComplete') == true
    };
  }

  static function parseMod(record:Dynamic):Null<GameBananaMod>
  {
    final id:Int = int(Reflect.field(record, '_idRow'));
    if (id <= 0) return null;
    final submitter:Dynamic = Reflect.field(record, '_aSubmitter');
    final root:Dynamic = Reflect.field(record, '_aRootCategory') ?? Reflect.field(record, '_aCategory');
    final sub:Dynamic = Reflect.field(record, '_aSubCategory');
    final visibility:String = string(Reflect.field(record, '_sInitialVisibility'), 'show');
    return {
      id: id,
      name: clean(string(Reflect.field(record, '_sName'), 'Untitled')),
      author: submitter == null ? 'Unknown' : string(Reflect.field(submitter, '_sName'), 'Unknown'),
      category: root == null ? '' : string(Reflect.field(root, '_sName')),
      subCategory: sub == null ? '' : string(Reflect.field(sub, '_sName')),
      thumbnail: firstImage(Reflect.field(record, '_aPreviewMedia'), '_sFile220'),
      likes: int(Reflect.field(record, '_nLikeCount')),
      views: int(Reflect.field(record, '_nViewCount')),
      dateAdded: float(Reflect.field(record, '_tsDateAdded')),
      dateModified: Math.max(float(Reflect.field(record, '_tsDateModified')), float(Reflect.field(record, '_tsDateUpdated'))),
      tags: parseTags(Reflect.field(record, '_aTags')),
      mature: visibility != 'show' || Reflect.field(record, '_bHasContentRatings') == true,
      hasFiles: Reflect.field(record, '_bHasFiles') != false,
      url: string(Reflect.field(record, '_sProfileUrl'), 'https://gamebanana.com/mods/$id')
    };
  }

  static function parseDetails(data:Dynamic):Null<GameBananaDetails>
  {
    if (data == null) return null;
    final mod:Null<GameBananaMod> = parseMod(data);
    if (mod == null) return null;
    final category:Dynamic = Reflect.field(data, '_aCategory');
    if (category != null && mod.subCategory.length == 0) mod.subCategory = string(Reflect.field(category, '_sName'));
    final files:Array<GameBananaFile> = [];
    final rawFiles:Dynamic = Reflect.field(data, '_aFiles');
    if (Std.isOfType(rawFiles, Array))
    {
      for (file in (rawFiles : Array<Dynamic>))
      {
        final name:String = string(Reflect.field(file, '_sFile'), 'file');
        final lower:String = name.toLowerCase();
        final antivirus:String = string(Reflect.field(file, '_sAvResult'), 'clean').toLowerCase();
        final analysis:String = string(Reflect.field(file, '_sAnalysisResult'), 'ok').toLowerCase();
        var problem:Null<String> = null;
        if (!INSTALLABLE.exists(ext -> lower.endsWith(ext))) problem = 'This file type cannot be installed here, use Open Page.';
        else if (antivirus != 'clean' && antivirus.length > 0) problem = 'GameBanana\'s virus scan flagged this file.';
        else if (analysis != 'ok' && analysis.length > 0)
          problem = string(Reflect.field(file, '_sAnalysisResultVerbose'), 'GameBanana could not check this file.');
        files.push({
          id: int(Reflect.field(file, '_idRow')),
          name: name,
          size: int(Reflect.field(file, '_nFilesize')),
          downloads: int(Reflect.field(file, '_nDownloadCount')),
          description: clean(string(Reflect.field(file, '_sDescription'))),
          downloadUrl: string(Reflect.field(file, '_sDownloadUrl')),
          installable: problem == null,
          dateAdded: float(Reflect.field(file, '_tsDateAdded')),
          archived: Reflect.field(file, '_bIsArchived') == true,
          problem: problem
        });
      }
    }
    final requirements:Array<String> = [];
    final rawRequirements:Dynamic = Reflect.field(data, '_aRequirements');
    if (Std.isOfType(rawRequirements, Array))
    {
      for (entry in (rawRequirements : Array<Dynamic>))
      {
        if (Std.isOfType(entry, Array) && (entry : Array<Dynamic>).length > 0) requirements.push(clean(Std.string((entry : Array<Dynamic>)[0])));
      }
    }
    final screenshots:Array<String> = [];
    final media:Dynamic = Reflect.field(data, '_aPreviewMedia');
    final images:Dynamic = media == null ? null : Reflect.field(media, '_aImages');
    if (Std.isOfType(images, Array))
    {
      for (image in (images : Array<Dynamic>))
      {
        final base:String = string(Reflect.field(image, '_sBaseUrl'));
        final file:String = string(Reflect.field(image, '_sFile530'), string(Reflect.field(image, '_sFile')));
        if (base.length > 0 && file.length > 0) screenshots.push('$base/$file');
      }
    }
    files.sort((a, b) -> a.archived != b.archived ? (a.archived ? 1 : -1) : (b.dateAdded > a.dateAdded ? 1 : (b.dateAdded < a.dateAdded ? -1 : 0)));
    var latestFile:Float = 0;
    for (file in files) if (!file.archived && file.dateAdded > latestFile) latestFile = file.dateAdded;

    final credits:Array<String> = [];
    final rawCredits:Dynamic = Reflect.field(data, '_aCredits');
    if (Std.isOfType(rawCredits, Array))
    {
      for (group in (rawCredits : Array<Dynamic>))
      {
        final authors:Dynamic = group == null ? null : Reflect.field(group, '_aAuthors');
        if (!Std.isOfType(authors, Array)) continue;
        final names:Array<String> = [];
        for (author in (authors : Array<Dynamic>))
        {
          final name:String = clean(string(Reflect.field(author, '_sName')));
          final role:String = clean(string(Reflect.field(author, '_sRole')));
          if (name.length > 0) names.push(role.length > 0 ? '$name ($role)' : name);
        }
        if (names.length == 0) continue;
        final title:String = clean(string(Reflect.field(group, '_sGroupName')));
        credits.push(title.length > 0 ? '$title: ${names.join(', ')}' : names.join(', '));
      }
    }

    final alternateSources:Array<String> = [];
    final rawSources:Dynamic = Reflect.field(data, '_aAlternateFileSources');
    if (Std.isOfType(rawSources, Array))
    {
      for (source in (rawSources : Array<Dynamic>))
      {
        final url:String = string(Reflect.field(source, 'url'), string(Reflect.field(source, '_sUrl')));
        if (url.startsWith('http')) alternateSources.push(url);
      }
    }

    final html:String = string(Reflect.field(data, '_sText'), string(Reflect.field(data, '_sDescription')));
    final videos:Array<String> = youtubeIds(html);
    final ratings:Dynamic = Reflect.field(data, '_aContentRatings');
    if (ratings != null && Reflect.fields(ratings).length > 0) mod.mature = true;

    return {
      mod: mod,
      description: htmlToText(html),
      downloads: int(Reflect.field(data, '_nDownloadCount')),
      files: files,
      screenshots: screenshots,
      requirements: requirements,
      version: clean(string(Reflect.field(data, '_sVersion'))),
      license: clean(string(Reflect.field(data, '_sLicense'))),
      credits: credits,
      updates: int(Reflect.field(data, '_nUpdatesCount')),
      alternateSources: alternateSources,
      videos: videos,
      latestFile: latestFile
    };
  }

  static function parseTags(value:Dynamic):Array<String>
  {
    final result:Array<String> = [];
    if (!Std.isOfType(value, Array)) return result;
    for (entry in (value : Array<Dynamic>))
    {
      var text:String = '';
      if (Std.isOfType(entry, String)) text = entry;
      else if (entry != null) text = string(Reflect.field(entry, '_sValue'), string(Reflect.field(entry, '_sTitle')));
      text = clean(text);
      if (text.length > 0 && !result.contains(text)) result.push(text);
    }
    return result;
  }

  static function firstImage(media:Dynamic, field:String):Null<String>
  {
    final images:Dynamic = media == null ? null : Reflect.field(media, '_aImages');
    if (!Std.isOfType(images, Array) || (images : Array<Dynamic>).length == 0) return null;
    final image:Dynamic = (images : Array<Dynamic>)[0];
    final base:String = string(Reflect.field(image, '_sBaseUrl'));
    final file:String = string(Reflect.field(image, field), string(Reflect.field(image, '_sFile')));
    if (base.length == 0 || file.length == 0) return null;
    return '$base/$file';
  }

  public static function youtubeIds(text:String):Array<String>
  {
    final ids:Array<String> = [];
    var rest:String = text;
    while (YOUTUBE_ID.match(rest))
    {
      final id:String = YOUTUBE_ID.matched(1);
      if (!ids.contains(id)) ids.push(id);
      rest = YOUTUBE_ID.matchedRight();
    }
    return ids;
  }

  public static function fetchJson(url:String, onSuccess:Dynamic->Void, onError:String->Void):Void
  {
    requestJson(url, onSuccess, onError, 1);
  }

  public static function htmlToText(html:String):String
  {
    var text:String = html;
    text = ~/<br\s*\/?>/gi.replace(text, '\n');
    text = ~/<\/(p|div|h[1-6]|li|ul|ol|blockquote)>/gi.replace(text, '\n');
    text = ~/<li[^>]*>/gi.replace(text, '- ');
    text = ~/<[^>]+>/g.replace(text, '');
    text = clean(text, true);
    text = ~/\n{3,}/g.replace(text, '\n\n');
    return text.trim();
  }

  static function clean(text:String, keepLines:Bool = false):String
  {
    var result:String = text.replace('&nbsp;', ' ')
      .replace('&amp;', '&')
      .replace('&lt;', '<')
      .replace('&gt;', '>')
      .replace('&quot;', '"')
      .replace('&#39;', "'")
      .replace('&#039;', "'");
    result = ~/&#([0-9]+);/g.map(result, rule -> String.fromCharCode(Std.parseInt(rule.matched(1)) ?? 32));
    if (!keepLines) result = ~/\s+/g.replace(result, ' ');
    return result.trim();
  }

  public static function formatSize(bytes:Float):String
  {
    if (bytes >= 1024 * 1024 * 1024) return '${Math.round(bytes / (1024 * 1024 * 1024) * 10) / 10} GB';
    if (bytes >= 1024 * 1024) return '${Math.round(bytes / (1024 * 1024) * 10) / 10} MB';
    if (bytes >= 1024) return '${Math.round(bytes / 1024)} KB';
    return '${Std.int(bytes)} B';
  }

  public static function formatCount(value:Int):String
  {
    if (value >= 1000000) return '${Math.round(value / 100000) / 10}M';
    if (value >= 1000) return '${Math.round(value / 100) / 10}K';
    return Std.string(value);
  }

  static function string(value:Dynamic, fallback:String = ''):String
  {
    return value == null ? fallback : Std.string(value);
  }

  static function int(value:Dynamic):Int
  {
    if (value == null) return 0;
    if (Std.isOfType(value, Int)) return value;
    final parsed:Null<Int> = Std.parseInt(Std.string(value));
    return parsed ?? 0;
  }

  static function float(value:Dynamic):Float
  {
    if (value == null) return 0;
    final parsed:Float = Std.parseFloat(Std.string(value));
    return Math.isNaN(parsed) ? 0 : parsed;
  }
}
