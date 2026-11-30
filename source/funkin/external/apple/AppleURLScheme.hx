package funkin.external.apple;

#if ((ios || macos) && cpp)
import extension.macro.Events;

/**
 * Owns a custom URL scheme on macOS and delivers the links opened through it.
 * Links that arrive before `listen` is called are kept and delivered once it is.
 */
@:build(extension.macro.ObjC.build())
@:objc.import('<ApplicationServices/ApplicationServices.h>')
@:objc.framework('ApplicationServices')
@:objc.code('
#if !TARGET_OS_IPHONE
static BOOL funkin_url_listening = NO;
static NSMutableArray<NSString *> *funkin_url_pending = nil;

@interface FunkinURLSchemeListener : NSObject
+ (instancetype)shared;
- (void)handleGetURLEvent:(NSAppleEventDescriptor *)event withReplyEvent:(NSAppleEventDescriptor *)replyEvent;
@end

@implementation FunkinURLSchemeListener

+ (instancetype)shared
{
  static FunkinURLSchemeListener *instance = nil;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    instance = [[FunkinURLSchemeListener alloc] init];
  });
  return instance;
}

- (void)handleGetURLEvent:(NSAppleEventDescriptor *)event withReplyEvent:(NSAppleEventDescriptor *)replyEvent
{
  NSString *url = [[event paramDescriptorForKeyword:keyDirectObject] stringValue];
  if (url.length == 0) return;

  @synchronized ([FunkinURLSchemeListener class])
  {
    if (!funkin_url_listening)
    {
      if (funkin_url_pending == nil) funkin_url_pending = [NSMutableArray array];
      [funkin_url_pending addObject:url];
      return;
    }
  }

  em_emit_ns(@"funkin.url", url);
}

@end

static void funkin_url_install(void)
{
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    [[NSAppleEventManager sharedAppleEventManager] setEventHandler:[FunkinURLSchemeListener shared]
                                                       andSelector:@selector(handleGetURLEvent:withReplyEvent:)
                                                     forEventClass:kInternetEventClass
                                                        andEventID:kAEGetURL];
  });
}
#endif
')
@:unreflective
class AppleURLScheme
{
  static var listener:Null<String->Void> = null;

  /**
   * Starts delivering incoming links to `onURL`, starting with the ones that arrived early.
   */
  public static function listen(onURL:String->Void):Void
  {
    if (listener != null) Events.off('funkin.url', listener);
    listener = onURL;
    if (onURL != null) Events.on('funkin.url', onURL);
    nativeListen();
  }

  /**
   * Stops delivering links. New ones are kept until `listen` is called again.
   */
  public static function stop():Void
  {
    if (listener != null) Events.off('funkin.url', listener);
    listener = null;
    nativeStop();
  }

  @:objc.mac('funkin_url_install();')
  public static function installHandler():Void;

  @:objc.mac('
  NSString *bundle = [NSBundle mainBundle].bundleIdentifier;
  if (scheme.length == 0 || bundle == nil) return false;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
  OSStatus status = LSSetDefaultHandlerForURLScheme((__bridge CFStringRef)scheme, (__bridge CFStringRef)bundle);
#pragma clang diagnostic pop
  return status == noErr;
  ')
  public static function register(scheme:String):Bool;

  @:objc.mac('
  NSString *bundle = [NSBundle mainBundle].bundleIdentifier;
  if (scheme.length == 0 || bundle == nil) return false;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
  CFStringRef handler = LSCopyDefaultHandlerForURLScheme((__bridge CFStringRef)scheme);
#pragma clang diagnostic pop
  if (handler == NULL) return false;
  bool matches = [bundle caseInsensitiveCompare:(__bridge NSString *)handler] == NSOrderedSame;
  CFRelease(handler);
  return matches;
  ')
  public static function isRegistered(scheme:String):Bool;

  @:objc.mac('
  NSURL *probe = [NSURL URLWithString:[scheme stringByAppendingString:@"://"]];
  if (probe == nil) return @"";
  NSURL *app = [[NSWorkspace sharedWorkspace] URLForApplicationToOpenURL:probe];
  return app == nil ? @"" : app.path;
  ')
  public static function handlerPath(scheme:String):String;

  @:objc.mac('
  funkin_url_install();
  NSArray<NSString *> *pending = nil;
  @synchronized ([FunkinURLSchemeListener class])
  {
    funkin_url_listening = YES;
    pending = [funkin_url_pending copy];
    [funkin_url_pending removeAllObjects];
  }
  for (NSString *url in pending) em_emit_ns(@"funkin.url", url);
  ')
  static function nativeListen():Void;

  @:objc.mac('
  @synchronized ([FunkinURLSchemeListener class])
  {
    funkin_url_listening = NO;
  }
  ')
  static function nativeStop():Void;
}
#end
