package funkin.modding.codename;

import funkin.play.PlayState;
import funkin.play.character.BaseCharacter;
import funkin.play.notes.Strumline;

using StringTools;

class CodenameEvent
{
  public var cancelled:Bool = false;

  public var data:Dynamic = {};

  public function new() {}

  public function cancel(c:Bool = true):Void
  {
    cancelled = c;
  }

  public function preventDefault(c:Bool = true):Void
  {
    cancelled = c;
  }
}

class CodenameNoteEvent extends CodenameEvent
{
  public var note:Dynamic;

  public var direction:Int = 0;

  public var noteType:String = '';

  public var player:Bool = false;

  public var character:Null<BaseCharacter>;

  public var characters:Array<BaseCharacter> = [];

  public var animCancelled:Bool = false;

  public var strumGlowCancelled:Bool = false;

  public var deleteNote:Bool = true;

  public var showSplash:Bool = false;

  public var healthGain:Float = 0;

  public var score:Float = 0;

  public var rating:String = '';

  public var accuracy:Null<Float> = null;

  public var countAsCombo:Bool = true;

  public var misses:Bool = true;

  public var animSuffix:String = '';

  public var ghostMiss:Bool = false;

  public var playMissSound:Bool = true;

  public var strumLine:Dynamic;

  public function preventAnim():Void
  {
    animCancelled = true;
  }

  public function cancelAnim():Void
  {
    animCancelled = true;
  }

  public function preventStrumGlow():Void
  {
    strumGlowCancelled = true;
  }

  public function cancelStrumGlow():Void
  {
    strumGlowCancelled = true;
  }

  public function preventDeletion():Void
  {
    deleteNote = false;
  }

  public function cancelDeletion():Void
  {
    deleteNote = false;
  }

  public function forceDeletion():Void
  {
    deleteNote = true;
  }

  public function preventVocalsUnmute():Void {}

  public function cancelVocalsUnmute():Void {}

  public function preventVocalsMute():Void {}

  public function cancelVocalsMute():Void {}

  public function preventCamZooming():Void {}

  public function cancelCamZooming():Void {}

  public function preventSustainClip():Void {}

  public function preventLastSustainHit():Void {}

  public function cancelLastSustainHit():Void {}

  public function preventMissSound():Void
  {
    playMissSound = false;
  }
}

class CodenameCountdownEvent extends CodenameEvent
{
  public var swagCounter:Int = 0;

  public var volume:Float = 0.6;

  public var soundPath:String = '';

  public var spritePath:String = '';

  public var scale:Float = 1;

  public var antialiasing:Bool = true;

  public var sprite:Dynamic;

  public var spriteTween:Dynamic;

  public var sound:Dynamic;
}

class CodenameChartEvent extends CodenameEvent
{
  public var event:Dynamic;

  public function new(name:String, params:Array<Dynamic>, time:Float)
  {
    super();
    event = {name: name, params: params, time: time};
  }
}

class CodenamePlayAnimEvent extends CodenameEvent
{
  public var animName:String;

  public var force:Null<Bool>;

  public var reverse:Bool;

  public var startingFrame:Int = 0;

  public var context:String = 'NONE';

  public function new(animName:String, force:Null<Bool>, reverse:Bool)
  {
    super();
    this.animName = animName;
    this.force = force;
    this.reverse = reverse;
    if (animName.startsWith('sing')) context = animName.indexOf('miss') >= 0 ? 'MISS' : 'SING';
    else if (animName.startsWith('idle') || animName.startsWith('dance')) context = 'DANCE';
  }
}

class CodenameDanceEvent extends CodenameEvent
{
  public var danced:Bool = false;
}

class CodenameCamMoveEvent extends CodenameEvent
{
  public var position:flixel.math.FlxPoint;

  public var strumLine:Dynamic;

  public var focusedCharacters:Int = 1;

  public function new(position:flixel.math.FlxPoint, strumLine:Dynamic)
  {
    super();
    this.position = position;
    this.strumLine = strumLine;
  }
}

class CodenameBopZoomEvent extends CodenameEvent
{
  public var useZoomMultiplier:Bool = true;

  public var maxZoomMultiplier:Float = 1.35;

  public var zoomStrength:Float = 1;
}

class CodenameStateEvent extends CodenameEvent
{
  public var substate:Dynamic;

  public function new(substate:Dynamic)
  {
    super();
    this.substate = substate;
  }
}

class CodenameStrumLine
{
  public final strumline:Strumline;

  public final characters:Array<BaseCharacter> = [];

  public var cpu(get, never):Bool;

  public var members(get, never):Array<Dynamic>;

  public var notes(get, never):Dynamic;

  public var visible(get, set):Bool;

  public var alpha(get, set):Float;

  public var x(get, set):Float;

  public var y(get, set):Float;

  public var altAnim:Bool = false;

  public var data:Dynamic;

  public function new(strumline:Strumline, character:Null<BaseCharacter>, position:String)
  {
    this.strumline = strumline;
    if (character != null) characters.push(character);
    data = {position: position, visible: true};
  }

  function get_cpu():Bool
  {
    return !strumline.isPlayer || (PlayState.instance?.isBotPlayMode ?? false);
  }

  function get_members():Array<Dynamic>
  {
    return cast strumline.strumlineNotes.members;
  }

  function get_notes():Dynamic
  {
    return strumline.notes;
  }

  function get_visible():Bool
  {
    return strumline.visible;
  }

  function set_visible(value:Bool):Bool
  {
    return strumline.visible = value;
  }

  function get_alpha():Float
  {
    return strumline.alpha;
  }

  function set_alpha(value:Float):Float
  {
    return strumline.alpha = value;
  }

  function get_x():Float
  {
    return strumline.x;
  }

  function set_x(value:Float):Float
  {
    return strumline.x = value;
  }

  function get_y():Float
  {
    return strumline.y;
  }

  function set_y(value:Float):Float
  {
    return strumline.y = value;
  }

  public function forEach(callback:Dynamic->Void):Void
  {
    for (member in strumline.strumlineNotes.members) if (member != null) callback(member);
  }
}

class CodenameStrumLines
{
  public final members:Array<CodenameStrumLine>;

  public var length(get, never):Int;

  public function new(members:Array<CodenameStrumLine>)
  {
    this.members = members;
  }

  function get_length():Int
  {
    return members.length;
  }

  public function forEach(callback:CodenameStrumLine->Void):Void
  {
    for (member in members) callback(member);
  }
}
