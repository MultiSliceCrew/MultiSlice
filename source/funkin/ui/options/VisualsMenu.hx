package funkin.ui.options;

import funkin.ui.TextMenuList.TextMenuItem;

class VisualsMenu extends Page<OptionsState.OptionsMenuPageName>
{
  public static final LOADING_SCREENS:Array<String> = ['Funkay', 'Throbber', 'Black', 'None'];

  var items:TextMenuList;

  public static final STICKER_SPEEDS:Array<String> = ['Slower', 'Normal', 'Faster'];

  var loadingItem:Null<TextMenuItem> = null;

  var stickerItem:Null<TextMenuItem> = null;

  public function new()
  {
    super();

    add(items = new TextMenuList());

    loadingItem = createItem(loadingLabel(), () -> cycleLoadingScreen(1), true);
    stickerItem = createItem(stickerLabel(), () -> cycleStickerSpeed(1), true);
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

  function stickerLabel():String
  {
    return 'STICKERS: ' + Preferences.stickerSpeed.toUpperCase();
  }

  function cycleStickerSpeed(change:Int):Void
  {
    var index:Int = STICKER_SPEEDS.indexOf(Preferences.stickerSpeed);
    if (index < 0) index = 1;
    index = (index + change + STICKER_SPEEDS.length) % STICKER_SPEEDS.length;
    Preferences.stickerSpeed = STICKER_SPEEDS[index];
    if (stickerItem != null)
    {
      stickerItem.setItem(stickerLabel());
      stickerItem.screenCenter(X);
    }
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (!enabled) return;
    final change:Int = controls.UI_LEFT_P ? -1 : (controls.UI_RIGHT_P ? 1 : 0);
    if (change == 0) return;
    if (loadingItem != null && items.selectedItem == loadingItem) cycleLoadingScreen(change);
    else if (stickerItem != null && items.selectedItem == stickerItem) cycleStickerSpeed(change);
  }
}
