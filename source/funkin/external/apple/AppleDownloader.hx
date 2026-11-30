package funkin.external.apple;

#if ((ios || macos) && cpp)
enum abstract AppleDownloadState(Int) from Int to Int
{
  var IDLE = 0;
  var RUNNING = 1;
  var FINISHED = 2;
  var FAILED = 3;
}

/**
 * Streams a file straight to disk with NSURLSession, checking every redirect against a list of trusted hosts.
 * The download keeps going for a while when the game goes to the background on iOS.
 */
@:build(extension.macro.ObjC.build())
@:objc.import('<CommonCrypto/CommonDigest.h>', '<mutex>', '<string>', '<cstdio>')
@:objc.code('
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"

static std::mutex funkin_dl_mutex;
static int funkin_dl_state = 0;
static long long funkin_dl_loaded = 0;
static long long funkin_dl_total = 0;
static double funkin_dl_started = 0;
static std::string funkin_dl_error;
static std::string funkin_dl_digest;
static unsigned int funkin_dl_generation = 0;
static NSURLSession *funkin_dl_session = nil;
#if TARGET_OS_IPHONE
static UIBackgroundTaskIdentifier funkin_dl_task = UIBackgroundTaskInvalid;
#endif

static void funkin_dl_end_background(void)
{
#if TARGET_OS_IPHONE
  dispatch_async(dispatch_get_main_queue(), ^{
    if (funkin_dl_task != UIBackgroundTaskInvalid)
    {
      [[UIApplication sharedApplication] endBackgroundTask:funkin_dl_task];
      funkin_dl_task = UIBackgroundTaskInvalid;
    }
  });
#endif
}

static void funkin_dl_begin_background(void)
{
#if TARGET_OS_IPHONE
  dispatch_async(dispatch_get_main_queue(), ^{
    if (funkin_dl_task != UIBackgroundTaskInvalid) return;
    funkin_dl_task = [[UIApplication sharedApplication] beginBackgroundTaskWithName:@"ModDownload" expirationHandler:^{
      [[UIApplication sharedApplication] endBackgroundTask:funkin_dl_task];
      funkin_dl_task = UIBackgroundTaskInvalid;
    }];
  });
#endif
}

@interface FunkinDownloadDelegate : NSObject <NSURLSessionDataDelegate>
{
  @public
  unsigned int generation;
  FILE *file;
  std::string destination;
  CC_MD5_CTX md5;
  NSArray<NSString *> *allowedDomains;
}
@end

@implementation FunkinDownloadDelegate

- (void)dealloc
{
  if (file != NULL) fclose(file);
}

- (BOOL)isAllowed:(NSURL *)url
{
  if (url == nil || url.host == nil) return NO;
  if ([url.scheme caseInsensitiveCompare:@"https"] != NSOrderedSame) return NO;
  NSString *host = url.host.lowercaseString;
  for (NSString *domain in allowedDomains)
  {
    if ([host isEqualToString:domain] || [host hasSuffix:[@"." stringByAppendingString:domain]]) return YES;
  }
  return NO;
}

- (void)failLocked:(NSString *)reason
{
  if (generation != funkin_dl_generation || funkin_dl_state != 1 || !funkin_dl_error.empty()) return;
  funkin_dl_error = reason.UTF8String ?: "The download failed.";
}

- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task willPerformHTTPRedirection:(NSHTTPURLResponse *)response newRequest:(NSURLRequest *)request completionHandler:(void (^)(NSURLRequest *))completionHandler
{
  if ([self isAllowed:request.URL])
  {
    completionHandler(request);
    return;
  }
  {
    std::lock_guard<std::mutex> lock(funkin_dl_mutex);
    [self failLocked:@"That download redirected somewhere we don\'t trust."];
  }
  completionHandler(nil);
  [task cancel];
}

- (void)URLSession:(NSURLSession *)session dataTask:(NSURLSessionDataTask *)dataTask didReceiveResponse:(NSURLResponse *)response completionHandler:(void (^)(NSURLSessionResponseDisposition))completionHandler
{
  NSInteger status = [response isKindOfClass:[NSHTTPURLResponse class]] ? ((NSHTTPURLResponse *)response).statusCode : 0;
  std::lock_guard<std::mutex> lock(funkin_dl_mutex);

  if (generation != funkin_dl_generation)
  {
    completionHandler(NSURLSessionResponseCancel);
    return;
  }

  if (status < 200 || status >= 300)
  {
    [self failLocked:[NSString stringWithFormat:@"The server refused the download (HTTP %ld).", (long)status]];
    completionHandler(NSURLSessionResponseCancel);
    return;
  }

  file = fopen(destination.c_str(), "wb");
  if (file == NULL)
  {
    [self failLocked:@"Could not write the download to the mods folder."];
    completionHandler(NSURLSessionResponseCancel);
    return;
  }

  CC_MD5_Init(&md5);
  funkin_dl_loaded = 0;
  if (response.expectedContentLength > 0) funkin_dl_total = response.expectedContentLength;
  completionHandler(NSURLSessionResponseAllow);
}

- (void)URLSession:(NSURLSession *)session dataTask:(NSURLSessionDataTask *)dataTask didReceiveData:(NSData *)data
{
  std::lock_guard<std::mutex> lock(funkin_dl_mutex);
  if (generation != funkin_dl_generation || file == NULL || !funkin_dl_error.empty()) return;

  __block bool failed = false;
  FILE *target = file;
  CC_MD5_CTX *context = &md5;
  [data enumerateByteRangesUsingBlock:^(const void *bytes, NSRange range, BOOL *stop) {
    if (fwrite(bytes, 1, range.length, target) != range.length)
    {
      failed = true;
      *stop = YES;
      return;
    }
    CC_MD5_Update(context, bytes, (CC_LONG)range.length);
    funkin_dl_loaded += range.length;
  }];

  if (failed)
  {
    [self failLocked:@"Could not write the download to the mods folder, the device may be out of space."];
    [dataTask cancel];
  }
}

- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(NSError *)error
{
  bool closeFailed = false;
  if (file != NULL)
  {
    closeFailed = fclose(file) != 0;
    file = NULL;
  }

  {
    std::lock_guard<std::mutex> lock(funkin_dl_mutex);
    if (session == funkin_dl_session) funkin_dl_session = nil;

    if (generation == funkin_dl_generation && funkin_dl_state == 1)
    {
      if (funkin_dl_error.empty() && error != nil) [self failLocked:[@"The download failed. " stringByAppendingString:error.localizedDescription]];
      if (funkin_dl_error.empty() && closeFailed) [self failLocked:@"Could not finish writing the download, the device may be out of space."];
      if (funkin_dl_error.empty() && funkin_dl_loaded == 0) [self failLocked:@"The download came back empty."];

      if (funkin_dl_error.empty())
      {
        unsigned char digest[CC_MD5_DIGEST_LENGTH];
        CC_MD5_Final(digest, &md5);
        char hex[CC_MD5_DIGEST_LENGTH * 2 + 1];
        for (int i = 0; i < CC_MD5_DIGEST_LENGTH; i++) snprintf(hex + i * 2, 3, "%02x", digest[i]);
        funkin_dl_digest = hex;
        funkin_dl_state = 2;
        em_emit_ns(@"funkin.download", @"finished");
      }
      else
      {
        funkin_dl_state = 3;
        em_emit_ns(@"funkin.download", @"failed");
      }
    }
  }

  funkin_dl_end_background();
  [session finishTasksAndInvalidate];
}

@end

static NSString *funkin_dl_string(const std::string &value)
{
  return [NSString stringWithUTF8String:value.c_str()] ?: @"";
}

#pragma clang diagnostic pop
')
@:unreflective
class AppleDownloader
{
  public static var state(get, never):AppleDownloadState;

  /**
   * Starts streaming `url` into `destination`, replacing the file.
   * @param allowedDomains Hosts that the download and every redirect may point at.
   * @param timeout How long the connection can go without receiving anything, in seconds.
   * @return Whether the download was started.
   */
  public static function start(url:String, destination:String, userAgent:String, allowedDomains:Array<String>, timeout:Float):Bool
  {
    return nativeStart(url ?? '', destination ?? '', userAgent ?? '', (allowedDomains ?? []).join(','), timeout);
  }

  /**
   * How fast the download is going, in bytes per second.
   */
  public static function speed():Float
  {
    final elapsed:Float = elapsedSeconds();
    return elapsed <= 0 ? 0 : bytesLoaded() / elapsed;
  }

  /**
   * Roughly how many seconds are left, or -1 when the size is unknown.
   */
  public static function secondsLeft():Float
  {
    final total:Float = bytesTotal();
    final rate:Float = speed();
    if (total <= 0 || rate <= 0) return -1;
    return Math.max(0, (total - bytesLoaded()) / rate);
  }

  @:objc('
  if (url.length == 0 || destination.length == 0) return false;
  NSURL *requestURL = [NSURL URLWithString:url];
  if (requestURL == nil) return false;

  FunkinDownloadDelegate *delegate = [[FunkinDownloadDelegate alloc] init];
  delegate->file = NULL;
  delegate->destination = destination.UTF8String;

  NSMutableArray<NSString *> *domains = [NSMutableArray array];
  for (NSString *domain in [allowedDomains componentsSeparatedByString:@","])
  {
    NSString *trimmed = [domain stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]].lowercaseString;
    if (trimmed.length > 0) [domains addObject:trimmed];
  }
  delegate->allowedDomains = [domains copy];
  if (![delegate isAllowed:requestURL]) return false;

  NSURLSessionConfiguration *config = [NSURLSessionConfiguration ephemeralSessionConfiguration];
  config.timeoutIntervalForRequest = timeout > 0 ? timeout : 60;
  config.waitsForConnectivity = YES;
  config.timeoutIntervalForResource = 60 * 60;
  if (userAgent.length > 0) config.HTTPAdditionalHeaders = @{@"User-Agent": userAgent};

  NSOperationQueue *queue = [[NSOperationQueue alloc] init];
  queue.maxConcurrentOperationCount = 1;
  NSURLSession *session = [NSURLSession sessionWithConfiguration:config delegate:delegate delegateQueue:queue];
  NSURLSession *previous = nil;

  {
    std::lock_guard<std::mutex> lock(funkin_dl_mutex);
    if (funkin_dl_state == 1)
    {
      [session invalidateAndCancel];
      return false;
    }
    funkin_dl_generation++;
    delegate->generation = funkin_dl_generation;
    funkin_dl_state = 1;
    funkin_dl_loaded = 0;
    funkin_dl_total = 0;
    funkin_dl_started = [NSDate timeIntervalSinceReferenceDate];
    funkin_dl_error.clear();
    funkin_dl_digest.clear();
    previous = funkin_dl_session;
    funkin_dl_session = session;
  }

  if (previous != nil) [previous invalidateAndCancel];
  funkin_dl_begin_background();
  [[session dataTaskWithURL:requestURL] resume];
  return true;
  ')
  static function nativeStart(url:String, destination:String, userAgent:String, allowedDomains:String, timeout:Float):Bool;

  @:objc('
  NSURLSession *session = nil;
  {
    std::lock_guard<std::mutex> lock(funkin_dl_mutex);
    funkin_dl_generation++;
    funkin_dl_state = 0;
    funkin_dl_loaded = 0;
    funkin_dl_total = 0;
    funkin_dl_error.clear();
    funkin_dl_digest.clear();
    session = funkin_dl_session;
    funkin_dl_session = nil;
  }
  if (session != nil) [session invalidateAndCancel];
  funkin_dl_end_background();
  ')
  public static function cancel():Void;

  @:objc('
  std::lock_guard<std::mutex> lock(funkin_dl_mutex);
  return funkin_dl_state;
  ')
  static function nativeState():Int;

  @:objc('
  std::lock_guard<std::mutex> lock(funkin_dl_mutex);
  return (double)funkin_dl_loaded;
  ')
  public static function bytesLoaded():Float;

  @:objc('
  std::lock_guard<std::mutex> lock(funkin_dl_mutex);
  return (double)funkin_dl_total;
  ')
  public static function bytesTotal():Float;

  @:objc('
  std::lock_guard<std::mutex> lock(funkin_dl_mutex);
  if (funkin_dl_state != 1 || funkin_dl_started <= 0) return 0;
  return [NSDate timeIntervalSinceReferenceDate] - funkin_dl_started;
  ')
  public static function elapsedSeconds():Float;

  @:objc('
  std::lock_guard<std::mutex> lock(funkin_dl_mutex);
  return funkin_dl_string(funkin_dl_error);
  ')
  public static function error():String;

  @:objc('
  std::lock_guard<std::mutex> lock(funkin_dl_mutex);
  return funkin_dl_string(funkin_dl_digest);
  ')
  public static function digest():String;

  static function get_state():AppleDownloadState
  {
    return nativeState();
  }
}
#end
