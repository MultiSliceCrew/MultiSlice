package funkin.ui.options;

#if FEATURE_NEWGROUNDS
import funkin.api.newgrounds.NewgroundsClient;
#end
import funkin.save.Save;
#if FEATURE_GOOGLE_DRIVE
import funkin.api.drive.DriveSync;
#end
import funkin.ui.transition.Transition;

class SaveDataMenu extends Page<OptionsState.OptionsMenuPageName>
{
  var items:TextMenuList;

  public function new()
  {
    super();

    add(items = new TextMenuList());

    createItem("CLEAR SAVE DATA", openSaveDataPrompt);

    #if FEATURE_NEWGROUNDS
    if (NewgroundsClient.instance.isLoggedIn())
    {
      createItem("LOAD FROM NG", function()
      {
        openConfirmPrompt(
          "This will overwrite
        \nALL your save data.
        \nAre you sure?",
          "Overwrite",
          () -> Save.loadFromNewgrounds(() -> FlxG.switchState(() -> new funkin.InitState()))
        );
      });

      createItem("SAVE TO NG", function()
      {
        openConfirmPrompt("This will overwrite
        \nALL save data saved
        \non NG. Are you sure?", "Overwrite", function()
        {
          Save.saveToNewgrounds();
        });
      });

      createItem("CLEAR NG SAVE DATA", function()
      {
        openConfirmPrompt("This will delete
        \nALL save data saved
        \non NG. Are you sure?", "Delete", function()
        {
          funkin.api.newgrounds.NGSaveSlot.instance.clear();
        });
      });
    }
    #end

    #if FEATURE_GOOGLE_DRIVE
    if (DriveSync.configured) createDriveItems();
    #end

    createItem("EXIT", exit);
    layoutItems();
  }

  function layoutItems():Void
  {
    final top:Float = 100;
    final spacing:Float = Math.min(100, (FlxG.height - top - 40) / Math.max(1, items.length));
    final scale:Float = Math.min(1, spacing / 90);
    for (i in 0...items.length)
    {
      final item = items.members[i];
      item.scale.set(scale, scale);
      item.updateHitbox();
      item.y = top + i * spacing;
      item.screenCenter(X);
    }
  }

  #if FEATURE_GOOGLE_DRIVE
  static inline final DRIVE_SIGN_IN:String = "DRIVE SIGN IN";
  static inline final DRIVE_SIGN_OUT:String = "DRIVE SIGN OUT";

  function createDriveItems():Void
  {
    if (DriveSync.signedIn) createItem(DRIVE_SIGN_OUT, driveSignOut);
    else
      createItem(DRIVE_SIGN_IN, driveSignIn);

    createItem("DRIVE SAVE BACKUP", () -> requireDrive(() -> openConfirmPrompt("This will replace
        \nthe save backup
        \non Google Drive.
        \nAre you sure?", "Backup", () -> runDrive("Backing up
        \nyour save...", done -> DriveSync.backupSave(done), "Save backed up
        \nto Google Drive"))));

    createItem("DRIVE SAVE RESTORE", () -> requireDrive(() -> openConfirmPrompt("This will overwrite
        \nALL your save data.
        \nAre you sure?", "Overwrite", () -> runDrive("Restoring
        \nyour save...", done -> DriveSync.restoreSave(done), null, () -> FlxG.switchState(() -> new funkin.InitState())))));

    createItem("DRIVE MODS BACKUP", () -> requireDrive(() -> openConfirmPrompt("This will upload
        \nyour mods folder
        \nto Google Drive.
        \nContinue?", "Upload", () -> runDrive("Zipping mods...", done -> DriveSync.backupMods(driveProgress, done), "Mods backed up
        \nto Google Drive"))));

    createItem("DRIVE MODS RESTORE", () -> requireDrive(() -> openConfirmPrompt("This will download
        \nyour mods from
        \nGoogle Drive.
        \nContinue?", "Download", () -> runDrive("Downloading
        \nmods...", done -> DriveSync.restoreMods(driveProgress, done), "Mods restored
        \nfrom Google Drive"))));
  }

  function requireDrive(action:Void->Void):Void
  {
    if (DriveSync.signedIn) action();
    else
      openMessage("Sign in to
        \nGoogle Drive first");
  }

  function driveSignIn():Void
  {
    if (prompt != null) return;
    openStatus("Asking Google...", true);
    DriveSync.signIn(code ->
    {
      openStatus('Go to\n${code.verificationUrl}\nand enter\n${code.userCode}', true);
      #if mobile
      funkin.util.WindowUtil.openURL(code.verificationUrl);
      #end
    }, error ->
    {
      closeStatus();
      if (error != null)
      {
        openMessage("Sign in failed
        \n" + shorten(error));
        return;
      }
      items.resetItem(DRIVE_SIGN_IN, DRIVE_SIGN_OUT, driveSignOut);
      layoutItems();
      openMessage("Signed in to
        \nGoogle Drive");
    });
  }

  function driveSignOut():Void
  {
    openConfirmPrompt("Sign out of
        \nGoogle Drive?", "Sign out", () -> DriveSync.signOut(() ->
      {
        items.resetItem(DRIVE_SIGN_OUT, DRIVE_SIGN_IN, driveSignIn);
        layoutItems();
      }));
  }

  function driveProgress(index:Int, total:Int, name:String):Void
  {
    if (prompt != null) prompt.setText('${index + 1}/$total\n${shorten(name)}');
  }

  function runDrive(status:String, task:(Null<String>->Void)->Void, ?success:String, ?onSuccess:Void->Void):Void
  {
    openStatus(status, false);
    task(error ->
    {
      closeStatus();
      if (error != null) openMessage(shorten(error));
      else if (onSuccess != null) onSuccess();
      else if (success != null) openMessage(success);
    });
  }

  function shorten(text:String):String
  {
    return text.length > 60 ? text.substr(0, 57) + "..." : text;
  }

  function openStatus(text:String, cancellable:Bool):Void
  {
    closeStatus();
    prompt = new Prompt(text, cancellable ? Custom("Cancel", null) : None);
    prompt.create();
    prompt.createBgFromMargin(100, 0xFFFAFD6D);
    prompt.back.scrollFactor.set(0, 0);
    FlxG.state.add(prompt);
    codex.currentPage.enabled = false;
    if (cancellable) prompt.onYes = () ->
    {
      DriveSync.cancelSignIn();
      closeStatus();
    };
  }

  function closeStatus():Void
  {
    if (prompt == null) return;
    codex.currentPage.enabled = true;
    prompt.close();
    prompt.destroy();
    prompt = null;
  }

  function openMessage(text:String):Void
  {
    closeStatus();
    prompt = new Prompt(text, Ok);
    prompt.create();
    prompt.createBgFromMargin(100, 0xFFFAFD6D);
    prompt.back.scrollFactor.set(0, 0);
    FlxG.state.add(prompt);
    codex.currentPage.enabled = false;
    prompt.onYes = closeStatus;
    prompt.onNo = closeStatus;
  }
  #end

  function createItem(name:String, callback:Void->Void, fireInstantly = false)
  {
    var item = items.createItem(0, 100 + items.length * 100, name, BOLD, callback);
    item.fireInstantly = fireInstantly;
    item.screenCenter(X);
    return item;
  }

  override function update(elapsed:Float)
  {
    enabled = (prompt == null);
    super.update(elapsed);
  }

  override function set_enabled(value:Bool)
  {
    items.enabled = value;
    return super.set_enabled(value);
  }

  var prompt:Prompt;

  function openConfirmPrompt(text:String, yesText:String, onYes:Void->Void, ?groupToOpenOn:Null<flixel.group.FlxGroup>):Void
  {
    if (prompt != null) return;

    prompt = new Prompt(text, Custom(yesText, "Cancel"));
    prompt.create();
    prompt.createBgFromMargin(100, 0xFFFAFD6D);
    prompt.back.scrollFactor.set(0, 0);
    FlxG.state.add(prompt);
    // Disable page navigation while the prompt is open
    codex.currentPage.enabled = false;

    final closePrompt:() -> Void = () ->
    {
      codex.currentPage.enabled = true;
      prompt.close();
      prompt.destroy();
      prompt = null;
    };

    prompt.onYes = function()
    {
      closePrompt();

      onYes();
    };

    prompt.onNo = closePrompt;
  }

  public function openSaveDataPrompt()
  {
    openConfirmPrompt("This will delete
        \nALL your save data.
        \nAre you sure?
      ", "Delete", function()
    {
      // Clear the save data.
      Save.clearData();

      Transition.switchState(() -> new InitState(), {
        assetQuery: Transition.NO_ASSETS,
        transition: None
      });
    });
  }

  /**
   * True if this page has multiple options, excluding the exit option.
   * If false, there's no reason to ever show this page.
   */
  public function hasMultipleOptions():Bool
  {
    return items.length > 2;
  }
}
