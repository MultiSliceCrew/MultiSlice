package funkin.modding.psych;

import flixel.FlxSprite;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.group.FlxSpriteGroup;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.audio.FunkinSound;
import funkin.ui.text.AtlasText;

using StringTools;

typedef PsychDialogueLine =
{
  var portrait:String;
  var ?expression:String;
  var text:String;
  var boxState:String;
  var speed:Float;
  var ?sound:String;
}

class PsychDialogue extends FlxSpriteGroup
{
  static final TEXT_X:Float = 175;

  static final TEXT_Y:Float = 460;

  static final LONG_TEXT_ADD:Float = 24;

  static final SCROLL_SPEED:Float = 4000;

  static final OFFSCREEN:Float = -600;

  static final BOX_TYPES:Array<String> = ['normal', 'angry'];

  public static var current(default, null):Null<PsychDialogue> = null;

  public var finishThing:Null<Void->Void> = null;

  public var nextDialogueThing:Null<Void->Void> = null;

  public var skipDialogueThing:Null<Void->Void> = null;

  public var closeSound:String = 'dialogueClose';

  public var closeVolume:Float = 1;

  final lines:Array<PsychDialogueLine>;

  final portraits:Array<PsychPortrait> = [];

  final fade:FlxSprite;

  final box:FlxSprite;

  final typed:PsychDialogueText;

  final skipText:FlxText;

  final ownsMusic:Bool;

  var line:Int = 0;

  var lastPortrait:Int = -1;

  var lastBoxType:String = '';

  var ended:Bool = false;

  var started:Bool = false;

  public static function parse(source:Null<String>):Null<Array<PsychDialogueLine>>
  {
    if (source == null) return null;
    final raw:Dynamic = funkin.util.file.JsonUtil.parseLenient(source);
    return raw == null ? null : readLines(raw);
  }

  public static function readLines(raw:Dynamic):Null<Array<PsychDialogueLine>>
  {
    final list:Dynamic = Reflect.field(raw, 'dialogue');
    if (!Std.isOfType(list, Array)) return null;
    final result:Array<PsychDialogueLine> = [];
    for (entry in (list : Array<Dynamic>))
    {
      if (entry == null) continue;
      final text:String = PsychChartConverter.stringField(entry, 'text', ' ');
      final speed:Float = PsychChartConverter.floatField(entry, 'speed', 0.05);
      final expression:String = PsychChartConverter.stringField(entry, 'expression', '');
      final sound:String = PsychChartConverter.stringField(entry, 'sound', '').trim();
      result.push({
        portrait: PsychChartConverter.stringField(entry, 'portrait', 'bf'),
        expression: expression.length == 0 ? null : expression,
        text: text,
        boxState: PsychChartConverter.stringField(entry, 'boxState', 'normal'),
        speed: speed <= 0 ? 0.001 : speed,
        sound: sound.length == 0 ? null : sound
      });
    }
    return result.length == 0 ? null : result;
  }

  public static function find(songId:String, file:String):Null<String>
  {
    final language:String = PsychBackend.PsychLanguage.current();
    final names:Array<String> = [];
    for (name in [file, file.endsWith('.json') ? file.substr(0, file.length - 5) : file])
      if (!names.contains(name)) names.push(name);
    final folders:Array<String> = ['data/$songId/'];
    final original:String = funkin.modding.codename.CodenameSongs.originalFolder(songId);
    if (original != songId) folders.push('data/$original/');
    for (folder in ['gameplay/songs/$songId/', 'data/songs/$songId/', 'data/', '']) folders.push(folder);
    for (folder in folders)
    {
      for (name in names)
      {
        for (candidate in ['$folder${name}_$language.json', '$folder$name.json'])
        {
          final path:String = 'assets/$candidate';
          if (openfl.utils.Assets.exists(path)) return openfl.utils.Assets.getText(path);
        }
      }
    }
    return null;
  }

  public function new(lines:Array<PsychDialogueLine>, ?music:String)
  {
    super();
    this.lines = lines;
    current = this;
    scrollFactor.set();

    ownsMusic = music != null && music.trim().length > 0;
    if (ownsMusic)
    {
      final path:String = funkin.assets.Paths.file('music/${music.trim()}', Constants.EXT_SOUND, false).toString();
      if (openfl.utils.Assets.exists(path))
      {
        FlxG.sound.playMusic(path, 0);
        FlxG.sound.music?.fadeIn(2, 0, 1);
      }
      else
        FunkinSound.playMusic(music.trim(), {startingVolume: 0, overrideExisting: true, restartTrack: true, loop: true});
    }

    fade = new FlxSprite(-500, -500);
    fade.makeGraphic(1, 1, FlxColor.WHITE);
    fade.scale.set(FlxG.width * 2 + 1000, FlxG.height * 2 + 1000);
    fade.updateHitbox();
    fade.alpha = 0;
    add(fade);

    addPortraits();

    box = new FlxSprite(70, 370);
    loadBox();
    box.visible = false;
    add(box);

    typed = new PsychDialogueText(TEXT_X, TEXT_Y);
    add(typed);

    skipText = new FlxText(FlxG.width - 320, FlxG.height - 30, 300, PsychBackend.PsychLanguage.getPhrase('dialogue_skip', 'Press BACK to Skip'), 16);
    skipText.setFormat(null, 16, FlxColor.WHITE, RIGHT, OUTLINE_FAST, FlxColor.BLACK);
    skipText.borderSize = 2;
    add(skipText);

    nextLine();
  }

  static function atlas(key:String):Null<FlxAtlasFrames>
  {
    final wanted:String = PsychBackend.PsychLanguage.getFileTranslation(key);
    final base:Null<String> = PsychAssets.findAtlas([wanted, key]);
    return base == null ? null : FlxAtlasFrames.fromSparrow('$base.png', openfl.utils.Assets.getText('$base.xml'));
  }

  public static function sound(name:String, volume:Float = 1):Void
  {
    final path:String = PsychAssets.find('sounds/$name.${Constants.EXT_SOUND}') ?? funkin.assets.Paths.sound(name, false).toString();
    if (openfl.utils.Assets.exists(path)) FunkinSound.playOnce(path, volume);
  }

  function loadBox():Void
  {
    final frames:Null<FlxAtlasFrames> = atlas('speech_bubble');
    if (frames == null)
    {
      box.makeGraphic(1140, 310, 0xEEFFFFFF);
      return;
    }
    box.frames = frames;
    box.animation.addByPrefix('normal', 'speech bubble normal', 24);
    box.animation.addByPrefix('normalOpen', 'Speech Bubble Normal Open', 24, false);
    box.animation.addByPrefix('angry', 'AHH speech bubble', 24);
    box.animation.addByPrefix('angryOpen', 'speech bubble loud open', 24, false);
    box.animation.addByPrefix('center-normal', 'speech bubble middle', 24);
    box.animation.addByPrefix('center-normalOpen', 'Speech Bubble Middle Open', 24, false);
    box.animation.addByPrefix('center-angry', 'AHH Speech Bubble middle', 24);
    box.animation.addByPrefix('center-angryOpen', 'speech bubble Middle loud open', 24, false);
    box.animation.play('normal', true);
    box.setGraphicSize(Std.int(box.width * 0.9));
    box.updateHitbox();
  }

  function addPortraits():Void
  {
    for (entry in lines)
    {
      if (portraits.filter(portrait -> portrait.id == entry.portrait).length > 0) continue;
      final portrait:PsychPortrait = new PsychPortrait(entry.portrait, atlas);
      portrait.place(OFFSCREEN);
      portrait.alpha = 0.00001;
      add(portrait);
      portraits.push(portrait);
    }
  }

  static function boxKind(name:Null<String>):Null<String>
  {
    if (name == null) return null;
    return name.endsWith('Open') ? name.substr(0, name.length - 4) : name;
  }

  function updateBoxOffsets():Void
  {
    if (box.animation.curAnim == null) return;
    box.centerOffsets();
    box.updateHitbox();
    final name:String = box.animation.curAnim.name;
    if (name.startsWith('angry')) box.offset.set(50, 65);
    else if (name.startsWith('center-angry')) box.offset.set(50, 30);
    else
      box.offset.set(10, 0);
    if (!box.flipX) box.offset.y += 10;
  }

  function playBox(name:String):Void
  {
    if (!box.animation.exists(name)) return;
    box.animation.play(name, true);
    updateBoxOffsets();
  }

  function nextLine():Void
  {
    final entry:PsychDialogueLine = lines[line];
    final boxType:String = BOX_TYPES.contains(entry.boxState) ? entry.boxState : BOX_TYPES[0];
    var index:Int = 0;
    for (i => portrait in portraits)
      if (portrait.id == entry.portrait) index = i;
    final portrait:PsychPortrait = portraits[index];
    final prefix:String = portrait.side == 'center' ? 'center-' : '';
    box.visible = true;
    if (index != lastPortrait)
    {
      box.flipX = portrait.side == 'left';
      playBox('$prefix${boxType}Open');
    }
    else if (boxType != lastBoxType) playBox('$prefix$boxType');
    lastPortrait = index;
    lastBoxType = boxType;

    typed.start(entry.text, entry.speed, entry.sound ?? 'dialogue');
    typed.setPosition(TEXT_X, TEXT_Y - (typed.rows > 2 ? LONG_TEXT_ADD : 0));
    portrait.talk(entry.expression, false);
    if (portrait.animation.curAnim != null) portrait.animation.curAnim.frameRate = Math.max(12, Math.min(48, 24 - (entry.speed - 0.05) / 5 * 480));
    line++;
    if (nextDialogueThing != null) nextDialogueThing();
  }

  function pressedBack():Bool
  {
    if (funkin.PlayerSettings.player1.controls.BACK_P) return true;
    return funkin.util.input.TouchUtil.justPressed && funkin.util.input.TouchUtil.overlaps(skipText, camera);
  }

  function pressedAccept():Bool
  {
    return funkin.PlayerSettings.player1.controls.ACCEPT_P || funkin.util.input.TouchUtil.justPressed;
  }

  override public function update(elapsed:Float):Void
  {
    if (!started)
    {
      started = true;
      super.update(elapsed);
      return;
    }
    if (ended) updateEnding(elapsed);
    else
      updateTalking(elapsed);
    if (exists) super.update(elapsed);
  }

  function updateTalking(elapsed:Float):Void
  {
    fade.alpha = Math.min(0.5, fade.alpha + 0.5 * elapsed);
    final back:Bool = pressedBack();
    final active:PsychPortrait = portraits[lastPortrait];
    if (back || pressedAccept())
    {
      if (!typed.finished && !back)
      {
        typed.finish();
        if (skipDialogueThing != null) skipDialogueThing();
      }
      else if (back || line >= lines.length) startEnding();
      else
        nextLine();
      sound(closeSound, closeVolume);
      if (ended) return;
    }
    else if (typed.finished)
    {
      if (active.isTalking() && active.animation.finished) active.talk(active.expression, true);
    }
    else if (active.animation.curAnim != null && active.animation.finished) active.animation.curAnim.restart();

    if (box.animation.curAnim != null && box.animation.curAnim.finished)
    {
      final kind:Null<String> = boxKind(box.animation.curAnim.name);
      if (kind != null && kind != box.animation.curAnim.name) playBox(kind);
    }
    for (i => portrait in portraits) portrait.slide(i == lastPortrait, SCROLL_SPEED * elapsed, OFFSCREEN, 3 * elapsed);
  }

  function startEnding():Void
  {
    ended = true;
    final kind:Null<String> = boxKind(box.animation.curAnim?.name);
    if (kind != null)
    {
      playBox('${kind}Open');
      if (box.animation.curAnim != null)
      {
        box.animation.curAnim.curFrame = box.animation.curAnim.frames.length - 1;
        box.animation.curAnim.reverse();
      }
    }
    typed.visible = false;
    skipText.visible = false;
    if (ownsMusic) FlxG.sound.music?.fadeOut(1, 0, _ -> FlxG.sound.music?.stop());
  }

  function updateEnding(elapsed:Float):Void
  {
    if (box.animation.curAnim == null || box.animation.curAnim.curFrame <= 0) box.visible = false;
    fade.alpha -= 0.5 * elapsed;
    for (portrait in portraits) portrait.leave(SCROLL_SPEED * elapsed, elapsed * 10);
    if (box.visible || fade.alpha > 0) return;
    final finish:Null<Void->Void> = finishThing;
    kill();
    if (current == this) current = null;
    if (finish != null) finish();
  }

  override public function destroy():Void
  {
    if (current == this) current = null;
    finishThing = null;
    nextDialogueThing = null;
    skipDialogueThing = null;
    super.destroy();
  }
}

class PsychPortrait extends FlxSprite
{
  static final IDLE:String = '-IDLE';

  static final DEFAULT_SCALE:Float = 0.7;

  static final LEFT_X:Float = -60;

  static final RIGHT_X:Float = -100;

  static final DEFAULT_Y:Float = 60;

  public final id:String;

  public var side(default, null):String = 'left';

  public var expression(default, null):Null<String> = null;

  final offsets:Map<String, Array<Float>> = [];

  final names:Array<String> = [];

  final sameAsIdle:Map<String, Bool> = [];

  var shift:Array<Float> = [0, 0];

  var home:Float = 0;

  public function new(id:String, atlas:String->Null<FlxAtlasFrames>)
  {
    super();
    this.id = id;
    scrollFactor.set();
    final data:Dynamic = read(id) ?? read('bf') ?? {};
    side = PsychChartConverter.stringField(data, 'dialogue_pos', 'left');
    shift = PsychDataConverter.floats(Reflect.field(data, 'position'), [0, 0]);
    final frames:Null<FlxAtlasFrames> = atlas('dialogue/' + PsychChartConverter.stringField(data, 'image', id));
    if (frames != null) this.frames = frames;
    else
      makeGraphic(1, 1, FlxColor.TRANSPARENT);
    antialiasing = Reflect.field(data, 'no_antialiasing') != true;
    final list:Dynamic = Reflect.field(data, 'animations');
    if (Std.isOfType(list, Array) && frames != null)
    {
      for (entry in (list : Array<Dynamic>))
      {
        final name:String = PsychChartConverter.stringField(entry, 'anim', '');
        if (name.length == 0) continue;
        final loop:String = PsychChartConverter.stringField(entry, 'loop_name', '');
        final idle:String = PsychChartConverter.stringField(entry, 'idle_name', '');
        if (loop.length > 0) animation.addByPrefix(name, loop, 24, false);
        if (idle.length > 0) animation.addByPrefix(name + IDLE, idle, 24, true);
        offsets.set(name, PsychDataConverter.floats(Reflect.field(entry, 'loop_offsets'), [0, 0]));
        offsets.set(name + IDLE, PsychDataConverter.floats(Reflect.field(entry, 'idle_offsets'), [0, 0]));
        if (loop.length == 0 || loop == idle) sameAsIdle.set(name, true);
        names.push(name);
      }
    }
    final size:Float = DEFAULT_SCALE * PsychChartConverter.floatField(data, 'scale', 1);
    setGraphicSize(Std.int(width * size));
    updateHitbox();
  }

  static function read(id:String):Dynamic
  {
    final path:Null<String> = PsychAssets.find('images/dialogue/$id.json');
    return path != null ? funkin.util.file.JsonUtil.parseLenient(openfl.utils.Assets.getText(path)) : null;
  }

  public function place(offscreen:Float):Void
  {
    y = DEFAULT_Y + shift[1];
    switch (side)
    {
      case 'center':
        x = FlxG.width / 2 - width / 2 + shift[0];
        home = y;
        y = FlxG.height + 50 + shift[1];
      case 'right':
        home = FlxG.width - width + RIGHT_X + shift[0];
        x = home - offscreen;
      default:
        home = LEFT_X + shift[0];
        x = home + offscreen;
    }
  }

  public function slide(active:Bool, amount:Float, offscreen:Float, fade:Float):Void
  {
    switch (side)
    {
      case 'center':
        y = active ? Math.max(home, y - amount) : Math.min(home + FlxG.height, y + amount);
      case 'right':
        x = active ? Math.max(home, x - amount) : Math.min(home - offscreen, x + amount);
      default:
        x = active ? Math.min(home, x + amount) : Math.max(home + offscreen, x - amount);
    }
    alpha = active ? Math.min(1, alpha + fade) : Math.max(0.00001, alpha - fade);
  }

  public function leave(amount:Float, fade:Float):Void
  {
    switch (side)
    {
      case 'center':
        y += amount;
      case 'right':
        x += amount;
      default:
        x -= amount;
    }
    alpha -= fade;
  }

  public function talk(name:Null<String>, idle:Bool):Void
  {
    if (names.length == 0) return;
    final chosen:String = name != null && names.contains(name) ? name : names[FlxG.random.int(0, names.length - 1)];
    expression = chosen;
    final key:String = idle || sameAsIdle.exists(chosen) ? chosen + IDLE : chosen;
    if (!animation.exists(key)) return;
    animation.play(key, false);
    final point:Array<Float> = offsets.get(key) ?? [0, 0];
    offset.set(point[0], point[1]);
  }

  public function isTalking():Bool
  {
    return animation.curAnim != null && !animation.curAnim.name.endsWith(IDLE);
  }
}

class PsychDialogueText extends AtlasText
{
  static final TEXT_SCALE:Float = 0.7;

  static final ROW:Float = 85 * 0.7;

  static final SPACE:Float = 28;

  static final MAX_WIDTH:Float = 930;

  public var rows(default, null):Int = 1;

  public var finished(default, null):Bool = false;

  var delay:Float = 0.05;

  var soundName:String = 'dialogue';

  var letter:Int = -1;

  var timer:Float = 0;

  public function new(x:Float, y:Float)
  {
    super(x, y, '', AtlasFont.DEFAULT);
  }

  public function start(value:String, delay:Float, soundName:String):Void
  {
    text = '';
    text = value;
    this.delay = delay;
    this.soundName = soundName;
    letter = -1;
    timer = 0;
    finished = false;
    layout();
    for (member in group.members) if (member != null) member.visible = false;
  }

  function layout():Void
  {
    final content:String = restrictCase(text);
    var penX:Float = 0;
    var row:Int = 0;
    var index:Int = 0;
    final words:Array<Array<AtlasChar>> = [[]];
    final breaks:Array<String> = [];
    for (i in 0...content.length)
    {
      final char:String = content.charAt(i);
      if (char == ' ' || char == '\n')
      {
        breaks.push(char);
        words.push([]);
        continue;
      }
      final sprite:Null<AtlasChar> = group.members[index++];
      if (sprite == null) continue;
      sprite.scale.set(TEXT_SCALE, TEXT_SCALE);
      sprite.updateHitbox();
      words[words.length - 1].push(sprite);
    }
    for (i => word in words)
    {
      var length:Float = 0;
      for (sprite in word) length += sprite.width;
      if (i > 0)
      {
        if (breaks[i - 1] == '\n')
        {
          row++;
          penX = 0;
        }
        else if (penX > 0) penX += SPACE;
      }
      if (penX > 0 && penX + length > MAX_WIDTH)
      {
        row++;
        penX = 0;
      }
      for (sprite in word)
      {
        sprite.x = x + penX;
        sprite.y = y + row * ROW + maxHeight * TEXT_SCALE - sprite.height;
        penX += sprite.width;
      }
    }
    rows = row + 1;
  }

  function show(upTo:Int):Void
  {
    for (i in 0...upTo + 1)
    {
      final sprite:Null<AtlasChar> = group.members[i];
      if (sprite != null && sprite.exists) sprite.visible = true;
    }
  }

  public function finish():Void
  {
    if (finished) return;
    show(group.members.length - 1);
    PsychDialogue.sound(soundName);
    finished = true;
  }

  override public function update(elapsed:Float):Void
  {
    if (!finished && visible)
    {
      timer += elapsed;
      if (timer >= delay)
      {
        timer = 0;
        letter++;
        show(letter);
        if (delay > 0.025 || letter % 2 == 0) PsychDialogue.sound(soundName);
        if (letter >= group.countLiving() - 1) finished = true;
      }
    }
    super.update(elapsed);
  }
}
