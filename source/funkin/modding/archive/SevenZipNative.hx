package funkin.modding.archive;

#if cpp
import haxe.io.BytesData;

@:keep
@:build(funkin.modding.archive.NativeIncludeMacro.include('../../../../native/sevenzip/Build.xml'))
@:cppFileCode('
extern "C"
{
  void *ms7z_open(const char *path, double maxBlock, int *error);
  int ms7z_next(void *handle, char *name, int capacity, int *isDirectory, double *size);
  int ms7z_read(void *handle, unsigned char **data, double *length);
  void ms7z_close(void *handle);
}

static int ms_7z_walk(::String path, double maxBlock, ::Dynamic onEntry)
{
  int error = 0;
  void *handle = ms7z_open(path.utf8_str(), maxBlock, &error);
  if (handle == NULL) return error == 0 ? 200 : error;
  char name[4096];
  int status = 0;
  while (true)
  {
    int isDirectory = 0;
    double size = 0;
    int next = ms7z_next(handle, name, (int)sizeof(name), &isDirectory, &size);
    if (next == -2) break;
    if (next != 0)
    {
      status = next;
      break;
    }
    if (isDirectory != 0) continue;
    ::String entryName = ::String::create(name);
    if (!onEntry(entryName, size, null())) continue;
    unsigned char *data = NULL;
    double length = 0;
    int read = ms7z_read(handle, &data, &length);
    if (read != 0)
    {
      status = read;
      break;
    }
    int count = (int)length;
    ::Array< unsigned char > bytes = ::Array_obj< unsigned char >::__new(count, count);
    if (count > 0 && data != NULL) memcpy(bytes->GetBase(), data, (size_t)count);
    if (onEntry(entryName, size, bytes) == false)
    {
      status = -1;
      break;
    }
  }
  ms7z_close(handle);
  return status;
}
')
class SevenZipNative
{
  public static var maxBlockBytes:Float = #if mobile 768 * 1024 * 1024 #else 0 #end;

  public static function walk(path:String, onEntry:(name:String, size:Float, data:Null<BytesData>) -> Bool):Int
  {
    final limit:Float = maxBlockBytes;
    return untyped __cpp__('ms_7z_walk({0}, {1}, {2})', path, limit, onEntry);
  }

  public static function describe(code:Int):String
  {
    return switch (code)
    {
      case 0: 'OK';
      case 1: 'the archive is damaged';
      case 2: 'out of memory';
      case 3: 'a file in the archive failed its checksum';
      case 4: 'the archive uses a compression method that is not supported (or it has a password)';
      case 6 | 8: 'the archive is incomplete or could not be read';
      case 16 | 17: 'this is not a valid 7z archive';
      case 200: 'could not open the archive';
      case 201: 'part of the archive is too big to unpack on this device';
      case -1: 'cancelled';
      default: 'error $code';
    };
  }
}
#end
