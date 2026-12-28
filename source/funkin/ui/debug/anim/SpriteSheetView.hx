package funkin.ui.debug.anim;

#if FEATURE_ANIMATION_EDITOR
import flixel.FlxSprite;
import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.graphics.frames.FlxFrame;
import flixel.group.FlxGroup;
import flixel.util.FlxColor;
import funkin.play.character.BaseCharacter;
import funkin.util.file.FileUtil;
import funkin.util.image.SpritesheetSlicer;

/**
 * Shows the whole sheet of a character with its frames marked, or an image that is being cut into frames.
 */
class SpriteSheetView extends FlxGroup
{
  static final FRAME_COLOR:FlxColor = 0x66FFFFFF;
  static final USED_COLOR:FlxColor = 0xFFFFC94D;

  final editor:AnimationEditorState;
  final picture:FlxSprite = new FlxSprite();
  final backdrop:FlxSprite = new FlxSprite();
  var character:Null<BaseCharacter> = null;
  var frames:Array<FlxFrame> = [];
  var importedXml:Null<String> = null;
  var importedName:String = 'spritesheet.xml';
  var showingImport:Bool = false;

  public function new(editor:AnimationEditorState)
  {
    super();
    this.editor = editor;
    backdrop.makeGraphic(1, 1, 0xFF3B4250);
    add(backdrop);
    add(picture);
  }

  public function showCharacter(next:BaseCharacter):Void
  {
    character = next;
    showingImport = false;
    if (visible) focusFrames();
  }

  public function setOpen(value:Bool):Void
  {
    visible = value;
    if (!value) showingImport = false;
    if (value) focusFrames();
  }

  /**
   * Shows the image that has the frame the character is on now.
   */
  public function focusFrames():Void
  {
    if (showingImport || character == null) return;
    var graphic:Null<FlxGraphic> = character.isAnimate ? character.frames.parent : character.frame?.parent;
    if (graphic == null) graphic = character.frames.parent ?? character.graphic;
    if (graphic == null || graphic.bitmap == null) return;
    show(graphic, [for (frame in character.frames.frames) if (frame != null && frame.parent == graphic) frame]);
  }

  function show(graphic:FlxGraphic, list:Array<FlxFrame>):Void
  {
    frames = list;
    if (picture.graphic != graphic) picture.loadGraphic(graphic);
    picture.updateHitbox();
    backdrop.setGraphicSize(picture.width, picture.height);
    backdrop.updateHitbox();
  }

  public function fit(width:Float, height:Float):Void
  {
    focusFrames();
  }

  public function centerX():Float return picture.width / 2;

  public function centerY():Float return picture.height / 2;

  public function fittingZoom(width:Float, height:Float):Float
  {
    return Math.max(0.05, Math.min(4, Math.min(width / Math.max(1, picture.width), height / Math.max(1, picture.height)) * 0.94));
  }

  static inline function leftOf(frame:FlxFrame):Float return frame.uv.left * frame.parent.width;

  static inline function topOf(frame:FlxFrame):Float return frame.uv.top * frame.parent.height;

  static inline function widthOf(frame:FlxFrame):Float return (frame.uv.right - frame.uv.left) * frame.parent.width;

  static inline function heightOf(frame:FlxFrame):Float return (frame.uv.bottom - frame.uv.top) * frame.parent.height;

  function frameAt(x:Float, y:Float):Null<FlxFrame>
  {
    for (frame in frames)
    {
      final left:Float = leftOf(frame);
      final top:Float = topOf(frame);
      if (x >= left && y >= top && x < left + widthOf(frame) && y < top + heightOf(frame)) return frame;
    }
    return null;
  }

  public function nameAt(x:Float, y:Float):Null<String>
  {
    return showingImport ? null : frameAt(x, y)?.name;
  }

  public function paint(canvas:EditorCanvas, labels:EditorLabels, x:Float, y:Float):Void
  {
    final zoom:Float = editor.screenX(1) - editor.screenX(0);
    final animation = showingImport ? null : editor.currentPlaying();
    final used:Array<Int> = animation?.frames ?? [];
    final all = character?.frames?.frames;
    final hovered:Null<FlxFrame> = frameAt(x, y);
    final edge:Float = Math.max(FlxG.width, FlxG.height);
    for (frame in frames)
    {
      final left:Float = editor.screenX(leftOf(frame));
      final top:Float = editor.screenY(topOf(frame));
      final width:Float = widthOf(frame) * zoom;
      final height:Float = heightOf(frame) * zoom;
      if (left > edge || top > edge || left + width < 0 || top + height < 0) continue;
      canvas.frame(left, top, width, height, frame == hovered ? 2 : 1, frame == hovered ? 0xFF5CC8FF : FRAME_COLOR);
    }
    if (all != null && !character.isAnimate)
    {
      final now:Int = animation == null ? -1 : animation.frames[animation.curFrame];
      for (index in used)
      {
        final frame:Null<FlxFrame> = all[index];
        if (frame == null || frame.parent != picture.graphic) continue;
        final left:Float = editor.screenX(leftOf(frame));
        final top:Float = editor.screenY(topOf(frame));
        canvas.frame(left, top, widthOf(frame) * zoom, heightOf(frame) * zoom, 2, USED_COLOR);
        if (index == now) canvas.rect(left, top, widthOf(frame) * zoom, heightOf(frame) * zoom, 0x33FFC94D);
      }
    }
    if (hovered == null) return;
    final text:String = '${hovered.name}   ${Math.round(widthOf(hovered))} x ${Math.round(heightOf(hovered))}';
    final left:Float = editor.screenX(leftOf(hovered));
    final top:Float = Math.max(90, editor.screenY(topOf(hovered)) - 22);
    canvas.rect(left, top, labels.measure(text, 13) + 12, 20, 0xE612151C);
    labels.put(text, left + 6, top + 2, FlxColor.WHITE, 13);
  }

  /**
   * Reads an image and finds its frames, with the XML next to it when there is one.
   */
  public function importImage(done:String->Void):Void
  {
    FileUtil.browseForFile('Import Sheet', [FileUtil.FILE_FILTER_PNG], function(file:funkin.util.file.FileUtil.SelectedFileData):Void
    {
      if (file == null || file.bytes == null) return;
      final bitmap:Null<openfl.display.BitmapData> = openfl.display.BitmapData.fromBytes(file.bytes);
      if (bitmap == null)
      {
        done('Could not read that image.');
        return;
      }
      final name:String = haxe.io.Path.withoutExtension(file.name);
      var xml:Null<String> = null;
      #if sys
      if (file.fullPath != null && file.fullPath != '')
      {
        final path:String = haxe.io.Path.withoutExtension(file.fullPath) + '.xml';
        try
        {
          if (sys.FileSystem.exists(path)) xml = sys.io.File.getContent(path);
        }
        catch (e:Dynamic) {}
      }
      #end
      final made:Bool = xml == null;
      if (xml == null)
      {
        final areas = SpritesheetSlicer.detectFrames(bitmap);
        if (areas.length == 0) areas.push(new openfl.geom.Rectangle(0, 0, bitmap.width, bitmap.height));
        xml = SpritesheetSlicer.buildSparrowXml('$name.png', '$name ', areas);
      }
      importedXml = xml;
      importedName = '$name.xml';
      final graphic:FlxGraphic = FlxGraphic.fromBitmapData(bitmap, false, null, false);
      final atlas:Null<FlxAtlasFrames> = FlxAtlasFrames.fromSparrow(graphic, xml);
      showingImport = true;
      show(graphic, atlas == null ? [] : atlas.frames);
      done(made ? 'Found ${frames.length} frames. Save the XML in the File menu.' : '${frames.length} frames, from the XML next to the image.');
    });
  }

  public function saveXml(done:String->Void):Void
  {
    if (importedXml == null)
    {
      done('Cut a sheet into frames first.');
      return;
    }
    FileUtil.saveFile('Save XML', haxe.io.Bytes.ofString(importedXml), [FileUtil.FILE_FILTER_XML], path -> done('Saved to $path'), null, importedName);
  }
}
#end
