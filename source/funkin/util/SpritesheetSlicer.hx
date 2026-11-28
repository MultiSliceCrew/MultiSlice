package funkin.util;

import openfl.display.BitmapData;
import openfl.geom.Rectangle;

class SpritesheetSlicer
{
  static inline final MAX_DEPTH:Int = 12;

  public static function detectFrames(bitmap:BitmapData, alphaThreshold:Int = 8, minArea:Int = 16):Array<Rectangle>
  {
    final result:Array<Rectangle> = [];
    final image:Null<lime.graphics.Image> = bitmap.image;
    if (image == null || image.buffer == null || image.buffer.data == null) return result;

    final buffer = image.buffer;
    final data:lime.utils.UInt8Array = buffer.data;
    final width:Int = buffer.width;
    final height:Int = buffer.height;
    final stride:Int = buffer.stride;
    final alphaOffset:Int = buffer.format == ARGB32 ? 0 : 3;

    final rowHas = function(y:Int, x0:Int, x1:Int):Bool
    {
      var index:Int = y * stride + x0 * 4 + alphaOffset;
      final end:Int = y * stride + x1 * 4 + alphaOffset;
      while (index <= end)
      {
        if (data[index] > alphaThreshold) return true;
        index += 4;
      }
      return false;
    };

    final colHas = function(x:Int, y0:Int, y1:Int):Bool
    {
      var index:Int = y0 * stride + x * 4 + alphaOffset;
      final end:Int = y1 * stride + x * 4 + alphaOffset;
      while (index <= end)
      {
        if (data[index] > alphaThreshold) return true;
        index += stride;
      }
      return false;
    };

    final runs = function(from:Int, to:Int, has:Int->Bool):Array<Array<Int>>
    {
      final list:Array<Array<Int>> = [];
      var start:Int = -1;
      for (i in from...to + 1)
      {
        if (has(i))
        {
          if (start < 0) start = i;
        }
        else if (start >= 0)
        {
          list.push([start, i - 1]);
          start = -1;
        }
      }
      if (start >= 0) list.push([start, to]);
      return list;
    };

    var cut:(Int, Int, Int, Int, Int) -> Void = null;
    cut = function(x0:Int, y0:Int, x1:Int, y1:Int, depth:Int):Void
    {
      final rows:Array<Array<Int>> = runs(y0, y1, y -> rowHas(y, x0, x1));
      if (rows.length == 0) return;
      if (rows.length > 1 && depth < MAX_DEPTH)
      {
        for (row in rows) cut(x0, row[0], x1, row[1], depth + 1);
        return;
      }
      final top:Int = rows[0][0];
      final bottom:Int = rows[0][1];
      final cols:Array<Array<Int>> = runs(x0, x1, x -> colHas(x, top, bottom));
      if (cols.length == 0) return;
      if (cols.length > 1 && depth < MAX_DEPTH)
      {
        for (col in cols) cut(col[0], top, col[1], bottom, depth + 1);
        return;
      }
      final left:Int = cols[0][0];
      final right:Int = cols[0][1];
      final w:Int = right - left + 1;
      final h:Int = bottom - top + 1;
      if (w * h >= minArea) result.push(new Rectangle(left, top, w, h));
    };

    cut(0, 0, width - 1, height - 1, 0);
    return result;
  }

  public static function sliceGrid(width:Int, height:Int, columns:Int, rows:Int):Array<Rectangle>
  {
    final result:Array<Rectangle> = [];
    if (columns <= 0 || rows <= 0) return result;
    final cellWidth:Int = Std.int(width / columns);
    final cellHeight:Int = Std.int(height / rows);
    for (row in 0...rows)
    {
      for (column in 0...columns) result.push(new Rectangle(column * cellWidth, row * cellHeight, cellWidth, cellHeight));
    }
    return result;
  }

  public static function buildSparrowXml(imagePath:String, prefix:String, frames:Array<Rectangle>, alignFrames:Bool = true):String
  {
    var maxWidth:Int = 0;
    var maxHeight:Int = 0;
    for (frame in frames)
    {
      maxWidth = Std.int(Math.max(maxWidth, frame.width));
      maxHeight = Std.int(Math.max(maxHeight, frame.height));
    }

    final buf:StringBuf = new StringBuf();
    buf.add('<?xml version="1.0" encoding="utf-8"?>\n');
    buf.add('<TextureAtlas imagePath="${escape(imagePath)}">\n');
    for (i in 0...frames.length)
    {
      final frame:Rectangle = frames[i];
      final name:String = prefix + StringTools.lpad(Std.string(i), '0', 4);
      buf.add('\t<SubTexture name="${escape(name)}" x="${Std.int(frame.x)}" y="${Std.int(frame.y)}" width="${Std.int(frame.width)}" height="${Std.int(frame.height)}"');
      if (alignFrames && (frame.width != maxWidth || frame.height != maxHeight))
      {
        final frameX:Int = -Std.int((maxWidth - frame.width) / 2);
        final frameY:Int = -Std.int(maxHeight - frame.height);
        buf.add(' frameX="$frameX" frameY="$frameY" frameWidth="$maxWidth" frameHeight="$maxHeight"');
      }
      buf.add('/>\n');
    }
    buf.add('</TextureAtlas>\n');
    return buf.toString();
  }

  static function escape(value:String):String
  {
    return StringTools.htmlEscape(value, true);
  }
}
