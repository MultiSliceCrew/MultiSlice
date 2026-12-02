package funkin.ui.options;

class GraphicsMenu extends PreferencesMenu
{
  override function createPrefItems():Void
  {
    createPrefItemCheckbox('FPS Boost',
      'When enabled, the game runs faster: stages use low quality, mods skip shaders and smoothing, and memory is cleaned less often.',
      function(value:Bool):Void
      {
        Preferences.fpsBoost = value;
      }, Preferences.fpsBoost);
    createFramerateItems();
    createGraphicsItems();
  }
}
