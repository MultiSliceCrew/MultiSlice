package funkin.graphics;

import haxe.io.Bytes;
import lime.graphics.Image;
import lime.graphics.ImageBuffer;
import lime.utils.UInt8Array;

/**
 * Decodes ASTC textures on the CPU, for mods made for mobile builds that ship only `.astc` files,
 * on GPUs that cannot read ASTC (most desktop GPUs).
 */
#if cpp
@:keep
@:build(funkin.modding.archive.NativeIncludeMacro.include('../../../native/astc/Build.xml'))
@:cppFileCode('
extern "C"
{
  int msastc_info(const unsigned char *file, int length, int *width, int *height, int *blockWidth, int *blockHeight);
  int msastc_decode(const unsigned char *file, int length, unsigned char *out);
}

static ::Array<int> ms_astc_info(::Array<unsigned char> data, int length)
{
  int width = 0, height = 0, blockWidth = 0, blockHeight = 0;
  int status = msastc_info((const unsigned char *)data->getBase(), length, &width, &height, &blockWidth, &blockHeight);
  ::Array<int> result = ::Array_obj<int>::__new(5, 5);
  result[0] = status;
  result[1] = width;
  result[2] = height;
  result[3] = blockWidth;
  result[4] = blockHeight;
  return result;
}

static int ms_astc_decode(::Array<unsigned char> data, int length, ::Array<unsigned char> out)
{
  return msastc_decode((const unsigned char *)data->getBase(), length, (unsigned char *)out->getBase());
}
')
#end
class AstcDecoder
{
  /**
   * Whether the bytes start with the ASTC file magic.
   */
  public static function isAstc(bytes:Null<Bytes>):Bool
  {
    return bytes != null && bytes.length >= 16 && bytes.get(0) == 0x13 && bytes.get(1) == 0xAB && bytes.get(2) == 0xA1 && bytes.get(3) == 0x5C;
  }

  /**
   * Decodes an `.astc` file into a Lime image, or returns null when it is not a 2D LDR ASTC file.
   */
  public static function decode(bytes:Null<Bytes>):Null<Image>
  {
    #if cpp
    if (!isAstc(bytes)) return null;
    final info:Array<Int> = untyped __cpp__('ms_astc_info({0}, {1})', bytes.getData(), bytes.length);
    if (info[0] != 0) return null;
    final width:Int = info[1];
    final height:Int = info[2];
    final pixels:Bytes = Bytes.alloc(width * height * 4);
    final status:Int = untyped __cpp__('ms_astc_decode({0}, {1}, {2})', bytes.getData(), bytes.length, pixels.getData());
    if (status != 0) return null;
    final buffer:ImageBuffer = new ImageBuffer(UInt8Array.fromBytes(pixels), width, height);
    return new Image(buffer, 0, 0, width, height);
    #else
    return null;
    #end
  }
}
