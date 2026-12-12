package funkin.ui.options;

class VisualsMenu extends PreferencesMenu
{
  public static final LOADING_SCREENS:Array<String> = ['Funkay', 'Throbber', 'Black', 'None'];

  public static final STICKER_SPEEDS:Array<String> = ['Slower', 'Normal', 'Faster'];

  override function createPrefItems():Void
  {
    createNoteItems();
    createHudItems();
    createEffectItems();
    createTransitionItems();
  }

  function createNoteItems():Void
  {
    createPrefItemCheckbox('Note Splashes', 'When enabled, a splash appears when you hit a note.', function(value:Bool):Void
    {
      Preferences.noteSplashes = value;
    }, Preferences.noteSplashes);
    createPrefItemPercentage('Splash Opacity', 'Opacity of the note splashes.', function(value:Int):Void
    {
      Preferences.splashOpacity = value;
    }, Preferences.splashOpacity);
    createPrefItemCheckbox('Hold Covers', 'When enabled, a glow covers the strum while you hold a long note.', function(value:Bool):Void
    {
      Preferences.holdCovers = value;
    }, Preferences.holdCovers);
    createPrefItemPercentage('Strumline Background', 'Show a semi-transparent background behind the strumline.', function(value:Int):Void
    {
      Preferences.strumlineBackgroundOpacity = value;
    }, Preferences.strumlineBackgroundOpacity);
  }

  function createHudItems():Void
  {
    createPrefItemCheckbox('Hide HUD', 'When enabled, the health bar, the icons and the score are hidden during songs.', function(value:Bool):Void
    {
      Preferences.hideHud = value;
    }, Preferences.hideHud);
    createPrefItemPercentage('Health Bar Opacity', 'Opacity of the health bar and the icons.', function(value:Int):Void
    {
      Preferences.healthBarOpacity = value;
    }, Preferences.healthBarOpacity);
    createPrefItemCheckbox('Icon Bop', 'When enabled, the health icons bounce to the beat.', function(value:Bool):Void
    {
      Preferences.iconBop = value;
    }, Preferences.iconBop);
    createPrefItemCheckbox('Legacy HUD', 'When enabled, the score text goes back to the old style on the right, showing only the score.',
      function(value:Bool):Void
      {
        Preferences.legacyHud = value;
      }, Preferences.legacyHud);
    createPrefItemCheckbox('Score Zoom', 'When enabled, the score bounces every time you hit a note.', function(value:Bool):Void
    {
      Preferences.scoreZoom = value;
    }, Preferences.scoreZoom);
    createPrefItemCheckbox('Rating Popups', 'When enabled, the rating and the combo appear every time you hit a note.', function(value:Bool):Void
    {
      Preferences.ratingPopups = value;
    }, Preferences.ratingPopups);
  }

  function createEffectItems():Void
  {
    createPrefItemCheckbox('Camera Zooms', 'When enabled, the camera bounces during songs.', function(value:Bool):Void
    {
      Preferences.zoomCamera = value;
    }, Preferences.zoomCamera);
    createPrefItemCheckbox('Flashing Lights', 'When disabled, flashing effects are dampened. Useful for people with photosensitive epilepsy.',
      function(value:Bool):Void
      {
        Preferences.flashingLights = value;
      }, Preferences.flashingLights);
  }

  function createTransitionItems():Void
  {
    createPrefItemCheckbox('Galaxy Menu', 'When enabled, the menus show the animated galaxy and warp between screens. Disable it to save battery on weaker devices.',
      function(value:Bool):Void
      {
        Preferences.galaxyMenu = value;
      }, Preferences.galaxyMenu);
    createPrefItemEnum('Loading Screen', 'The screen shown while songs and menus load.', [for (screen in LOADING_SCREENS) screen => screen],
      function(key:String, value:String):Void
      {
        Preferences.loadingScreen = value;
      }, LOADING_SCREENS.contains(Preferences.loadingScreen) ? Preferences.loadingScreen : LOADING_SCREENS[0]);
    createPrefItemEnum('Stickers', 'How fast the sticker transition plays between menus.', [for (speed in STICKER_SPEEDS) speed => speed],
      function(key:String, value:String):Void
      {
        Preferences.stickerSpeed = value;
      }, STICKER_SPEEDS.contains(Preferences.stickerSpeed) ? Preferences.stickerSpeed : 'Normal');
  }
}
