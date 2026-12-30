package funkin.api.discord;

#if FEATURE_DISCORD_RPC
import hxdiscord_rpc.DiscordEvents;

@:build(funkin.util.macro.EnvironmentMacro.build())
class DiscordClient
{
  public static final DEFAULT_CLIENT_ID:String = '1577022886256975993';

  public static final ICON_URL:String = 'https://raw.githubusercontent.com/MultiSliceCrew/MultiSlice/dev/icons/desktop/icon256.png';

  public static final PROJECT_URL:String = 'https://github.com/MultiSliceCrew/MultiSlice';

  static final UPDATE_INTERVAL:Float = 0.5;

  static final UPDATE_LIMIT:Float = 2;

  @:envField
  static final DISCORD_CLIENT_ID:Null<String>;

  public static var instance(get, never):DiscordClient;

  static var _instance:Null<DiscordClient> = null;

  static function get_instance():DiscordClient
  {
    if (_instance == null) _instance = new DiscordClient();
    return _instance;
  }

  public static var presenceParamsCache:Null<DiscordClientPresenceParams>;

  public final onStatus:flixel.util.FlxSignal.FlxTypedSignal<String->Void> = new flixel.util.FlxSignal.FlxTypedSignal<String->Void>();

  public var userName(default, null):Null<String> = null;

  public var needsSignIn(default, null):Bool = false;

  public var active(default, null):Bool = false;

  public var socialSdk(get, never):Bool;

  public var signedIn(get, never):Bool;

  var timer:Float = 0;

  function new() {}

  static function clientId():String
  {
    final engineValue:String = StringTools.trim(funkin.engine.EngineConfig.discordClientId);
    if (engineValue.length > 0 && !engineValue.contains(' ')) return engineValue;
    final value:Null<String> = DISCORD_CLIENT_ID;
    if (value == null || value.length == 0 || value.contains(' ')) return DEFAULT_CLIENT_ID;
    return value;
  }

  public function init():Void
  {
    if (active) return;
    DiscordEvents.minUpdateInterval = UPDATE_LIMIT;
    if (!DiscordEvents.init(clientId())) return;
    active = true;
    timer = 0;
    if (!FlxG.signals.postUpdate.has(poll)) FlxG.signals.postUpdate.add(poll);
    if (presenceParamsCache != null) setPresence(presenceParamsCache);
  }

  public function shutdown():Void
  {
    if (!active) return;
    active = false;
    userName = null;
    FlxG.signals.postUpdate.remove(poll);
    DiscordEvents.clearPresence();
    DiscordEvents.shutdown();
  }

  public function signIn():Void
  {
    if (!active) init();
    needsSignIn = false;
    DiscordEvents.authorize();
  }

  public function signOut():Void
  {
    DiscordEvents.signOut();
    userName = null;
    needsSignIn = socialSdk;
    onStatus.dispatch('signedOut');
  }

  function get_socialSdk():Bool
  {
    return DiscordEvents.socialSdk;
  }

  function get_signedIn():Bool
  {
    return DiscordEvents.authorized && userName != null;
  }

  function poll():Void
  {
    timer -= FlxG.elapsed;
    if (timer > 0) return;
    timer = UPDATE_INTERVAL;
    DiscordEvents.update();
    DiscordEvents.pollAll(handleEvent);
  }

  function handleEvent(event:DiscordEvent):Void
  {
    switch (event)
    {
      case Ready(user):
        userName = user.globalName != null && user.globalName.length > 0 ? user.globalName : user.username;
        needsSignIn = false;
        if (presenceParamsCache != null) setPresence(presenceParamsCache);
        onStatus.dispatch('ready');
      case Disconnected(_, _):
        userName = null;
        onStatus.dispatch('disconnected');
      case Errored(_, message):
        onStatus.dispatch('error:$message');
      case AuthorizationRequired:
        needsSignIn = true;
        onStatus.dispatch('signIn');
      default:
    }
  }

  public function setPresence(params:DiscordClientPresenceParams):Void
  {
    presenceParamsCache = params;
    if (!active) return;

    final presence:DiscordPresence = new DiscordPresence();
    presence.type = hxdiscord_rpc.DiscordActivityKind.Playing;
    presence.state = params.state;
    presence.details = params.details;
    presence.statusDisplayType = hxdiscord_rpc.DiscordStatusText.Details;
    presence.setLargeImage(imageFor(params.largeImageKey) ?? ICON_URL, 'MultiSlice ${Constants.VERSION}', PROJECT_URL);
    final small:Null<String> = imageFor(params.smallImageKey);
    if (small != null) presence.setSmallImage(small, params.smallImageText);
    applyTimestamps(presence, params);
    if (params.partyId != null && params.partyMax != null && params.partyMax > 0)
    {
      presence.setParty(params.partyId, params.partySize ?? 1, params.partyMax);
    }
    presence.setButton(0, 'Get MultiSlice', PROJECT_URL);
    DiscordEvents.updatePresence(presence);
  }

  function applyTimestamps(presence:DiscordPresence, params:DiscordClientPresenceParams):Void
  {
    if (params.timeRemaining != null && params.timeRemaining > 0)
    {
      presence.countdown(params.timeRemaining / 1000);
      return;
    }
    final game:Null<funkin.play.PlayState> = funkin.play.PlayState.instance;
    final music = FlxG.sound.music;
    if (game != null && !@:privateAccess game.isGamePaused && music != null && music.playing && music.length > 0)
    {
      presence.progress(Math.max(0, funkin.Conductor.instance.songPosition) / 1000, music.length / 1000);
      return;
    }
    if (params.showElapsed == true) presence.startNow();
  }

  static function imageFor(key:Null<String>):Null<String>
  {
    return hxdiscord_rpc.DiscordAssets.resolve(key);
  }

  public var status(get, never):String;

  function get_status():String
  {
    return DiscordEvents.status;
  }

  public var lastError(get, never):Null<String>;

  function get_lastError():Null<String>
  {
    return DiscordEvents.lastError;
  }
}

typedef DiscordClientPresenceParams =
{
  var state:String;
  var details:Null<String>;
  var ?largeImageKey:String;
  var ?smallImageKey:String;
  var ?smallImageText:String;
  var ?timeRemaining:Float;
  var ?showElapsed:Bool;
  var ?partyId:String;
  var ?partySize:Int;
  var ?partyMax:Int;
}

class DiscordClientSandboxed
{
  public static function setPresence(params:DiscordClientPresenceParams):Void
  {
    DiscordClient.instance.setPresence(params);
  }

  public static function shutdown():Void
  {
    DiscordClient.instance.shutdown();
  }
}
#else
class DiscordClientSandboxed
{
  public static function setPresence(params:Dynamic):Void {}

  public static function shutdown():Void {}
}
#end
