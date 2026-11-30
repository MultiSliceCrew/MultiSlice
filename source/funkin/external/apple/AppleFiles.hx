package funkin.external.apple;

#if ((ios || macos) && cpp)
import extension.macro.Events;

typedef AppleFileCopyResult =
{
  var success:Bool;
  var code:String;
  var path:String;
  var error:String;
}

/**
 * Copies files that the system handed to the game (Files app, AirDrop, share sheet) into the cache.
 */
@:build(extension.macro.ObjC.build())
@:objc.code('
static NSString *funkin_files_json(BOOL success, NSString *code, NSString *path, NSString *error)
{
  NSDictionary *result = @{@"success": @(success), @"code": code ?: @"", @"path": path ?: @"", @"error": error ?: @""};
  NSData *data = [NSJSONSerialization dataWithJSONObject:result options:0 error:nil];
  return data == nil ? @"{}" : [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
}

static NSURL *funkin_files_url(NSString *value)
{
  if (value.length == 0) return nil;
  NSURL *url = [NSURL URLWithString:value];
  if (url == nil || !url.isFileURL) url = [NSURL fileURLWithPath:value];
  return url.isFileURL ? url : nil;
}
')
@:unreflective
class AppleFiles
{
  /**
   * Copies a file into `Caches/<folder>` on a background thread.
   * @param url A file URL or a plain path.
   * @param folder The folder inside the cache to copy into.
   * @param onResult Called on the game thread once the copy is done or failed.
   */
  public static function copyIntoCache(url:String, folder:String, onResult:AppleFileCopyResult->Void):Void
  {
    nativeCopy(url ?? '', folder ?? '', function(payload:String):Void
    {
      final parsed:Dynamic = Events.parse(payload);
      onResult({
        success: parsed?.success == true,
        code: parsed?.code ?? 'FILE_UNKNOWN',
        path: parsed?.path ?? '',
        error: parsed?.error ?? ''
      });
    });
  }

  @:objc('
  void (^finish)(BOOL, NSString *, NSString *, NSString *) = ^(BOOL success, NSString *code, NSString *path, NSString *error) {
    onResult(funkin_files_json(success, code, path, error));
  };

  NSURL *fileURL = funkin_files_url(url);

  if (fileURL == nil)
  {
    finish(NO, @"FILE_URL_INVALID", @"", [NSString stringWithFormat:@"\'%@\' is not a file.", url ?: @""]);
    return;
  }

  dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
    BOOL accessed = [fileURL startAccessingSecurityScopedResource];
    NSFileManager *manager = [NSFileManager defaultManager];
    NSString *caches = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES).firstObject ?: NSTemporaryDirectory();
    NSString *target = folder.length > 0 ? [caches stringByAppendingPathComponent:folder] : caches;
    NSError *error = nil;

    if (![manager createDirectoryAtPath:target withIntermediateDirectories:YES attributes:nil error:&error])
    {
      if (accessed) [fileURL stopAccessingSecurityScopedResource];
      finish(NO, @"FILE_DIR_CREATE_ERR", @"", error.localizedDescription);
      return;
    }

    NSString *destination = [target stringByAppendingPathComponent:fileURL.lastPathComponent];
    [manager removeItemAtPath:destination error:nil];

    __block NSError *copyError = nil;
    __block BOOL copied = NO;
    NSFileCoordinator *coordinator = [[NSFileCoordinator alloc] initWithFilePresenter:nil];
    NSError *coordinateError = nil;
    [coordinator coordinateReadingItemAtURL:fileURL options:NSFileCoordinatorReadingWithoutChanges error:&coordinateError byAccessor:^(NSURL *readURL) {
      copied = [manager copyItemAtURL:readURL toURL:[NSURL fileURLWithPath:destination] error:&copyError];
    }];

    if (accessed) [fileURL stopAccessingSecurityScopedResource];

    if (!copied)
    {
      NSError *reason = copyError ?: coordinateError;
      finish(NO, accessed ? @"FILE_COPY_ERR" : @"FILE_ACCESS_ERR", @"", reason.localizedDescription ?: @"The file could not be copied.");
      return;
    }

    [[NSURL fileURLWithPath:destination] setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:nil];
    finish(YES, @"FILE_COPIED", destination, @"");
  });
  ')
  static function nativeCopy(url:String, folder:String, onResult:String->Void):Void;
}
#end
