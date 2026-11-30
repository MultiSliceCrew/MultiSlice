package funkin.modding.archive;

#if cpp
import haxe.io.Bytes;
import haxe.io.BytesData;

@:keep
@:build(funkin.modding.archive.NativeIncludeMacro.include('../../../../native/unrar/Build.xml'))
@:cppFileCode('
extern "C"
{
  void *msrar_open(const char *path, int *error);
  int msrar_next(void *handle, char *name, int capacity, int *isDirectory, double *size);
  int msrar_read(void *handle, unsigned char **data, int *length);
  int msrar_skip(void *handle);
  void msrar_close(void *handle);
}

static int ms_rar_walk(::String path, ::Dynamic onEntry)
{
  int error = 0;
  void *handle = msrar_open(path.utf8_str(), &error);
  if (handle == NULL) return error == 0 ? 21 : error;
  char name[4096];
  int status = 0;
  while (true)
  {
    int isDirectory = 0;
    double size = 0;
    int next = msrar_next(handle, name, (int)sizeof(name), &isDirectory, &size);
    if (next == 10) break;
    if (next != 0)
    {
      status = next;
      break;
    }
    ::String entryName = ::String::create(name);
    if (isDirectory != 0)
    {
      msrar_skip(handle);
      continue;
    }
    bool wanted = onEntry(entryName, size, null());
    if (!wanted)
    {
      int skipped = msrar_skip(handle);
      if (skipped != 0)
      {
        status = skipped;
        break;
      }
      continue;
    }
    unsigned char *data = NULL;
    int length = 0;
    int read = msrar_read(handle, &data, &length);
    if (read != 0)
    {
      status = read;
      break;
    }
    ::Array< unsigned char > bytes = ::Array_obj< unsigned char >::__new(length, length);
    if (length > 0) memcpy(bytes->GetBase(), data, (size_t)length);
    if (onEntry(entryName, size, bytes) == false)
    {
      status = -1;
      break;
    }
  }
  msrar_close(handle);
  return status;
}
')
class RarNative
{
  public static function walk(path:String, onEntry:(name:String, size:Float, data:Null<BytesData>) -> Bool):Int
  {
    return untyped __cpp__('ms_rar_walk({0}, {1})', path, onEntry);
  }

  public static function describe(code:Int):String
  {
    return switch (code)
    {
      case 0: 'OK';
      case 11: 'out of memory';
      case 12: 'the archive is damaged';
      case 13: 'this is not a valid RAR archive';
      case 14: 'unknown RAR format';
      case 15: 'could not open the archive';
      case 22 | 24: 'the archive is protected with a password';
      case 25: 'the archive needs too much memory';
      case -1: 'cancelled';
      default: 'error $code';
    };
  }
}
#end
