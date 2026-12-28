package funkin.ui.debug.modchart;

#if FEATURE_HAXEUI
import flixel.group.FlxGroup;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.graphics.FunkinCamera;
import funkin.play.notes.NoteDirection;
import funkin.play.notes.NoteSprite;
import funkin.play.notes.Strumline;
import funkin.play.scoring.Scoring;

/**
 * Plays the song inside the preview of the Modchart Editor, to feel an effect without leaving it.
 */
class ModchartPlayTest extends FlxGroup
{
  static final DIRECTIONS:Array<NoteDirection> = [LEFT, DOWN, UP, RIGHT];
  static final RATINGS:Array<String> = ['sick', 'good', 'bad', 'shit'];

  public var strumline:Null<Strumline> = null;

  final editor:ModchartEditorState;
  final hud:FlxText;
  final ratings:Map<String, Int> = [];
  final touches:Map<Int, Int> = [];
  var score:Int = 0;
  var combo:Int = 0;
  var bestCombo:Int = 0;
  var misses:Int = 0;
  var judged:Int = 0;
  var points:Float = 0;
  var areaX:Float = 0;
  var areaY:Float = 0;
  var areaWidth:Float = 1;
  var areaHeight:Float = 1;

  public function new(editor:ModchartEditorState, camera:FunkinCamera)
  {
    super();
    this.editor = editor;
    active = false;
    hud = new FlxText(0, 0, FlxG.width, '', 26);
    hud.setFormat(Paths.font('vcr.ttf'), 26, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
    hud.cameras = [camera];
    hud.scrollFactor.set();
    hud.visible = false;
    add(hud);
  }

  public function setArea(x:Float, y:Float, width:Float, height:Float):Void
  {
    areaX = x;
    areaY = y;
    areaWidth = width;
    areaHeight = height;
  }

  public function start():Void
  {
    active = true;
    score = combo = bestCombo = misses = judged = 0;
    points = 0;
    ratings.clear();
    touches.clear();
    if (strumline != null) strumline.isPlayer = true;
    hud.y = Preferences.downscroll ? 24 : FlxG.height - 76;
    hud.visible = true;
    showScore();
  }

  /**
   * Stops it and tells how it went.
   */
  public function stop():String
  {
    active = false;
    hud.visible = false;
    touches.clear();
    if (strumline != null)
    {
      for (direction in DIRECTIONS)
      {
        strumline.releaseKey(direction);
        strumline.playStatic(direction);
      }
      strumline.isPlayer = false;
    }
    return 'Score $score, accuracy ${accuracy()}%, best combo $bestCombo, misses $misses.';
  }

  function accuracy():String
  {
    return EditorUI.formatNumber(judged == 0 ? 100 : points / judged * 100, 2);
  }

  function showScore():Void
  {
    hud.text = 'Score $score  |  Combo $combo  |  Misses $misses  |  ${accuracy()}%\n' + [for (name in RATINGS) '${name.toUpperCase()} ${ratings.get(name) ?? 0}'].join('  ');
  }

  public function play(songTime:Float, conductor:Conductor):Void
  {
    final target:Null<Strumline> = strumline;
    if (target == null) return;
    final controls = funkin.PlayerSettings.player1.controls;
    final pressed:Array<Bool> = [controls.NOTE_LEFT_P, controls.NOTE_DOWN_P, controls.NOTE_UP_P, controls.NOTE_RIGHT_P];
    final released:Array<Bool> = [controls.NOTE_LEFT_R, controls.NOTE_DOWN_R, controls.NOTE_UP_R, controls.NOTE_RIGHT_R];
    for (lane in 0...4)
    {
      if (pressed[lane]) press(target, lane, 1000 + lane, songTime);
      if (released[lane]) release(target, lane, 1000 + lane);
    }

    #if FLX_TOUCH
    for (touch in FlxG.touches.list)
    {
      if (touch.justPressed)
      {
        final x:Float = (touch.gameX - areaX) / areaWidth;
        final y:Float = (touch.gameY - areaY) / areaHeight;
        if (x < 0 || x >= 1 || y < 0 || y >= 1) continue;
        final lane:Int = Std.int(x * 4);
        touches.set(touch.touchPointID, lane);
        press(target, lane, 2000 + touch.touchPointID, songTime);
      }
      else if (touch.justReleased && touches.exists(touch.touchPointID))
      {
        release(target, touches.get(touch.touchPointID), 2000 + touch.touchPointID);
        touches.remove(touch.touchPointID);
      }
    }
    #end
    missLateNotes(target, conductor);
  }

  function press(target:Strumline, lane:Int, code:Int, songTime:Float):Void
  {
    final direction:NoteDirection = DIRECTIONS[lane];
    target.pressKey(direction, code);
    var closest:Null<NoteSprite> = null;
    for (note in target.notes.members)
    {
      if (note == null || !note.alive || note.hasBeenHit || note.direction != direction || !note.mayHit) continue;
      if (closest == null || note.strumTime < closest.strumTime) closest = note;
    }
    if (closest == null)
    {
      target.playPress(direction);
      return;
    }
    final timing:Float = Math.abs(closest.strumTime - songTime);
    final rating:String = Scoring.judgeNote(timing);
    ratings.set(rating, (ratings.get(rating) ?? 0) + 1);
    score += Scoring.scoreNote(timing);
    judged++;
    points += switch (rating)
    {
      case 'sick': 1;
      case 'good': 0.75;
      case 'bad': 0.4;
      default: 0;
    };
    if (rating == 'shit' || rating == 'miss') combo = 0;
    else
      combo++;
    if (combo > bestCombo) bestCombo = combo;
    target.hitNote(closest);
    showScore();
  }

  function release(target:Strumline, lane:Int, code:Int):Void
  {
    final direction:NoteDirection = DIRECTIONS[lane];
    target.releaseKey(direction, code);
    if (!target.isKeyHeld(direction)) target.playStatic(direction);
  }

  function missLateNotes(target:Strumline, conductor:Conductor):Void
  {
    var missed:Bool = false;
    for (note in target.notes.members)
    {
      if (note == null || !note.alive || note.hasBeenHit) continue;
      funkin.util.math.GRhythmUtil.processWindow(note, true, conductor);
      if (!note.hasMissed || note.handledMiss) continue;
      note.handledMiss = true;
      misses++;
      judged++;
      combo = 0;
      score += Scoring.getMissScore();
      missed = true;
    }
    if (missed) showScore();
  }
}
#end
