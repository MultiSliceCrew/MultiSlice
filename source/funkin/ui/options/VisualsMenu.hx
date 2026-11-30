package funkin.ui.options;

import funkin.ui.TextMenuList.TextMenuItem;

class VisualsMenu extends Page<OptionsState.OptionsMenuPageName>
{
  public static final LOADING_SCREENS:Array<String> = ['Funkay', 'Throbber', 'Black', 'None'];

  var items:TextMenuList;

  var loadingItem:Null<TextMenuItem> = null;

  public function new()
  {
    super();

    add(items = new TextMenuList());

    loadingItem = createItem(loadingLabel(), () -> cycleLoadingScreen(1), true);
    createItem('EXIT', exit);
  }

  function createItem(name:String, callback:Void->Void, fireInstantly:Bool = false):TextMenuItem
  {
    var item:TextMenuItem = items.createItem(0, 100 + items.length * 100, name, BOLD, callback);
    item.fireInstantly = fireInstantly;
    item.screenCenter(X);
    return item;
  }

  function loadingLabel():String
  {
    return 'LOADING SCREEN: ' + Preferences.loadingScreen.toUpperCase();
  }

  function cycleLoadingScreen(change:Int):Void
  {
    var index:Int = LOADING_SCREENS.indexOf(Preferences.loadingScreen);
    if (index < 0) index = 0;
    index = (index + change + LOADING_SCREENS.length) % LOADING_SCREENS.length;
    Preferences.loadingScreen = LOADING_SCREENS[index];
    if (loadingItem != null)
    {
      loadingItem.setItem(loadingLabel());
      loadingItem.screenCenter(X);
    }
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (!enabled || loadingItem == null || items.selectedItem != loadingItem) return;
    if (controls.UI_LEFT_P) cycleLoadingScreen(-1);
    if (controls.UI_RIGHT_P) cycleLoadingScreen(1);
  }
}
