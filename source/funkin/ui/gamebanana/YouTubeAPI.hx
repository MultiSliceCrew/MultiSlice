package funkin.ui.gamebanana;

using StringTools;

typedef YouTubeVideo =
{
  id:String,
  title:String,
  channel:String,
  thumbnail:String,
  url:String,
  fromMod:Bool
}

@:build(funkin.util.macro.EnvironmentMacro.build())
class YouTubeAPI
{
  static final SEARCH_URL:String = 'https://www.googleapis.com/youtube/v3/search';

  static final OEMBED_URL:String = 'https://www.youtube.com/oembed';

  public static final MAX_RESULTS:Int = 8;

  @:envField
  static final YOUTUBE_API_KEY:Null<String>;

  public static var hasKey(get, never):Bool;

  static function get_hasKey():Bool
  {
    final key:Null<String> = YOUTUBE_API_KEY;
    return key != null && key.length > 10 && !key.contains(' ');
  }

  public static function watchUrl(id:String):String
  {
    return 'https://www.youtube.com/watch?v=$id';
  }

  public static function thumbnailUrl(id:String):String
  {
    return 'https://i.ytimg.com/vi/$id/hqdefault.jpg';
  }

  public static function searchPageUrl(query:String):String
  {
    return 'https://www.youtube.com/results?search_query=${StringTools.urlEncode(query)}';
  }

  public static function modQuery(modName:String):String
  {
    final name:String = ~/\s+/g.replace(~/[\[\]\(\)\{\}"|]/g.replace(modName, ' '), ' ').trim();
    return '$name fnf mod';
  }

  public static function describe(id:String, fromMod:Bool, onReady:YouTubeVideo->Void):Void
  {
    final video:YouTubeVideo = {
      id: id,
      title: 'YouTube video',
      channel: '',
      thumbnail: thumbnailUrl(id),
      url: watchUrl(id),
      fromMod: fromMod
    };
    final url:String = '$OEMBED_URL?format=json&url=${StringTools.urlEncode(watchUrl(id))}';
    GameBananaAPI.fetchJson(url, data ->
    {
      if (data != null)
      {
        video.title = Std.string(Reflect.field(data, 'title') ?? video.title);
        video.channel = Std.string(Reflect.field(data, 'author_name') ?? '');
      }
      onReady(video);
    }, _ -> onReady(video));
  }

  public static function search(query:String, onSuccess:Array<YouTubeVideo>->Void, onError:String->Void):Void
  {
    if (!hasKey)
    {
      onError('No YouTube API key in this build.');
      return;
    }
    final url:String = '$SEARCH_URL?part=snippet&type=video&safeSearch=moderate&videoEmbeddable=true&maxResults=$MAX_RESULTS'
      + '&q=${StringTools.urlEncode(query)}&key=${YOUTUBE_API_KEY}';
    GameBananaAPI.fetchJson(url, data ->
    {
      final error:Dynamic = data == null ? null : Reflect.field(data, 'error');
      if (error != null)
      {
        onError(Std.string(Reflect.field(error, 'message') ?? 'YouTube returned an error.'));
        return;
      }
      final items:Dynamic = data == null ? null : Reflect.field(data, 'items');
      final videos:Array<YouTubeVideo> = [];
      if (Std.isOfType(items, Array))
      {
        for (item in (items : Array<Dynamic>))
        {
          final idData:Dynamic = Reflect.field(item, 'id');
          final snippet:Dynamic = Reflect.field(item, 'snippet');
          final id:Null<String> = idData == null ? null : Reflect.field(idData, 'videoId');
          if (id == null || snippet == null) continue;
          final thumbs:Dynamic = Reflect.field(snippet, 'thumbnails');
          final high:Dynamic = thumbs == null ? null : (Reflect.field(thumbs, 'high') ?? Reflect.field(thumbs, 'medium'));
          videos.push({
            id: id,
            title: unescape(Std.string(Reflect.field(snippet, 'title') ?? '')),
            channel: unescape(Std.string(Reflect.field(snippet, 'channelTitle') ?? '')),
            thumbnail: high != null ? Std.string(Reflect.field(high, 'url')) : thumbnailUrl(id),
            url: watchUrl(id),
            fromMod: false
          });
        }
      }
      onSuccess(videos);
    }, onError);
  }

  public static function videosForMod(modName:String, embedded:Array<String>, onReady:Array<YouTubeVideo>->Void):Void
  {
    final result:Array<YouTubeVideo> = [];
    final ids:Array<String> = embedded.slice(0, MAX_RESULTS);
    var remaining:Int = ids.length + 1;
    final done = () ->
    {
      remaining--;
      if (remaining > 0) return;
      final ordered:Array<YouTubeVideo> = [for (id in ids) for (video in result) if (video.fromMod && video.id == id) video];
      for (video in result) if (!video.fromMod && !ordered.exists(other -> other.id == video.id)) ordered.push(video);
      onReady(ordered);
    };
    for (id in ids) describe(id, true, video ->
    {
      result.push(video);
      done();
    });
    if (hasKey) search(modQuery(modName), videos ->
    {
      for (video in videos) result.push(video);
      done();
    }, _ -> done());
    else
      done();
  }

  static function unescape(text:String):String
  {
    return text.replace('&amp;', '&').replace('&quot;', '"').replace('&#39;', "'").replace('&lt;', '<').replace('&gt;', '>');
  }
}
