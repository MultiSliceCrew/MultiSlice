package funkin.ui.options;

import flixel.FlxCamera;
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.FlxG;
import flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup;
import flixel.math.FlxPoint;
import funkin.ui.AtlasText.AtlasFont;
import funkin.ui.Page;
import funkin.graphics.FunkinCamera;
import funkin.graphics.FunkinSprite;
import funkin.ui.TextMenuList.TextMenuItem;
import funkin.ui.options.items.CheckboxPreferenceItem;
import funkin.ui.options.items.NumberPreferenceItem;
import funkin.ui.options.items.EnumPreferenceItem;
import funkin.ui.debug.FunkinDebugDisplay.DebugDisplayMode;
#if FEATURE_TOUCH_CONTROLS
import funkin.touch.ui.FunkinBackButton;
import funkin.touch.input.ControlsHandler;
import funkin.touch.ui.FunkinHitbox.FunkinHitboxControlSchemes;
import funkin.util.TouchUtil;
import funkin.util.SwipeUtil;
#end
import funkin.util.HapticUtil;
import lime.ui.WindowVSyncMode;
import funkin.util.WindowUtil;
import funkin.util.WindowUtil.NVIDIAReflex;

class PreferencesMenu extends Page<OptionsState.OptionsMenuPageName>
{
  var items:TextMenuList;
  var preferenceItems:FlxTypedSpriteGroup<FlxSprite>;
  var preferenceDesc:Array<String> = [];
  var preferenceNames:Array<String> = [];
  var itemDesc:FlxText;
  var itemDescBox:FunkinSprite;
  var menuCamera:FlxCamera;
  var hudCamera:FlxCamera;
  var camFollow:FlxObject;

  public function new()
  {
    super();

    menuCamera = new FunkinCamera('prefMenu');
    FlxG.cameras.add(menuCamera, false);
    menuCamera.bgColor = 0x0;

    hudCamera = new FlxCamera();
    FlxG.cameras.add(hudCamera, false);
    hudCamera.bgColor = 0x0;

    camera = menuCamera;

    add(items = new TextMenuList());
    add(preferenceItems = new FlxTypedSpriteGroup<FlxSprite>());

    add(itemDescBox = new FunkinSprite());
    itemDescBox.cameras = [hudCamera];

    add(itemDesc = new FlxText(0, 0, 1180, null, 32));
    itemDesc.cameras = [hudCamera];

    createPrefItems();
    translateItems();
    createPrefDescription();

    camFollow = new FlxObject(FlxG.width / 2, 0, 140, 70);

    menuCamera.follow(camFollow, null, 0.085);
    var margin = 160;
    menuCamera.deadzone.set(0, margin, menuCamera.width, menuCamera.height - margin * 2);
    menuCamera.minScrollY = 0;

    items.onChange.add(function(selected)
    {
      itemDesc.text = describe(items.selectedIndex);
    });

    extension.language.Language.onChange.add(onLanguageChange);

    #if FEATURE_TOUCH_CONTROLS
    var backButton:FunkinBackButton = new FunkinBackButton(FlxG.width - 230, FlxG.height - 200, exit, 1.0);
    add(backButton);
    #end
  }

  public function restoreSelection(index:Int):Void
  {
    if (index < 0 || index >= items.length) return;
    items.selectItem(index);
    itemDesc.text = describe(index);
    camFollow.y = items.selectedItem.y;
    menuCamera.snapToTarget();
  }

  /**
   * Create the description for preferences.
   */
  function createPrefDescription():Void
  {
    itemDescBox.makeSolidColor(1, 1, FlxColor.BLACK);
    itemDescBox.alpha = 0.6;
    itemDesc.setFormat(funkin.assets.Paths.font('ui/fonts/VCR OSD Mono'), 32, FlxColor.WHITE, FlxTextAlign.CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
    itemDesc.borderSize = 3;

    // Update the text.
    itemDesc.text = describe(items.selectedIndex);
    itemDesc.screenCenter();
    itemDesc.y += 270;

    var textWidth = Math.max(itemDesc.fieldWidth, itemDesc.textField.textWidth);
    var boxWidth = Std.int(Math.ceil(textWidth + 20));
    var boxHeight = Std.int(Math.ceil(itemDesc.height + 25));

    itemDescBox.setGraphicSize(boxWidth, boxHeight);
    itemDescBox.updateHitbox();
    itemDescBox.setPosition(itemDesc.x + (itemDesc.width - itemDescBox.width) / 2, itemDesc.y - 10);
  }

  /**
   * Create the menu items for each of the preferences.
   */
  function createFramerateItems():Void
  {
    // disable on mobile and web since it barely has any effect
    #if !(mobile || web)
    createPrefItemEnum('VSync', "When enabled, the game attempts to match the framerate with your monitor's refresh rate.", [
      "Off" => WindowVSyncMode.OFF,
      "On" => WindowVSyncMode.ON,
      #if !lime_bgfx
      "Adaptive" => WindowVSyncMode.ADAPTIVE,
      #end
    ], function(key:String, value:WindowVSyncMode):Void
    {
      trace("Setting vsync mode to " + key);
      Preferences.vsyncMode = value;
    }, switch (Preferences.vsyncMode)
      {
        case WindowVSyncMode.OFF:
          "Off";
        case WindowVSyncMode.ON:
          "On";
        case WindowVSyncMode.ADAPTIVE:
          "Adaptive";
      });
    #if lime_bgfx
    if (WindowUtil.supportsReflex())
    {
      createPrefItemEnum(
        'Low Latency',
        'Toggles NVIDIA Reflex Low Latency to sync the CPU and GPU in order of reducing input latency.\nBoost also keeps GPU clocks high under light loads.',
        [
          "Disabled" => NVIDIAReflex.OFF,
          "Enabled" => NVIDIAReflex.ON,
          "Boost" => NVIDIAReflex.BOOST,
        ],
        function(key:String, value:NVIDIAReflex):Void
        {
          Preferences.nvReflex = value;
        },
        switch (Preferences.nvReflex)
        {
          case NVIDIAReflex.ON:
            "Enabled";
          case NVIDIAReflex.BOOST:
            "Boost";
          default:
            "Disabled";
        }
      );
    }
    #end
    #end
    #if !web
    createPrefItemCheckbox(
      'Unlocked Framerate',
      'When enabled, the framerate is unlocked.\nIgnores the FPS cap. Warning: May cause instability!',
      function(value:Bool):Void
      {
        Preferences.unlockedFramerate = value;
      },
      Preferences.unlockedFramerate
    );
    createPrefItemNumber(
      'FPS',
      'The maximum framerate that the game targets.\nThis setting is mutually exclusive with Unlocked Framerate.',
      function(value:Float)
      {
        Preferences.framerate = Std.int(value);
      },
      null,
      Preferences.framerate,
      30,
      #if mobile 240 #else 500 #end,
      5,
      0
    );
    #end
  }

  function createGraphicsItems():Void
  {
    createPrefItemCheckbox('Low Quality', 'When enabled, stages and mods skip heavy decorations to run faster.', function(value:Bool):Void
    {
      Preferences.lowQuality = value;
    }, Preferences.lowQuality);
    createPrefItemCheckbox('Shaders', 'When disabled, mods cannot use shaders. Helps on weak devices.', function(value:Bool):Void
    {
      Preferences.shaders = value;
    }, Preferences.shaders);
    createPrefItemCheckbox('Antialiasing', 'When disabled, sprites made by mods are not smoothed, which is faster.', function(value:Bool):Void
    {
      Preferences.antialiasing = value;
    }, Preferences.antialiasing);
    #if lime_bgfx
    if (Preferences.getAvailableRenderers().length > 2)
    {
      createPrefItemEnum(
        'Renderer',
        'Which render backend the game should run on. Requires a restart.\nCurrently running ${Preferences.getRendererName(lime.graphics.bgfx.BGFX.getRendererType())}',
        [for (name in Preferences.getAvailableRendererNames()) name => name],
        function(key:String, value:String):Void
        {
          Preferences.renderer = value;
        },
        Preferences.renderer
      );
    }
    #end
    #if FEATURE_DEBUG_DISPLAY
    // note: technically we can do DebugDisplayMode.Advanced => DebugDisplayMode.Advanced, etc. here, but that's a bit headache inducing.
    createPrefItemEnum('Debug Display', 'When enabled, FPS and other debug stats are displayed.', [
      "Advanced" => DebugDisplayMode.Advanced,
      "Audio" => DebugDisplayMode.Audio,
      "System" => DebugDisplayMode.System,
      "Simple" => DebugDisplayMode.Simple,
      "Off" => DebugDisplayMode.Off
    ], (key:String, value:DebugDisplayMode) ->
      {
        Preferences.debugDisplay = value;
      }, Preferences.debugDisplay);
    createPrefItemPercentage('Debug Display BG', "Adjust the debug display's background opacity.", function(value:Int):Void
    {
      Preferences.debugDisplayBGOpacity = value;
    }, Preferences.debugDisplayBGOpacity);
    #end
  }

  function createPrefItems():Void
  {
    var languageValues:Map<String, String> = [for (option in Translations.LANGUAGES) option.label => option.code];
    languageValues.set(Translations.systemLabel(), Translations.SYSTEM);
    var languageItem = createPrefItemEnum('Language', 'Changes the language of the menus. System follows the language of your device.', languageValues,
      function(key:String, value:String):Void
      {
        if (Preferences.language == value) return;
        Preferences.language = value;
      }, Preferences.language == Translations.SYSTEM ? Translations.systemLabel() : Translations.labelOf(Translations.currentCode()));
    languageItem.keyFormatter = null;
    languageItem.setOrder([Translations.systemLabel()].concat([for (option in Translations.LANGUAGES) option.label]));

    #if FEATURE_NAUGHTYNESS
    createPrefItemCheckbox('Naughtyness', 'When enabled, raunchy content (such as swearing, etc.) is displayed.', function(value:Bool):Void
    {
      Preferences.naughtyness = value;
    }, Preferences.naughtyness);
    #end
    createPrefItemCheckbox('Downscroll', 'When enabled, notes move downwards toward the strumline at the bottom of the screen.', function(value:Bool):Void
    {
      Preferences.downscroll = value;
    }, Preferences.downscroll,
      #if FEATURE_TOUCH_CONTROLS ControlsHandler.hasExternalInputDevice
      || Preferences.controlsScheme != FunkinHitboxControlSchemes.Arrows
      #end);
    createPrefItemCheckbox('Middlescroll', 'When enabled, your notes are centered on the screen and the opponent notes are hidden.', function(value:Bool):Void
    {
      Preferences.middlescroll = value;
    }, Preferences.middlescroll,
      #if FEATURE_TOUCH_CONTROLS ControlsHandler.hasExternalInputDevice
      || Preferences.controlsScheme != FunkinHitboxControlSchemes.Arrows
      #end);
    createPrefItemCheckbox('Opponent Notes', 'When enabled, the opponent notes and strumline are shown.', function(value:Bool):Void
    {
      Preferences.opponentNotes = value;
    }, Preferences.opponentNotes);
    createPrefItemCheckbox('Ghost Tapping', 'When enabled, pressing a direction with no notes to hit does not count as a miss.', function(value:Bool):Void
    {
      Preferences.ghostTapping = value;
    }, Preferences.ghostTapping);
    createPrefItemCheckbox('Modcharts', 'When enabled, songs with a modchart move and transform the notes.', function(value:Bool):Void
    {
      Preferences.modcharts = value;
    }, Preferences.modcharts);
    createPrefItemPercentage('Hitsound Volume', 'Plays a low latency hitsound when you hit a note. 0% turns it off.', function(value:Int):Void
    {
      Preferences.hitsoundVolume = value;
      funkin.audio.CalibratedAudio.playHitsound(value / 100);
    }, Preferences.hitsoundVolume);
    createPrefItemPercentage('Music Volume', 'Volume of the songs and menu music.', function(value:Int):Void
    {
      Preferences.musicVolume = value;
    }, Preferences.musicVolume);
    createPrefItemPercentage('Vocals Volume', 'Volume of the singing in songs.', function(value:Int):Void
    {
      Preferences.vocalsVolume = value;
    }, Preferences.vocalsVolume);
    createPrefItemPercentage('SFX Volume', 'Volume of menu sounds, misses and other effects.', function(value:Int):Void
    {
      Preferences.sfxVolume = value;
      funkin.audio.FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu'), 0.6);
    }, Preferences.sfxVolume);
    createPrefItemCheckbox('Disable Reset Key', 'When enabled, the reset key does nothing during songs.', function(value:Bool):Void
    {
      Preferences.noReset = value;
    }, Preferences.noReset);
    createPrefItemPercentage('Stick Dead Zone', 'How far a controller stick moves before it counts. Raise it if notes press by themselves.', function(value:Int):Void
    {
      Preferences.stickDeadZone = value;
    }, Preferences.stickDeadZone, 5, 60);
    createPrefItemCheckbox('Stick Diagonals', 'When enabled, pushing a stick diagonally presses two arrows at once.', function(value:Bool):Void
    {
      Preferences.stickDiagonals = value;
    }, Preferences.stickDiagonals);
    #if FEATURE_BLUETOOTH
    createPrefItemCheckbox('Bluetooth Controllers', 'When enabled, a popup lets you connect Bluetooth controllers found nearby.', function(value:Bool):Void
    {
      Preferences.bluetoothControllers = value;
      funkin.util.BluetoothControllers.setEnabled(value);
    }, Preferences.bluetoothControllers);
    #end
    #if mobile
    createPrefItemEnum('Resolution', 'Lower resolutions save performance and battery, Native gives the best visuals.', [
      "Performance" => Preferences.RENDER_SCALE_PERFORMANCE,
      "Balanced" => Preferences.RENDER_SCALE_BALANCED,
      "Quality" => Preferences.RENDER_SCALE_QUALITY,
      "Native" => Preferences.RENDER_SCALE_NATIVE,
    ], function(key:String, value:Int):Void
    {
      Preferences.renderScale = value;
    }, switch (Preferences.renderScale)
      {
        case Preferences.RENDER_SCALE_PERFORMANCE:
          "Performance";
        case Preferences.RENDER_SCALE_BALANCED:
          "Balanced";
        case Preferences.RENDER_SCALE_QUALITY:
          "Quality";
        default:
          "Native";
      });
    #end
    createPrefItemEnum('Auto Save', 'How often your progress is saved while you play. Progress is also saved when you switch screens or leave the game.', [
      "Off" => 0,
      "1 Minute" => 1,
      "2 Minutes" => 2,
      "5 Minutes" => 5,
      "10 Minutes" => 10,
    ], function(key:String, value:Int):Void
    {
      funkin.save.AutoSave.intervalMinutes = value;
    }, switch (funkin.save.AutoSave.intervalMinutes)
      {
        case 0: "Off";
        case 1: "1 Minute";
        case 5: "5 Minutes";
        case 10: "10 Minutes";
        default: "2 Minutes";
      });
    createPrefItemCheckbox('Auto Save Indicator', 'When enabled, a small "Saved" text shows in the corner after each auto save.', function(value:Bool):Void
    {
      funkin.save.AutoSave.showIndicator = value;
    }, funkin.save.AutoSave.showIndicator);
    createPrefItemCheckbox('Check for Updates', 'When enabled, the main menu tells you when a new MultiSlice version is out.', function(value:Bool):Void
    {
      funkin.util.updates.UpdateManager.autoCheck = value;
    }, funkin.util.updates.UpdateManager.autoCheck);
    createPrefItemCheckbox('Beta Updates', 'When enabled, test versions are offered too. They can have more bugs.', function(value:Bool):Void
    {
      funkin.util.updates.UpdateManager.beta = value;
    }, funkin.util.updates.UpdateManager.beta);
    createPrefItemCheckbox('Anti-Crash', 'When enabled, most errors are caught and the game returns to the menu instead of closing.', function(value:Bool):Void
    {
      Preferences.antiCrash = value;
    }, Preferences.antiCrash);
    createPrefItemCheckbox('Subtitles', 'When enabled, subtitles appear during some songs and cutscenes.', function(value:Bool):Void
    {
      Preferences.subtitles = value;
    }, Preferences.subtitles);
    #if !mobile
    createPrefItemCheckbox('Pause on Unfocus', 'When enabled, the game automatically pauses when losing focus.', function(value:Bool):Void
    {
      Preferences.autoPause = value;
    }, Preferences.autoPause);
    createPrefItemCheckbox('Launch in Fullscreen', 'When enabled, the game automatically starts up in fullscreen mode.', function(value:Bool):Void
    {
      Preferences.autoFullscreen = value;
    }, Preferences.autoFullscreen);
    #end

    #if FEATURE_SCREENSHOTS
    createPrefItemCheckbox('Hide Mouse', 'When enabled, the mouse is hidden while taking a screenshot.', function(value:Bool):Void
    {
      Preferences.shouldHideMouse = value;
    }, Preferences.shouldHideMouse);
    createPrefItemCheckbox('Fancy Preview', 'When enabled, a preview is shown after taking a screenshot.', function(value:Bool):Void
    {
      Preferences.fancyPreview = value;
    }, Preferences.fancyPreview);
    createPrefItemCheckbox('Preview on Save', 'When enabled, the preview is only shown after a screenshot is saved.', function(value:Bool):Void
    {
      Preferences.previewOnSave = value;
    }, Preferences.previewOnSave);
    #end

    #if FEATURE_DISCORD_RPC
    createPrefItemCheckbox('Discord RPC', 'Toggles Discord RPC.', function(value:Bool):Void
    {
      Preferences.enabledDiscordRPC = value;
    }, Preferences.enabledDiscordRPC);
    if (funkin.api.discord.DiscordClient.instance.socialSdk)
    {
      createPrefItemCheckbox('Discord Account', 'Connect your Discord account so your friends see what you are playing.', function(value:Bool):Void
      {
        if (value) funkin.api.discord.DiscordClient.instance.signIn();
        else
          funkin.api.discord.DiscordClient.instance.signOut();
      }, hxdiscord_rpc.DiscordEvents.authorized);
    }
    #end
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);

    // Positions the camera to the selected item.
    if (items != null) camFollow.y = items.selectedItem.y;

    // Indent the selected item.
    items.forEach(function(daItem:TextMenuItem)
    {
      var thyOffset:Int = 0;
      // Initializing thy text width (if thou text present)
      var thyTextWidth:Int = 0;
      switch (Type.typeof(daItem))
      {
        case TClass(CheckboxPreferenceItem):
          thyTextWidth = 0;
          thyOffset = 0;
        case TClass(EnumPreferenceItem):
          thyTextWidth = cast(daItem, EnumPreferenceItem<Dynamic>).lefthandText.getWidth();
          thyOffset = 0 + thyTextWidth - 75;
        case TClass(NumberPreferenceItem):
          thyTextWidth = cast(daItem, NumberPreferenceItem).lefthandText.getWidth();
          thyOffset = 0 + thyTextWidth - 75;
        default:
          // Huh?
      }

      if (items.selectedItem == daItem)
      {
        thyOffset += 150;
      }
      else
      {
        thyOffset += 120;
      }

      daItem.x = thyOffset + funkin.ui.FullScreenScaleMode.gameNotchSize.x;
    });
  }

  // - Preference item creation methods -
  // Should be moved into a separate PreferenceItems class but you can't access PreferencesMenu.items and PreferencesMenu.preferenceItems from outside.

  /**
   * Creates a pref item that works with booleans
   * @param onChange Gets called every time the player changes the value; use this to apply the value
   * @param defaultValue The value that is loaded in when the pref item is created (usually your Preferences.settingVariable)
   */
  function createPrefItemCheckbox(prefName:String, prefDesc:String, onChange:Bool->Void, defaultValue:Bool, available:Bool = true):Void
  {
    var checkbox:CheckboxPreferenceItem = new CheckboxPreferenceItem(
      funkin.ui.FullScreenScaleMode.gameNotchSize.x,
      120 * (items.length - 1 + 1),
      defaultValue,
      available
    );

    items.createItem(0, (120 * items.length) + 30, prefName, AtlasFont.BOLD, function()
    {
      var value = !checkbox.currentValue;
      onChange(value);
      checkbox.currentValue = value;
    }, false, available);

    preferenceItems.add(checkbox);
    preferenceDesc.push(prefDesc);
    preferenceNames.push(prefName);
  }

  /**
   * Creates a pref item that works with general numbers
   * @param onChange Gets called every time the player changes the value; use this to apply the value
   * @param valueFormatter Will get called every time the game needs to display the float value; use this to change how the displayed value looks
   * @param defaultValue The value that is loaded in when the pref item is created (usually your Preferences.settingVariable)
   * @param min Minimum value (example: 0)
   * @param max Maximum value (example: 10)
   * @param step The value to increment/decrement by (default = 0.1)
   * @param precision Rounds decimals up to a `precision` amount of digits (ex: 4 -> 0.1234, 2 -> 0.12)
   */
  function createPrefItemNumber(prefName:String,
    prefDesc:String,
    onChange:Float->Void,
    ?valueFormatter:Float->String,
    defaultValue:Float,
    min:Float,
    max:Float,
    step:Float = 0.1,
    precision:Int):Void
  {
    var item = new NumberPreferenceItem(
      funkin.ui.FullScreenScaleMode.gameNotchSize.x,
      (120 * items.length) + 30,
      prefName,
      defaultValue,
      min,
      max,
      step,
      precision,
      onChange,
      valueFormatter
    );
    items.addItem(prefName, item);
    preferenceItems.add(item.lefthandText);
    preferenceDesc.push(prefDesc);
    preferenceNames.push(prefName);
  }

  /**
   * Creates a pref item that works with number percentages
   * @param onChange Gets called every time the player changes the value; use this to apply the value
   * @param defaultValue The value that is loaded in when the pref item is created (usually your Preferences.settingVariable)
   * @param min Minimum value (default = 0)
   * @param max Maximum value (default = 100)
   */
  function createPrefItemPercentage(prefName:String, prefDesc:String, onChange:Int->Void, defaultValue:Int, min:Int = 0, max:Int = 100):Void
  {
    var newCallback = function(value:Float)
    {
      onChange(Std.int(value));
    };
    var formatter = function(value:Float)
    {
      return '${value}%';
    };
    var item = new NumberPreferenceItem(
      funkin.ui.FullScreenScaleMode.gameNotchSize.x,
      (120 * items.length) + 30,
      prefName,
      defaultValue,
      min,
      max,
      10,
      0,
      newCallback,
      formatter
    );
    items.addItem(prefName, item);
    preferenceItems.add(item.lefthandText);
    preferenceDesc.push(prefDesc);
    preferenceNames.push(prefName);
  }

  /**
   * Creates a pref item that works with enums
   * @param values Maps enum values to display strings _(ex: `NoteHitSoundType.PingPong => "Ping pong"`)_
   * @param onChange Gets called every time the player changes the value; use this to apply the value
   * @param defaultValue The value that is loaded in when the pref item is created (usually your Preferences.settingVariable)
   */
  function createPrefItemEnum<T>(prefName:String, prefDesc:String, values:Map<String, T>, onChange:String->T->Void, defaultKey:String):EnumPreferenceItem<T>
  {
    var item = new EnumPreferenceItem<T>(funkin.ui.FullScreenScaleMode.gameNotchSize.x, (120 * items.length) + 30, prefName, values, defaultKey, onChange);
    item.keyFormatter = Translations.prefValue;
    items.addItem(prefName, item);
    preferenceItems.add(item.lefthandText);
    preferenceDesc.push(prefDesc);
    preferenceNames.push(prefName);
    return item;
  }

  function describe(index:Int):String
  {
    if (index < 0 || index >= preferenceDesc.length) return '';
    return Translations.prefDesc(preferenceNames[index], preferenceDesc[index]);
  }

  function translateItems():Void
  {
    for (i in 0...items.length)
    {
      var item:TextMenuItem = items.members[i];
      if (item == null || item.label == null || i >= preferenceNames.length) continue;
      item.label.text = Translations.prefName(preferenceNames[i]);
      item.width = item.label.width;
      item.height = item.label.height;
    }
  }

  function onLanguageChange(_):Void
  {
    translateItems();
    createPrefDescription();
  }

  override function destroy():Void
  {
    extension.language.Language.onChange.remove(onLanguageChange);
    super.destroy();
  }

  override function exit():Void
  {
    camFollow.setPosition(640, 30);
    menuCamera.snapToTarget();
    super.exit();
  }
}
