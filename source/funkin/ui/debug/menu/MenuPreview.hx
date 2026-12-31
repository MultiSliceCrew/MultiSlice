package funkin.ui.debug.menu;

#if FEATURE_HAXEUI
import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.addons.display.FlxBackdrop;
import flixel.addons.display.FlxGridOverlay;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.group.FlxGroup;
import flixel.math.FlxPoint;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.util.FlxGradient;
import flixel.util.FlxSort;
import funkin.data.menu.MenuData;
import funkin.data.story.level.LevelRegistry;
import funkin.graphics.FunkinCamera;
import funkin.graphics.FunkinSprite;
import funkin.graphics.shaders.GalaxyShader;
import funkin.ui.text.AtlasText;
import funkin.ui.mainmenu.MainMenuState;
import funkin.ui.story.Level;
import funkin.ui.story.LevelTitle;
import funkin.ui.story.StoryConsole;
import haxe.Json;
import openfl.display.BitmapData;

private typedef MenuElement =
{
  part:String,
  sprite:FlxSprite,

  place:Void->Void,

  ?moves:Bool,
  ?resizes:Bool
}

private enum abstract PreviewDrag(Int)
{
  var NOTHING;
  var PRESSED;
  var MOVE;
  var RESIZE;
  var PAN;
}

class MenuPreview extends FlxGroup
{
  public static inline final GAME_WIDTH:Int = 1280;

  public static inline final GAME_HEIGHT:Int = 720;

  public static inline final BEAT:Float = 60 / 102;

  static inline final GRID:Float = 10;

  static inline final STICK:Float = 7;

  static inline final HANDLE:Float = #if FEATURE_TOUCH_CONTROLS 18 #else 8 #end;

  static final LIGHT_FIELDS:Array<String> = [
    'x', 'y', 'scale', 'visible', 'spacing', 'scrollY', 'action', 'value', 'music', 'intro', 'flashBackground', 'flashing', 'warpTransition'
  ];

  static final SELECTED_COLOR:FlxColor = 0xFFFFC94D;

  static final HOVER_COLOR:FlxColor = 0xAA5CC8FF;

  static final GUIDE_COLOR:FlxColor = 0xFFFF5CA8;

  public var showGuides:Bool = true;

  public var zoom(default, null):Float = 1;

  public var introBeat:Int = -1;

  final editor:MenuEditorState;
  final camView:FunkinCamera;
  final scene:FlxTypedGroup<FlxSprite> = new FlxTypedGroup<FlxSprite>();
  final intro:FlxGroup = new FlxGroup();
  final canvas:EditorCanvas = new EditorCanvas();
  final elements:Array<MenuElement> = [];
  final galaxies:Array<GalaxyShader> = [];
  final dancers:Array<Bool->Void> = [];
  var cameraY:Float = 0;
  var areaX:Float = 0;
  var areaY:Float = 0;
  var areaWidth:Float = GAME_WIDTH;
  var areaHeight:Float = GAME_HEIGHT;
  var panX:Float = 0;
  var panY:Float = 0;
  var structure:String = '';
  var rebuildTimer:Float = -1;
  var beatTimer:Float = 0;
  var danceLeft:Bool = false;
  var shownIntro:String = '';

  var drag:PreviewDrag = NOTHING;
  var pressX:Float = 0;
  var pressY:Float = 0;
  var lastX:Float = 0;
  var lastY:Float = 0;
  var startX:Float = 0;
  var startY:Float = 0;
  var startScale:Float = 1;
  var startDistance:Float = 1;
  var hovered:String = '';
  var guides:Array<{x1:Float, y1:Float, x2:Float, y2:Float}> = [];

  public function new(editor:MenuEditorState, camView:FunkinCamera, camCanvas:FlxCamera)
  {
    super();
    this.editor = editor;
    this.camView = camView;
    scene.cameras = [camView];
    intro.cameras = [camView];
    canvas.cameras = [camCanvas];
    add(scene);
    add(intro);
    add(canvas);
  }

  public function setArea(x:Float, y:Float, width:Float, height:Float):Void
  {
    areaX = x;
    areaY = y;
    areaWidth = Math.max(1, width);
    areaHeight = Math.max(1, height);
    camView.setPosition(x, y);
    camView.setSize(Std.int(areaWidth), Std.int(areaHeight));
    applyView();
  }

  var fit(get, never):Float;

  inline function get_fit():Float return Math.min((areaWidth - 24) / GAME_WIDTH, (areaHeight - 24) / GAME_HEIGHT);

  function applyView():Void
  {
    camView.zoom = Math.max(0.01, fit * zoom);
    camView.focusOn(FlxPoint.weak(GAME_WIDTH / 2 + panX, GAME_HEIGHT / 2 + panY));
  }

  public function resetView():Void
  {
    zoom = 1;
    panX = panY = 0;
    applyView();
  }

  public function zoomBy(factor:Float, ?aroundX:Float, ?aroundY:Float):Void
  {
    final px:Float = aroundX ?? areaX + areaWidth / 2;
    final py:Float = aroundY ?? areaY + areaHeight / 2;
    final beforeX:Float = menuX(px);
    final beforeY:Float = menuY(py);
    zoom = Math.max(0.3, Math.min(12, zoom * factor));
    applyView();
    panX += beforeX - menuX(px);
    panY += beforeY - menuY(py);
    limitPan();
  }

  function limitPan():Void
  {
    panX = Math.max(-GAME_WIDTH, Math.min(GAME_WIDTH, panX));
    panY = Math.max(-GAME_HEIGHT, Math.min(GAME_HEIGHT, panY));
    applyView();
  }

  inline function screenX(x:Float):Float return areaX + areaWidth / 2 + (x - GAME_WIDTH / 2 - panX) * camView.zoom;

  inline function screenY(y:Float):Float return areaY + areaHeight / 2 + (y - GAME_HEIGHT / 2 - panY) * camView.zoom;

  inline function menuX(px:Float):Float return (px - areaX - areaWidth / 2) / camView.zoom + GAME_WIDTH / 2 + panX;

  inline function menuY(py:Float):Float return (py - areaY - areaHeight / 2) / camView.zoom + GAME_HEIGHT / 2 + panY;

  function covers(px:Float, py:Float):Bool
  {
    return px >= areaX && px < areaX + areaWidth && py >= areaY && py < areaY + areaHeight;
  }

  public function showChanges(now:Bool = false):Void
  {
    final next:String = editor.menu + Json.stringify(editor.data, (key:Dynamic, value:Dynamic) -> LIGHT_FIELDS.contains(Std.string(key)) ? null : value)
      + (editor.menu == 'main-menu' ? '#${editor.selectedItem}' : '');
    if (next != structure)
    {
      structure = next;
      if (now) rebuild();
      else
        rebuildTimer = 0.12;
    }
    for (element in elements) element.place();
  }

  function clearScene():Void
  {
    for (sprite in scene.members.copy()) sprite?.destroy();
    scene.clear();
    elements.resize(0);
    galaxies.resize(0);
    dancers.resize(0);
  }

  function rebuild():Void
  {
    rebuildTimer = -1;
    clearScene();
    cameraY = 0;
    switch (editor.menu)
    {
      case 'title':
        buildTitle(editor.data);
      case 'main-menu':
        buildMainMenu(editor.data);
      case 'story-menu':
        buildStory(editor.data);
      default:
    }
    for (element in elements) element.place();
  }

  function put(sprite:FlxSprite):FlxSprite
  {
    scene.add(sprite);
    return sprite;
  }

  function makeText(x:Float, y:Float, width:Float, text:String, size:Int, color:FlxColor, ?align:FlxTextAlign):FlxText
  {
    final result:FlxText = new FlxText(x, y, width, text, size);
    result.setFormat(funkin.assets.Paths.font('ui/fonts/VCR OSD Mono'), size, color, align ?? LEFT);
    return result;
  }

  static function imageExists(key:String):Bool
  {
    return key.length > 0 && funkin.assets.Assets.exists(funkin.assets.Paths.image(key, false).toString());
  }

  public static function framesOf(key:String):Null<FlxAtlasFrames>
  {
    if (!imageExists(key)) return null;
    try
    {
      return funkin.assets.Assets.getSparrowAtlas(funkin.assets.Paths.image(key));
    }
    catch (_:Dynamic)
    {
      return null;
    }
  }

  function missing(name:String):FlxSprite
  {
    final text:FlxText = makeText(0, 0, 0, name.length > 0 ? '$name\nwas not found' : 'Choose a picture', 26, 0xFFFF6B6B, CENTER);
    text.borderStyle = OUTLINE;
    text.borderColor = FlxColor.BLACK;
    return text;
  }

  function buildGalaxy():Void
  {
    final space:FunkinSprite = new FunkinSprite().makeSolidColor(GAME_WIDTH, GAME_HEIGHT, FlxColor.WHITE);
    final shader:GalaxyShader = new GalaxyShader(GAME_WIDTH, GAME_HEIGHT);
    space.shader = shader;
    galaxies.push(shader);
    put(space);
  }

  function buildTitle(data:Dynamic):Void
  {
    put(new FunkinSprite().makeSolidColor(GAME_WIDTH, GAME_HEIGHT, MenuData.color(data, 'backgroundColor', FlxColor.BLACK)));
    final background:String = MenuData.string(data, 'backgroundImage', '');
    if (imageExists(background))
    {
      final image:FunkinSprite = new FunkinSprite().loadTexture(background);
      image.setGraphicSize(GAME_WIDTH, GAME_HEIGHT);
      image.updateHitbox();
      put(image);
    }
    else if (MenuData.galaxy(data)) buildGalaxy();

    final logo:Dynamic = MenuData.object(data, 'logo');
    final logoFrames:Null<FlxAtlasFrames> = framesOf(MenuData.string(logo, 'image', ''));
    final logoSprite:FunkinSprite = new FunkinSprite();
    if (logoFrames != null)
    {
      logoSprite.frames = logoFrames;
      logoSprite.animation.addByPrefix('bump', MenuData.string(logo, 'animation', 'logo bumpin'), 24, false);
      logoSprite.animation.play('bump');
      dancers.push(_ -> logoSprite.animation.play('bump', true));
    }
    addTitlePart('logo', logoFrames != null ? logoSprite : missing(MenuData.string(logo, 'image', '')));

    final gf:Dynamic = MenuData.object(data, 'girlfriend');
    final gfFrames:Null<FlxAtlasFrames> = framesOf(MenuData.string(gf, 'image', ''));
    final gfSprite:FunkinSprite = new FunkinSprite();
    if (gfFrames != null)
    {
      final prefix:String = MenuData.string(gf, 'animation', 'gfDance');
      gfSprite.frames = gfFrames;
      gfSprite.animation.addByIndices('danceLeft', prefix, MenuData.ints(gf, 'danceLeft', [0]), '', 24, false);
      gfSprite.animation.addByIndices('danceRight', prefix, MenuData.ints(gf, 'danceRight', [0]), '', 24, false);
      gfSprite.animation.play('danceLeft');
      dancers.push(left -> gfSprite.animation.play(left ? 'danceRight' : 'danceLeft'));
    }
    addTitlePart('girlfriend', gfFrames != null ? gfSprite : missing(MenuData.string(gf, 'image', '')));

    var enter:FunkinSprite = new FunkinSprite();
    try
    {
      enter.loadTextureAtlas('ui/title/title-screen-text' #if mobile + '-mobile' #end, {cacheOnLoad: true});
      enter.anim.addByFrameLabel('idle', 'Idle', 24);
      enter.animation.play('idle');
    }
    catch (_:Dynamic)
    {
      enter = new FunkinSprite().makeSolidColor(1000, 90, 0x66FFFFFF);
    }
    addTitlePart('enterText', enter);
  }

  function addTitlePart(part:String, sprite:FlxSprite):Void
  {
    put(sprite);
    elements.push({
      part: part,
      sprite: sprite,
      moves: true,
      resizes: true,
      place: () ->
      {
        final target:Dynamic = MenuData.object(editor.data, part);
        final scale:Float = MenuData.float(target, 'scale', 1);
        if (scale > 0) sprite.scale.set(scale, scale);
        sprite.updateHitbox();
        sprite.setPosition(MenuData.float(target, 'x', 0), MenuData.float(target, 'y', 0));
        sprite.alpha = MenuData.bool(target, 'visible', true) ? 1 : 0.2;
      }
    });
  }

  function buildMainMenu(data:Dynamic):Void
  {
    final galaxy:Bool = MenuData.galaxy(data);
    final modern:Bool = MenuData.bool(data, 'modern', true);
    if (galaxy) buildGalaxy();
    else
      put(new FunkinSprite().makeSolidColor(GAME_WIDTH, GAME_HEIGHT, FlxColor.BLACK));

    final wanted:String = MenuData.string(data, 'background', '');
    final key:String = imageExists(wanted) ? wanted : 'ui/main-menu/menu-bg';
    if (imageExists(key))
    {
      final bg:FunkinSprite = new FunkinSprite().loadTexture(key);
      bg.setGraphicSize(Std.int(GAME_WIDTH * 1.2));
      bg.updateHitbox();
      bg.alpha = galaxy ? MenuData.float(data, 'backgroundAlpha', 0.4) : 1;
      put(bg);
      elements.push({
        part: '',
        sprite: bg,
        place: () -> bg.setPosition((GAME_WIDTH - bg.width) / 2, (GAME_HEIGHT - bg.height) / 2 - cameraY * 0.17)
      });
    }

    if (modern)
    {
      final grid:FlxBackdrop = new FlxBackdrop(FlxGridOverlay.createGrid(80, 80, 160, 160, true, 0x18FFFFFF, 0x00000000));
      grid.velocity.set(22, 16);
      grid.alpha = MenuData.float(data, 'gridAlpha', galaxy ? 0.5 : 1);
      put(grid);
      final edgeWidth:Int = Std.int(GAME_WIDTH * 0.3);
      final edge:FlxColor = galaxy ? 0xAA12052C : 0x99000000;
      put(FlxGradient.createGradientFlxSprite(edgeWidth, GAME_HEIGHT, [edge, 0x00000000], 1, 0));
      put(FlxGradient.createGradientFlxSprite(edgeWidth, GAME_HEIGHT, [0x00000000, edge], 1, 0)).x = GAME_WIDTH - edgeWidth;
    }

    final items:Array<Dynamic> = MenuData.array(data, 'items');
    for (index => item in items) if (MenuParts.isShown(item)) addButton(index, item, modern);

    if (!modern) return;
    final bar:Int = 64;
    put(FlxGradient.createGradientFlxSprite(GAME_WIDTH, bar, [0x00000000, 0xB0000000, 0xD0000000], 1, 90)).y = GAME_HEIGHT - bar;
    final chosen:Null<Dynamic> = items[editor.selectedItem];
    if (chosen == null) return;
    final about:String = MenuData.string(chosen, 'description', MainMenuState.DEFAULT_DESCRIPTIONS.get(MenuData.string(chosen, 'id', '')) ?? '');
    if (about.length == 0) return;
    final line:FunkinSprite = new FunkinSprite(GAME_WIDTH * 0.3, GAME_HEIGHT - bar + 18);
    line.makeSolidColor(Std.int(GAME_WIDTH * 0.4), 2, MenuData.color(data, 'accentColor', 0xFFFD719B));
    line.alpha = 0.8;
    put(line);
    final text:FlxText = makeText(GAME_WIDTH * 0.2, GAME_HEIGHT - bar + 24, GAME_WIDTH * 0.6, about, 20, FlxColor.WHITE, CENTER);
    text.borderStyle = OUTLINE;
    text.borderColor = FlxColor.BLACK;
    text.borderSize = 1.5;
    put(text);
  }

  function placeOf(index:Int):Int
  {
    final items:Array<Dynamic> = MenuData.array(editor.data, 'items');
    var place:Int = 0;
    for (i in 0...(index < 0 ? items.length : index)) if (MenuParts.isShown(items[i])) place++;
    return place;
  }

  function addButton(index:Int, item:Dynamic, modern:Bool):Void
  {
    final selected:Bool = index == editor.selectedItem;
    final id:String = MenuData.string(item, 'id', '');
    final frames:Null<FlxAtlasFrames> = framesOf(MenuData.string(item, 'image', ''));
    var sprite:FlxSprite = new FunkinSprite();
    if (frames != null)
    {
      sprite.frames = frames;
      sprite.animation.addByPrefix('play', '$id ${selected ? 'selected' : 'idle'}', 24, true);
      if (sprite.animation.getByName('play') == null) sprite = missing('The animation "$id idle"');
      else
        sprite.animation.play('play');
    }
    else
      sprite = missing(MenuData.string(item, 'image', ''));
    if (modern && !selected) sprite.alpha = 0.55;
    put(sprite);
    elements.push({
      part: MenuParts.ITEM + index,
      sprite: sprite,
      moves: true,
      place: () ->
      {
        final data:Dynamic = editor.data;
        final count:Int = placeOf(-1);
        final spacing:Float = MenuData.float(data, 'spacing', 160);
        final scale:Float = Math.max(0.01, MenuData.float(data, 'scale', 1)) * (modern ? (selected ? 1.05 : 0.88) : 1);
        final middle:Float = (GAME_HEIGHT - spacing * (count - 1)) / 2 + spacing * placeOf(index);
        sprite.scale.set(scale, scale);
        sprite.updateHitbox();
        if (selected)
        {
          cameraY = middle + sprite.frameHeight * 0.5 * scale - GAME_HEIGHT / 2;
          for (element in elements) if (element.part == '') element.place();
        }
        final scrolled:Float = (spacing * placeOf(editor.selectedItem) + (GAME_HEIGHT - spacing * (count - 1)) / 2 - GAME_HEIGHT / 2) * MenuData.float(data, 'scrollY', 0.4);
        sprite.setPosition(MenuData.float(data, 'x', GAME_WIDTH / 2) - sprite.width / 2, middle - sprite.height / 2 - scrolled);
      }
    });
  }

  function buildStory(data:Dynamic):Void
  {
    final galaxy:Bool = MenuData.galaxy(data);
    if (galaxy) buildGalaxy();
    else
      put(new FunkinSprite().makeSolidColor(GAME_WIDTH, GAME_HEIGHT, FlxColor.BLACK));

    final level:Null<Level> = LevelRegistry.instance.fetchEntry('week1') ?? LevelRegistry.instance.fetchEntry(Constants.DEFAULT_LEVEL);
    final week:FunkinSprite = new FunkinSprite(0, StoryConsole.TOP_HEIGHT);
    week.makeSolidColor(GAME_WIDTH, StoryConsole.CONSOLE_TOP - StoryConsole.TOP_HEIGHT, level?.getBackgroundColor() ?? Constants.DEFAULT_COLOR_STORY_LEVEL);
    week.alpha = galaxy ? MenuData.float(data, 'backgroundAlpha', 0.32) : 1;
    put(week);
    elements.push({part: 'screen', sprite: week, place: () -> {}});

    if (MenuData.bool(data, 'pattern', true))
    {
      final size:Int = 160;
      final bitmap:BitmapData = new BitmapData(size, size, true, FlxColor.TRANSPARENT);
      for (y in 0...size) for (x in 0...size) if (((x + y) % 80) < 26) bitmap.setPixel32(x, y, 0xFF000000);
      final stripes:FlxBackdrop = new FlxBackdrop(bitmap);
      stripes.alpha = MenuData.float(data, 'patternAlpha', 0.08);
      stripes.velocity.set(24, 12);
      put(stripes);
    }

    final console:Array<FunkinSprite> = [];
    for (glow in new StoryConsole(data, sprite -> console.push(sprite)).build(GAME_WIDTH, GAME_HEIGHT, 24)) glow.alpha = 0.86;
    console.sort((a, b) -> a.zIndex - b.zIndex);
    for (sprite in console) put(sprite);
    final panel:FlxSprite = new FlxSprite(0, StoryConsole.CONSOLE_TOP);
    panel.makeGraphic(1, 1, FlxColor.TRANSPARENT);
    panel.setSize(GAME_WIDTH, GAME_HEIGHT - StoryConsole.CONSOLE_TOP);
    put(panel);
    elements.push({part: 'console', sprite: panel, place: () -> {}});

    final center:Float = GAME_WIDTH / 2;
    final label:String = MenuData.string(data, 'tracksLabel', 'TRACKS:');
    final tracks:FlxText = makeText(54, 548, 280, '$label\nBopeebo\nFresh\nDad Battle', 26, FlxColor.WHITE);
    tracks.addFormat(new FlxTextFormat(MenuData.color(data, 'tracksColor', 0xFFE55777)), 0, label.length);
    put(tracks);
    elements.push({part: 'text', sprite: tracks, place: () -> {}});
    final score:FlxText = makeText(GAME_WIDTH - 354, 500, 320, MenuData.string(data, 'highScoreLabel', 'HIGH SCORE'), 22, MenuData.color(data, 'labelColor', 0xFFB8B5D6), CENTER);
    put(score);
    elements.push({part: 'text', sprite: score, place: () -> {}});
    put(makeText(GAME_WIDTH - 354, 530, 320, '123456', 36, FlxColor.WHITE, CENTER));
    put(makeText(center - StoryConsole.SCREEN_HALF + 28, 678, 0, '1 / 7', 18, MenuData.color(data, 'counterColor', 0xFF8A87AD)));
    put(makeText(center - StoryConsole.NOTCH_HALF + 70, 22, StoryConsole.NOTCH_HALF * 2 - 140, level?.getTitle() ?? 'LEVEL 1', 40, FlxColor.WHITE, CENTER));
    if (level != null) buildWeek(level);
  }

  function buildWeek(level:Level):Void
  {
    try
    {
      final title:LevelTitle = new LevelTitle(0, 0, level);
      title.fitInto(400, 150);
      title.setPosition(GAME_WIDTH / 2 - 40 - title.width / 2, 612 - title.height / 2);
      title.targetY = title.y;
      put(title);
    }
    catch (_:Dynamic) {}
    final difficulty:FunkinSprite = StoryConsole.makeDifficulty(Constants.DEFAULT_DIFFICULTY);
    difficulty.setPosition(1086 - difficulty.width / 2, 660 - difficulty.height / 2);
    put(difficulty);
    final arrows:Null<FlxAtlasFrames> = framesOf('ui/story-mode/arrows');
    if (arrows == null) return;
    for (arrow in [{name: 'right', angle: -90.0, x: 465.0 + 380, y: 548.0}, {name: 'right', angle: 90.0, x: 465.0 + 380, y: 676.0}, {name: 'left', angle: 0.0, x: 942.0, y: 660.0}, {name: 'right', angle: 0.0, x: 1230.0, y: 660.0}])
    {
      final sprite:FunkinSprite = new FunkinSprite();
      sprite.frames = arrows;
      sprite.animation.addByPrefix('idle', '${arrow.name}Idle0');
      sprite.animation.play('idle');
      sprite.angle = arrow.angle;
      sprite.setPosition(arrow.x - sprite.width / 2, arrow.y - sprite.height / 2);
      put(sprite);
    }
  }

  public static function introAt(steps:Array<Dynamic>, beat:Int):Null<{lines:Array<String>, newgrounds:Bool}>
  {
    final ordered:Array<Dynamic> = steps.copy();
    haxe.ds.ArraySort.sort(ordered, (a, b) -> Std.int(MenuData.float(a, 'beat', 0) - MenuData.float(b, 'beat', 0)));
    var lines:Array<String> = [];
    var newgrounds:Bool = false;
    for (step in ordered)
    {
      if (MenuData.float(step, 'beat', 0) > beat) break;
      switch (MenuData.string(step, 'action', 'add'))
      {
        case 'create': lines = MenuData.strings(step, 'text');
        case 'add': lines = lines.concat(MenuData.strings(step, 'text'));
        case 'clear': lines = [];
        case 'newgrounds': newgrounds = true;
        case 'hideNewgrounds': newgrounds = false;
        case 'skip': return null;
        default:
      }
    }
    return {lines: lines, newgrounds: newgrounds};
  }

  function showIntro():Void
  {
    final shown = introBeat < 0 || editor.menu != 'title' ? null : introAt(MenuData.array(editor.data, 'intro'), introBeat);
    final key:String = shown == null ? '' : '${shown.newgrounds}|${shown.lines.join('|')}';
    intro.visible = shown != null;
    if (key == shownIntro) return;
    shownIntro = key;
    for (member in intro.members.copy()) member?.destroy();
    intro.clear();
    if (shown == null) return;
    intro.add(new FunkinSprite().makeSolidColor(GAME_WIDTH, GAME_HEIGHT, FlxColor.BLACK));
    for (index => line in shown.lines)
    {
      final text:AtlasText = new AtlasText(0, 0, line.replace('{random1}', 'random text').replace('{random2}', 'and its end'), AtlasFont.BOLD);
      text.x = (GAME_WIDTH - text.width) / 2;
      text.y = index * 60 + 200;
      intro.add(text);
    }
    if (shown.newgrounds && imageExists('ui/title/newgrounds-logo'))
    {
      final logo:FunkinSprite = new FunkinSprite().loadTexture('ui/title/newgrounds-logo');
      logo.setGraphicSize(Std.int(logo.width * 0.8));
      logo.updateHitbox();
      logo.setPosition((GAME_WIDTH - logo.width) / 2, GAME_HEIGHT * 0.52);
      intro.add(logo);
    }
  }

  override public function update(elapsed:Float):Void
  {
    if (rebuildTimer >= 0)
    {
      rebuildTimer -= elapsed;
      if (rebuildTimer < 0) rebuild();
    }
    showIntro();
    super.update(elapsed);
    for (galaxy in galaxies) galaxy.update(elapsed);
    beatTimer += elapsed;
    if (beatTimer >= BEAT)
    {
      beatTimer = beatTimer % BEAT;
      danceLeft = !danceLeft;
      for (dancer in dancers) dancer(danceLeft);
    }
    handleMouse();
    paint();
  }

  function elementAt(px:Float, py:Float):Null<MenuElement>
  {
    final x:Float = menuX(px);
    final y:Float = menuY(py);
    var index:Int = elements.length;
    while (--index >= 0)
    {
      final element:MenuElement = elements[index];
      final sprite:FlxSprite = element.sprite;
      if (element.part != '' && x >= sprite.x && x <= sprite.x + sprite.width && y >= sprite.y && y <= sprite.y + sprite.height) return element;
    }
    return null;
  }

  public function sizeOf(part:String):Null<{width:Float, height:Float}>
  {
    for (element in elements)
      if (element.part == part && element.resizes == true) return {width: element.sprite.width, height: element.sprite.height};
    return null;
  }

  function selectedElement():Null<MenuElement>
  {
    for (element in elements) if (element.part == editor.part) return element;
    return null;
  }

  function handleMouse():Void
  {
    final px:Float = FlxG.mouse.gameX;
    final py:Float = FlxG.mouse.gameY;
    if (drag == NOTHING)
    {
      hovered = '';
      if (!covers(px, py) || !editor.canUsePreview(px, py)) return;
      #if FLX_MOUSE
      if (FlxG.mouse.wheel != 0) zoomBy(FlxG.mouse.wheel > 0 ? 1.15 : 1 / 1.15, px, py);
      #end
      if (FlxG.mouse.justPressedMiddle || FlxG.mouse.justPressedRight || (FlxG.mouse.justPressed && FlxG.keys.pressed.SPACE)) start(PAN, px, py);
      else if (introBeat < 0)
      {
        final under:Null<MenuElement> = elementAt(px, py);
        hovered = under?.part ?? '';
        if (FlxG.mouse.justPressed) press(px, py, under);
      }
      return;
    }
    final held:Bool = FlxG.mouse.pressed || FlxG.mouse.pressedMiddle || FlxG.mouse.pressedRight;
    if (held)
    {
      switch (drag)
      {
        case PRESSED:
          if (Math.abs(px - pressX) + Math.abs(py - pressY) > 5) drag = selectedElement()?.moves == true ? MOVE : PAN;
        case PAN:
          panX -= (px - lastX) / camView.zoom;
          panY -= (py - lastY) / camView.zoom;
          limitPan();
        case MOVE:
          dragPart(px, py);
        case RESIZE:
          resizePart(px, py);
        default:
      }
      lastX = px;
      lastY = py;
      return;
    }
    if (drag == MOVE || drag == RESIZE) editor.finishDrag();
    drag = NOTHING;
    guides = [];
  }

  function start(kind:PreviewDrag, px:Float, py:Float):Void
  {
    drag = kind;
    pressX = lastX = px;
    pressY = lastY = py;
  }

  function press(px:Float, py:Float, under:Null<MenuElement>):Void
  {
    final current:Null<MenuElement> = selectedElement();
    if (current?.resizes == true)
    {
      final sprite:FlxSprite = current.sprite;
      final cornerX:Float = screenX(sprite.x + sprite.width);
      final cornerY:Float = screenY(sprite.y + sprite.height);
      if (Math.abs(px - cornerX) <= HANDLE + 2 && Math.abs(py - cornerY) <= HANDLE + 2)
      {
        start(RESIZE, px, py);
        startScale = MenuData.float(editor.target(), 'scale', 1);
        startDistance = Math.max(1, distance(sprite, px, py));
        return;
      }
    }
    if (under == null)
    {
      editor.choosePart('screen');
      start(PAN, px, py);
      return;
    }
    editor.choosePart(under.part);
    start(PRESSED, px, py);
    final target:Dynamic = MenuParts.itemIndex(under.part) >= 0 ? editor.data : editor.target();
    startX = MenuData.float(target, 'x', 0);
    startY = MenuParts.itemIndex(under.part) >= 0 ? MenuData.float(target, 'spacing', 160) : MenuData.float(target, 'y', 0);
  }

  function distance(sprite:FlxSprite, px:Float, py:Float):Float
  {
    final dx:Float = menuX(px) - sprite.x;
    final dy:Float = menuY(py) - sprite.y;
    return Math.sqrt(dx * dx + dy * dy);
  }

  function dragPart(px:Float, py:Float):Void
  {
    final element:Null<MenuElement> = selectedElement();
    if (element == null) return;
    var x:Float = startX + (px - pressX) / camView.zoom;
    var y:Float = startY + (py - pressY) / camView.zoom;
    final item:Int = MenuParts.itemIndex(element.part);
    if (item >= 0)
    {
      dragButton(item, x, (py - pressY) / camView.zoom);
      return;
    }
    if (FlxG.keys.pressed.SHIFT)
    {
      x = Math.round(x / GRID) * GRID;
      y = Math.round(y / GRID) * GRID;
      guides = [];
    }
    else if (!FlxG.keys.pressed.ALT)
    {
      final stuck = stick(element, x, y);
      x = stuck.x;
      y = stuck.y;
    }
    else
      guides = [];
    editor.changePart('place', target ->
    {
      target.x = Math.round(x);
      target.y = Math.round(y);
    }, true);
    editor.setStatus('X ${Math.round(x)}, Y ${Math.round(y)}');
  }

  function dragButton(index:Int, x:Float, moved:Float):Void
  {
    final count:Int = placeOf(-1);
    final steps:Float = (placeOf(index) - (count - 1) / 2) - (placeOf(editor.selectedItem) - (count - 1) / 2) * MenuData.float(editor.data, 'scrollY', 0.4);
    var toX:Float = x;
    guides = [];
    if (!FlxG.keys.pressed.ALT && Math.abs(toX - GAME_WIDTH / 2) < STICK / camView.zoom)
    {
      toX = GAME_WIDTH / 2;
      guides.push({x1: toX, y1: 0, x2: toX, y2: GAME_HEIGHT});
    }
    var spacing:Float = startY;
    if (Math.abs(steps) > 0.2 && Math.abs(moved) > 4 / camView.zoom) spacing = Math.max(0, Math.round((startY + moved / steps) / (FlxG.keys.pressed.SHIFT ? GRID : 1)) * (FlxG.keys.pressed.SHIFT ? GRID : 1));
    editor.change('place', () ->
    {
      editor.data.x = Math.round(toX);
      editor.data.spacing = spacing;
    }, true);
    editor.setStatus('Center X ${Math.round(toX)}, space $spacing');
  }

  function resizePart(px:Float, py:Float):Void
  {
    final element:Null<MenuElement> = selectedElement();
    if (element == null) return;
    final raw:Float = startScale * distance(element.sprite, px, py) / startDistance;
    final step:Float = FlxG.keys.pressed.SHIFT ? 0.1 : 0.01;
    final scale:Float = Math.max(0.05, Math.round(raw / step) * step);
    editor.changePart('scale', target -> target.scale = Math.round(scale * 1000) / 1000, true);
    editor.setStatus('Size ${EditorUI.formatNumber(scale, 2)}');
  }

  function stick(element:MenuElement, x:Float, y:Float):{x:Float, y:Float}
  {
    guides = [];
    final reach:Float = STICK / camView.zoom;
    final linesX:Array<Float> = [0, GAME_WIDTH / 2, GAME_WIDTH];
    final linesY:Array<Float> = [0, GAME_HEIGHT / 2, GAME_HEIGHT];
    for (other in elements)
    {
      if (other == element || other.moves != true) continue;
      for (share in [0, 0.5, 1])
      {
        linesX.push(other.sprite.x + other.sprite.width * share);
        linesY.push(other.sprite.y + other.sprite.height * share);
      }
    }
    var toX:Float = x;
    var toY:Float = y;
    var bestX:Float = reach;
    var bestY:Float = reach;
    var guideX:Float = Math.NaN;
    var guideY:Float = Math.NaN;
    for (share in [0.5, 0, 1])
    {
      for (line in linesX)
      {
        final gap:Float = line - (x + element.sprite.width * share);
        if (Math.abs(gap) >= bestX) continue;
        bestX = Math.abs(gap);
        toX = x + gap;
        guideX = line;
      }
      for (line in linesY)
      {
        final gap:Float = line - (y + element.sprite.height * share);
        if (Math.abs(gap) >= bestY) continue;
        bestY = Math.abs(gap);
        toY = y + gap;
        guideY = line;
      }
    }
    if (!Math.isNaN(guideX)) guides.push({x1: guideX, y1: 0, x2: guideX, y2: GAME_HEIGHT});
    if (!Math.isNaN(guideY)) guides.push({x1: 0, y1: guideY, x2: GAME_WIDTH, y2: guideY});
    return {x: toX, y: toY};
  }

  function outline(sprite:FlxSprite, thickness:Float, color:FlxColor):Void
  {
    canvas.frame(screenX(sprite.x), screenY(sprite.y), sprite.width * camView.zoom, sprite.height * camView.zoom, thickness, color);
  }

  function paint():Void
  {
    canvas.begin();
    canvas.frame(screenX(0), screenY(0), GAME_WIDTH * camView.zoom, GAME_HEIGHT * camView.zoom, 1, 0xFF4A5468);
    if (!showGuides || introBeat >= 0) return;
    for (guide in guides) canvas.line(screenX(guide.x1), screenY(guide.y1), screenX(guide.x2), screenY(guide.y2), 1.5, GUIDE_COLOR);
    for (element in elements)
    {
      if (element.part == '') continue;
      if (element.part == editor.part && (element.moves == true || editor.menu == 'story-menu')) outline(element.sprite, 2, SELECTED_COLOR);
      else if (element.part == hovered && element.moves == true) outline(element.sprite, 1.5, HOVER_COLOR);
    }
    final current:Null<MenuElement> = selectedElement();
    if (current?.resizes != true) return;
    final x:Float = screenX(current.sprite.x + current.sprite.width);
    final y:Float = screenY(current.sprite.y + current.sprite.height);
    canvas.rect(x - HANDLE / 2, y - HANDLE / 2, HANDLE, HANDLE, SELECTED_COLOR);
  }

  override public function destroy():Void
  {
    clearScene();
    super.destroy();
  }
}
#end
