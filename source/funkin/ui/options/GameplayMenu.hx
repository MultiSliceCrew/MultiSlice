package funkin.ui.options;

import funkin.audio.FunkinSound;
import funkin.save.Save;
import funkin.ui.Prompt.ButtonStyle;
import funkin.ui.TextMenuList.TextMenuItem;
import funkin.ui.transition.Transition;

class GameplayMenu extends Page<OptionsState.OptionsMenuPageName>
{
  var items:TextMenuList;

  var prompt:Null<Prompt> = null;

  var busy:Bool = false;

  var practiceItem:Null<TextMenuItem> = null;

  var botplayItem:Null<TextMenuItem> = null;

  public function new()
  {
    super();

    add(items = new TextMenuList());

    practiceItem = createItem(practiceLabel(), togglePracticeMode, true);
    botplayItem = createItem(botplayLabel(), toggleBotplayMode, true);
    createItem('SAVE GAME', saveGame);
    #if android
    createItem('SAVE FOLDER', changeSaveFolder);
    #end
    createItem('LOAD GAME', loadGame);
    createItem('EXIT', exit);
  }

  function createItem(name:String, callback:Void->Void, fireInstantly:Bool = false):TextMenuItem
  {
    var item:TextMenuItem = items.createItem(0, 100 + items.length * 100, name, BOLD, callback);
    item.fireInstantly = fireInstantly;
    item.screenCenter(X);
    return item;
  }

  function practiceLabel():String
  {
    return 'PRACTICE MODE: ' + (Preferences.practiceMode ? 'ON' : 'OFF');
  }

  function togglePracticeMode():Void
  {
    if (busy) return;
    Preferences.practiceMode = !Preferences.practiceMode;
    if (practiceItem != null)
    {
      practiceItem.setItem(practiceLabel());
      practiceItem.screenCenter(X);
    }
  }

  function botplayLabel():String
  {
    return 'BOTPLAY MODE: ' + (Preferences.botplayMode ? 'ON' : 'OFF');
  }

  function toggleBotplayMode():Void
  {
    if (busy) return;
    Preferences.botplayMode = !Preferences.botplayMode;
    if (botplayItem != null)
    {
      botplayItem.setItem(botplayLabel());
      botplayItem.screenCenter(X);
    }
  }

  function saveGame():Void
  {
    writeSave(false);
  }

  function changeSaveFolder():Void
  {
    writeSave(true);
  }

  function writeSave(chooseFolder:Bool):Void
  {
    if (busy) return;
    busy = true;
    Save.saveGameToFile(function(path:String):Void
    {
      busy = false;
      openMessagePrompt('Game saved!');
    }, function():Void
    {
      busy = false;
    }, chooseFolder);
  }

  function loadGame():Void
  {
    if (busy) return;
    openConfirmPrompt('This will overwrite\nALL your save data.\nAre you sure?', 'Load', function():Void
    {
      busy = true;
      Save.loadGameFromFile(function():Void
      {
        busy = false;
        FunkinSound.playOnce(Paths.sound('ui/main-menu/confirm-menu'));
        Transition.switchState(() -> new InitState(), {
          assetQuery: Transition.NO_ASSETS,
          transition: None
        });
      }, function(error:String):Void
      {
        busy = false;
        openMessagePrompt(error);
      }, function():Void
      {
        busy = false;
      });
    });
  }

  override function update(elapsed:Float):Void
  {
    enabled = (prompt == null && !busy);
    super.update(elapsed);
  }

  override function set_enabled(value:Bool):Bool
  {
    items.enabled = value;
    return super.set_enabled(value);
  }

  function openMessagePrompt(text:String):Void
  {
    showPrompt(text, Ok, null);
  }

  function openConfirmPrompt(text:String, yesText:String, onYes:Void->Void):Void
  {
    showPrompt(text, Custom(yesText, 'Cancel'), onYes);
  }

  function showPrompt(text:String, style:ButtonStyle, onYes:Null<Void->Void>):Void
  {
    if (prompt != null) return;

    final newPrompt:Prompt = new Prompt(text, style);
    newPrompt.create();
    newPrompt.createBgFromMargin(100, 0xFFFAFD6D);
    newPrompt.back.scrollFactor.set(0, 0);
    FlxG.state.add(newPrompt);
    prompt = newPrompt;
    codex.currentPage.enabled = false;

    final closePrompt:Void->Void = function():Void
    {
      codex.currentPage.enabled = true;
      newPrompt.close();
      newPrompt.destroy();
      prompt = null;
    };

    newPrompt.onYes = function():Void
    {
      closePrompt();
      if (onYes != null) onYes();
    };

    newPrompt.onNo = closePrompt;
  }
}
