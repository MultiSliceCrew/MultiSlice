package funkin.ui.modmenu;

#if FEATURE_AUTO_INSTALL
import automodinstaller.AutoModInstaller;
import automodinstaller.FoundMod;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.graphics.FlxGraphic;
import flixel.group.FlxSpriteGroup;
import flixel.input.FlxPointers;
import flixel.input.gamepad.FlxGamepad;
import flixel.text.FlxText;
import flixel.ui.FlxPanel;
import flixel.util.FlxColor;
import funkin.assets.Paths;
import funkin.modding.install.AutoInstall;
import funkin.ui.gamebanana.GameBananaButton;
import funkin.ui.gamebanana.GameBananaTheme;
import openfl.display.BitmapData;

class AutoInstallCard extends FlxSpriteGroup
{
  public static final WIDTH:Float = 404;

  public static final HEIGHT:Float = 94;

  static final ICON:Int = 62;

  final panel:FlxPanel;

  final picture:FlxSprite;

  final title:FlxText;

  final message:FlxText;

  final track:FlxPanel;

  final bar:FlxPanel;

  final button:GameBananaButton;

  final restX:Float;

  final restY:Float;

  var shown:Float = 0;

  var pictureOf:Null<FoundMod> = null;

  var graphicOf:Null<FlxGraphic> = null;

  var action:Null<Void->Void> = null;

  var ratio:Float = 0;

  public function new(x:Float, y:Float)
  {
    super(x, y);
    restX = x;
    restY = y;
    panel = new FlxPanel(0, 0, WIDTH, HEIGHT, 16, GameBananaTheme.PANEL);
    panel.setBorder(2, GameBananaTheme.LINE);
    add(panel);
    picture = new FlxSprite(16, 14);
    add(picture);
    title = GameBananaTheme.text(92, 13, WIDTH - 92 - 124, 17, GameBananaTheme.TEXT, true);
    title.wordWrap = false;
    add(title);
    message = GameBananaTheme.text(92, 37, WIDTH - 92 - 118, 13, GameBananaTheme.MUTED);
    message.wordWrap = false;
    add(message);
    track = new FlxPanel(92, 64, WIDTH - 92 - 124, 8, 4, 0xFF0A0D14);
    add(track);
    bar = new FlxPanel(92, 64, WIDTH - 92 - 124, 8, 4, GameBananaTheme.YELLOW);
    add(bar);
    button = new GameBananaButton('card', WIDTH - 112, 24, 96, 46, 'Stop', 'close', true, 14);
    add(button);
    scrollFactor.set();
    visible = false;
    showPicture(null);
  }

  function showPicture(found:Null<FoundMod>):Void
  {
    if (found != null && pictureOf == found) return;
    pictureOf = found;
    graphicOf = null;
    final bytes:Null<haxe.io.Bytes> = found == null ? null : AutoInstall.installer?.icon(found);
    if (bytes != null)
    {
      try
      {
        final bitmap:Null<BitmapData> = BitmapData.fromBytes(openfl.utils.ByteArray.fromBytes(bytes));
        if (bitmap != null) graphicOf = FlxGraphic.fromBitmapData(bitmap, false, null, false);
      }
      catch (e:Dynamic) {}
    }
    final left:Float = picture.x;
    final top:Float = picture.y;
    if (graphicOf != null) picture.loadGraphic(graphicOf);
    else
      picture.loadGraphic(Paths.image('ui/mods/fallback-icon').toFlxGraphicAsset());
    picture.setGraphicSize(ICON, ICON);
    picture.updateHitbox();
    picture.setPosition(left, top);
    picture.antialiasing = picture.frameWidth > ICON;
  }

  function put(name:String, text:String, progress:Float, color:FlxColor, label:Null<String>, icon:String, run:Null<Void->Void>):Void
  {
    if (title.text != name)
    {
      title.text = name;
      title.ellipsis(WIDTH - 92 - 124);
    }
    if (message.text != text)
    {
      message.text = text;
      message.ellipsis(WIDTH - 92 - 118);
    }
    ratio = progress;
    track.visible = bar.visible = progress >= 0;
    bar.paint(color);
    button.visible = label != null;
    if (label != null)
    {
      button.setText(label);
      button.setIcon(icon);
    }
    action = run;
  }

  function choose():Bool
  {
    final installer:Null<AutoModInstaller> = AutoInstall.installer;
    if (installer == null) return false;
    final current:Null<FoundMod> = installer.current;
    if (current != null)
    {
      showPicture(current);
      final done:Float = installer.progress;
      put(current.title, '${current.updating ? 'Updating' : 'Installing'}  ${Math.round(done * 100)}%', done, GameBananaTheme.BLUE, 'Stop', 'close', () -> AutoInstall.stop(current));
      return true;
    }
    final next:Null<FoundMod> = AutoInstall.counting();
    if (next != null)
    {
      showPicture(next);
      final left:Float = next.startsIn;
      put(next.title, '${next.updating ? 'Updates' : 'Installs'} in ${Math.ceil(left)}', 1 - left / Math.max(0.1, installer.delay), GameBananaTheme.YELLOW, 'Stop', 'close',
        () -> AutoInstall.stop(next));
      return true;
    }
    if (!AutoInstall.recent()) return false;
    final result = AutoInstall.lastResult;
    if (result != null)
    {
      put(result.found.title, result.found.updating ? 'Updated' : 'Installed', 1, GameBananaTheme.GREEN, 'Undo', 'undo', AutoInstall.undoLast);
      return true;
    }
    final failure = AutoInstall.lastFailure;
    if (failure != null)
    {
      put(failure.found?.title ?? haxe.io.Path.withoutDirectory(failure.path), failure.reason, -1, GameBananaTheme.RED, 'Close', 'close', AutoInstall.dismiss);
      return true;
    }
    return false;
  }

  public function covers(pointX:Float, pointY:Float):Bool
  {
    return shown > 0.5 && pointX >= x && pointY >= y && pointX < x + WIDTH && pointY < y + HEIGHT;
  }

  public function overPointer():Bool
  {
    #if FLX_MOUSE
    if (covers(FlxG.mouse.viewX, FlxG.mouse.viewY)) return true;
    #end
    for (state in FlxPointers.list)
      if (covers(state.x, state.y) || covers(state.startX, state.startY)) return true;
    return false;
  }

  public function press():Bool
  {
    if (shown < 0.5 || !button.visible || action == null) return false;
    GameBananaTheme.playConfirm(0.4);
    final run:Void->Void = action;
    action = null;
    run();
    return true;
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    final wanted:Bool = choose();
    shown += ((wanted ? 1 : 0) - shown) * (1 - Math.exp(-12 * elapsed));
    if (Math.abs((wanted ? 1 : 0) - shown) < 0.004) shown = wanted ? 1 : 0;
    visible = shown > 0;
    if (!visible) return;
    setPosition(restX, restY + (1 - shown) * 60);
    alpha = shown;
    bar.fillAmount += (Math.max(0, Math.min(1, ratio)) - bar.fillAmount) * (1 - Math.exp(-14 * elapsed));
    if (!wanted) return;
    #if FLX_MOUSE
    button.focused = button.contains(FlxG.mouse.viewX, FlxG.mouse.viewY);
    #end
    final pad:Null<FlxGamepad> = FlxG.gamepads.lastActive;
    if (FlxG.keys.justPressed.DELETE || pad != null && pad.checkStatus(BACK, JUST_PRESSED))
    {
      press();
      return;
    }
    for (state in FlxPointers.list)
    {
      if (!state.justReleased || !covers(state.x, state.y)) continue;
      if (button.contains(state.x, state.y)) press();
      return;
    }
  }

  override function get_width():Float
  {
    return WIDTH;
  }

  override function get_height():Float
  {
    return HEIGHT;
  }
}
#end
