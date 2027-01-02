package funkin.ui.debug.asseteditor.components;

#if FEATURE_ASSET_EDITOR
import animate.internal.AnimateDrawCommand;
import flixel.FlxCamera;
import flixel.FlxObject;
import flixel.animation.FlxAnimation;
import flixel.graphics.frames.FlxFrame;
import flixel.group.FlxGroup;
import flixel.math.FlxMatrix;
import flixel.math.FlxRect;
import flixel.util.FlxColor;
import funkin.play.character.BaseCharacter;
import funkin.ui.debug.EditorCanvas;
import funkin.ui.debug.EditorLabels;

class AssetEditorFrameStrip extends FlxGroup
{
  static inline final CELL:Float = #if FEATURE_TOUCH_CONTROLS 86 #else 78 #end;
  static inline final GAP:Float = 4;
  static inline final PADDING:Float = 10;
  static inline final LONG_PRESS:Float = 0.45;

  static final BACKGROUND:FlxColor = 0xFF14171E;
  static final CELL_COLOR:FlxColor = 0xFF242A36;
  static final CURRENT_COLOR:FlxColor = 0xFF2C5F8A;
  static final TEXT:FlxColor = 0xFFE8ECF6;
  static final DIM:FlxColor = 0xFF8D97AD;

  public var x:Float = 0;
  public var y:Float = 0;
  public var width:Float = 1280;
  public var height:Float = 110;

  final editor:AssetEditorAnimationDock;
  final canvas:EditorCanvas = new EditorCanvas();
  final marks:EditorCanvas = new EditorCanvas();
  final labels:EditorLabels = new EditorLabels();
  final pictures:FramePictures = new FramePictures();
  var scroll:Float = 0;
  var pressed:Bool = false;
  var panning:Bool = false;
  var pressTime:Float = 0;
  var pressX:Float = 0;
  var lastX:Float = 0;
  var lastFrame:Int = -1;

  public function new(editor:AssetEditorAnimationDock, camera:FlxCamera)
  {
    super();
    this.editor = editor;
    for (part in ([canvas, pictures, marks, labels] : Array<FlxObject>))
    {
      part.cameras = [camera];
      add(part);
    }
  }

  function covers(px:Float, py:Float):Bool
  {
    return px >= x && px < x + width && py >= y && py < y + height;
  }

  function contentWidth(count:Int):Float return PADDING * 2 + count * (CELL + GAP) - GAP;

  function frameAt(px:Float, count:Int):Int
  {
    return Std.int(Math.max(0, Math.min(count - 1, Math.floor((px - x - PADDING + scroll) / (CELL + GAP)))));
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    canvas.begin();
    marks.begin();
    labels.begin();
    pictures.begin();
    canvas.rect(x, y, width, height, BACKGROUND);
    canvas.rect(x, y, width, 1, 0xFF3A4252);
    final animation:Null<FlxAnimation> = editor.currentPlaying();
    if (animation == null || animation.numFrames == 0)
    {
      labels.put(editor.emptyReason(), x + width / 2, y + height / 2 - 8, DIM, 15, 0.5);
      return;
    }
    handleInput(elapsed, animation);
    paint(animation);
  }

  function handleInput(elapsed:Float, animation:FlxAnimation):Void
  {
    final count:Int = animation.numFrames;
    final px:Float = FlxG.mouse.gameX;
    final py:Float = FlxG.mouse.gameY;
    final free:Bool = !pressed && covers(px, py) && !editor.busy(px, py) && editor.canEdit();
    #if FLX_MOUSE
    if (free && FlxG.mouse.wheel != 0) scroll -= (FlxG.mouse.wheel > 0 ? 1 : -1) * (CELL + GAP) * 2;
    #end
    if (free && FlxG.mouse.justPressedRight)
    {
      final index:Int = frameAt(px, count);
      editor.goToFrame(index);
      editor.openFrameMenu(index, px, py);
      return;
    }
    if (free && FlxG.mouse.justPressed)
    {
      pressed = true;
      panning = false;
      pressTime = 0;
      pressX = lastX = px;
      if (!FlxG.onMobile) editor.goToFrame(frameAt(px, count));
    }
    else if (pressed && FlxG.mouse.pressed)
    {
      pressTime += elapsed;
      if (!FlxG.onMobile) editor.goToFrame(frameAt(px, count));
      else if (panning || Math.abs(px - pressX) > 10)
      {
        panning = true;
        scroll -= px - lastX;
      }
      else if (pressTime > LONG_PRESS)
      {
        pressed = false;
        editor.goToFrame(frameAt(px, count));
        editor.openFrameMenu(frameAt(px, count), px, py);
      }
      lastX = px;
    }
    else if (pressed)
    {
      pressed = false;
      if (FlxG.onMobile && !panning) editor.goToFrame(frameAt(px, count));
    }
  }

  function paint(animation:FlxAnimation):Void
  {
    final count:Int = animation.numFrames;
    final current:Int = animation.curFrame;
    if (current != lastFrame && !pressed)
    {
      final left:Float = PADDING + current * (CELL + GAP);
      if (left < scroll) scroll = left - PADDING;
      else if (left + CELL > scroll + width) scroll = left + CELL + PADDING - width;
    }
    lastFrame = current;
    scroll = Math.max(0, Math.min(scroll, contentWidth(count) - width));

    final top:Float = y + 8;
    final tall:Float = height - 16;
    final first:Int = Std.int(Math.max(0, Math.floor((scroll - PADDING) / (CELL + GAP))));
    for (index in first...count)
    {
      final left:Float = x + PADDING + index * (CELL + GAP) - scroll;
      if (left > x + width) break;
      final on:Bool = index == current;
      canvas.rect(left, top, CELL, tall, on ? CURRENT_COLOR : CELL_COLOR);
      pictures.put(editor.character(), animation.frames[index], left + 4, top + 4, CELL - 8, tall - 8);
      marks.rect(left + 3, top + 3, 24, 15, 0xCC12151C);
      labels.put('$index', left + 15, top + 3, on ? FlxColor.WHITE : TEXT, 11, 0.5);
      if (on) marks.frame(left, top, CELL, tall, 2, 0xFF5CC8FF);
    }
  }
}

private typedef PlacedPicture =
{
  index:Int,
  x:Float,
  y:Float,
  width:Float,
  height:Float
}

@:access(animate.internal.Timeline)
private class FramePictures extends FlxObject
{
  final placed:Array<PlacedPicture> = [];
  final matrix:FlxMatrix = new FlxMatrix();
  final bounds:FlxRect = new FlxRect();
  final command:AnimateDrawCommand = new AnimateDrawCommand();
  var source:Null<BaseCharacter> = null;

  public function new()
  {
    super();
    scrollFactor.set();
  }

  public function begin():Void
  {
    placed.resize(0);
  }

  public function put(character:BaseCharacter, index:Int, x:Float, y:Float, width:Float, height:Float):Void
  {
    source = character;
    placed.push({
      index: index,
      x: x,
      y: y,
      width: width,
      height: height
    });
  }

  override public function draw():Void
  {
    final character:Null<BaseCharacter> = source;
    if (character == null || placed.length == 0 || character.frames == null) return;
    for (camera in getCamerasLegacy())
    {
      if (!camera.visible || !camera.exists) continue;
      if (character.isAnimate) drawTimeline(character, camera);
      else
        for (picture in placed)
        {
          final frame:Null<FlxFrame> = character.frames.frames[picture.index];
          if (frame == null || frame.parent == null) continue;
          final scale:Float = Math.min(picture.width / Math.max(1, frame.sourceSize.x), picture.height / Math.max(1, frame.sourceSize.y));
          frame.prepareMatrix(matrix);
          matrix.scale(scale, scale);
          matrix.translate(picture.x + (picture.width - frame.sourceSize.x * scale) / 2, picture.y + (picture.height - frame.sourceSize.y * scale) / 2);
          camera.drawPixels(frame, null, matrix, null, null, character.antialiasing);
        }
    }
  }

  function drawTimeline(character:BaseCharacter, camera:FlxCamera):Void
  {
    final timeline = character.timeline;
    if (timeline == null) return;
    final before:Int = timeline.currentFrame;
    command.antialiasing = character.antialiasing;
    for (picture in placed)
    {
      timeline.getBounds(picture.index, false, bounds);
      if (bounds.width <= 0 || bounds.height <= 0) continue;
      final scale:Float = Math.min(picture.width / bounds.width, picture.height / bounds.height);
      timeline.currentFrame = picture.index;
      matrix.identity();
      matrix.translate(-bounds.x, -bounds.y);
      matrix.scale(scale, scale);
      matrix.translate(picture.x + (picture.width - bounds.width * scale) / 2, picture.y + (picture.height - bounds.height * scale) / 2);
      timeline.draw(camera, matrix, command);
    }
    timeline.currentFrame = before;
  }
}
#end
