package funkin.ui.options;

#if mobile
import funkin.touch.ui.FunkinHitbox.FunkinHitboxControlSchemes;
import funkin.util.HapticUtil;
import funkin.util.HapticUtil.HapticsMode;
#if android
import funkin.util.mobile.StorageUtil;
import funkin.util.mobile.StorageUtil.StorageType;
#end

class MobileOptionsMenu extends PreferencesMenu
{
  override function createPrefItems():Void
  {
    createPrefItemEnum('Hitbox Mode', 'Choose how the hitbox is laid out during gameplay.', [
      "Four Lanes" => FunkinHitboxControlSchemes.FourLanes,
      "Arrows" => FunkinHitboxControlSchemes.Arrows,
      "Two Thumbs (Triangles)" => FunkinHitboxControlSchemes.DoubleThumbTriangle,
      "Two Thumbs (Squares)" => FunkinHitboxControlSchemes.DoubleThumbSquare,
      "Two Thumbs (D-Pad)" => FunkinHitboxControlSchemes.DoubleThumbDPad
    ], function(key:String, value:FunkinHitboxControlSchemes):Void
    {
      Preferences.controlsScheme = value;
    }, switch (Preferences.controlsScheme)
      {
        case FunkinHitboxControlSchemes.Arrows: "Arrows";
        case FunkinHitboxControlSchemes.DoubleThumbTriangle: "Two Thumbs (Triangles)";
        case FunkinHitboxControlSchemes.DoubleThumbSquare: "Two Thumbs (Squares)";
        case FunkinHitboxControlSchemes.DoubleThumbDPad: "Two Thumbs (D-Pad)";
        default: "Four Lanes";
      });
    createPrefItemPercentage('Hitbox Opacity', 'How visible the hitbox is when you press it. 100% is the default look.', function(value:Int):Void
    {
      Preferences.hitboxOpacity = value;
    }, Preferences.hitboxOpacity, 0, 200);
    createPrefItemCheckbox('Invisible Hitbox', 'When enabled, the hitbox is hidden but still works.', function(value:Bool):Void
    {
      Preferences.invisibleHitbox = value;
    }, Preferences.invisibleHitbox);
    createPrefItemCheckbox('Invisible Pause Button', 'When enabled, the pause button is hidden but still works.', function(value:Bool):Void
    {
      Preferences.invisiblePauseButton = value;
    }, Preferences.invisiblePauseButton);
    #if FEATURE_CHART_EDITOR
    createPrefItemCheckbox('Chart Editor in Pause', 'When enabled, the pause menu shows an option to open the Chart Editor.', function(value:Bool):Void
    {
      Preferences.chartEditorInPause = value;
    }, Preferences.chartEditorInPause);
    #end
    #if (android && FEATURE_SCREENSHOTS)
    createPrefItemCheckbox('Screenshot Button', 'Shows a camera button in the top right corner.\nTap it to save a screenshot to the gallery, hold it to share one.', function(value:Bool):Void
    {
      Preferences.screenshotButton = value;
    }, Preferences.screenshotButton);
    #end
    #if android
    createPrefItemEnum('Volume Buttons', 'Game uses the FNF volume tray, System uses the phone volume bar.', [
      "Game" => "Game",
      "System" => "System"
    ], function(key:String, value:String):Void
    {
      Preferences.volumeButtons = value;
    }, Preferences.volumeButtons);
    #end
    #if FEATURE_HAPTICS
    createPrefItemEnum('Haptics', 'Choose where the phone vibrates.', [
      "All" => HapticsMode.ALL,
      "Notes Only" => HapticsMode.NOTES_ONLY,
      "Menus Only" => HapticsMode.MENUS_ONLY,
      "None" => HapticsMode.NONE
    ], function(key:String, value:HapticsMode):Void
    {
      Preferences.hapticsMode = value;
      HapticUtil.preview();
    }, switch (Preferences.hapticsMode)
      {
        case HapticsMode.NOTES_ONLY: "Notes Only";
        case HapticsMode.MENUS_ONLY: "Menus Only";
        case HapticsMode.NONE: "None";
        default: "All";
      });
    createPrefItemNumber('Haptics Intensity', 'How strong every vibration is.', function(value:Float):Void
    {
      Preferences.hapticsIntensityMultiplier = value;
      HapticUtil.preview();
    }, null, Preferences.hapticsIntensityMultiplier, 0.1, 5, 0.1, 1);
    createPrefItemEnum('Haptics Feel', 'Soft gives a smooth buzz, Sharp gives a short click.', [
      "Soft" => "Soft",
      "Normal" => "Normal",
      "Sharp" => "Sharp"
    ], function(key:String, value:String):Void
    {
      Preferences.hapticsFeel = value;
      HapticUtil.preview();
    }, Preferences.hapticsFeel);
    createPrefItemCheckbox('Hold Note Haptics', 'Vibrates while you hold long notes.', function(value:Bool):Void
    {
      Preferences.hapticsHoldNotes = value;
    }, Preferences.hapticsHoldNotes);
    createPrefItemCheckbox('Miss Haptics', 'Gives a longer buzz when you miss a note.', function(value:Bool):Void
    {
      Preferences.hapticsOnMiss = value;
    }, Preferences.hapticsOnMiss);
    createPrefItemCheckbox('Opponent Haptics', 'Gives a light tap when the opponent hits a note.', function(value:Bool):Void
    {
      Preferences.hapticsOpponent = value;
    }, Preferences.hapticsOpponent);
    #end
    createPrefItemCheckbox('Touch Cursor', 'When enabled, Kevin and Michael follow your fingers on the screen.', function(value:Bool):Void
    {
      Preferences.touchCursor = value;
    }, Preferences.touchCursor);
    createPrefItemEnum('Screen Style', 'Original keeps the 16:9 screen, Full fills the whole screen without stretching.', [
      "Original" => "Original",
      "Full" => "Full"
    ], function(key:String, value:String):Void
    {
      if (Preferences.screenStyle == value) return;
      Preferences.screenStyle = value;
      OptionsState.reopenPage = cast "mobileOptions";
      OptionsState.reopenIndex = items.selectedIndex;
      FlxG.switchState(() -> new OptionsState());
    }, Preferences.screenStyle == "Full" ? "Full" : "Original");
    #if android
    final storageTypes:Map<String, StorageType> = [];
    for (type in StorageUtil.availableTypes())
      storageTypes.set(type, type);
    storageTypes.set(StorageUtil.storageType, StorageUtil.storageType);
    createPrefItemEnum('Storage Type',
      'Where mods, charts and backups are kept. External uses the .MultiSlice folder. Now: ${StorageUtil.describe(StorageUtil.storageType)}', storageTypes,
      function(key:String, value:StorageType):Void
      {
        if (value != StorageUtil.storageType) StorageUtil.switchTo(value);
      }, Std.string(StorageUtil.storageType));
    #end
  }
}
#end
