package funkin.assets.paths;

using StringTools;

@:nullSafety
class MovedAssets
{
  static final FILES:Map<String, String> = [
    'multi/images/mainmenu/online' => 'ui/main-menu/items/online',
    'multi/images/mobile/chessMobile' => 'ui/freeplay/chess-button',
    'multi/images/mobile/editorsButton' => 'ui/main-menu/editors-button',
    'multi/images/mobile/editorButton' => 'ui/main-menu/editor-button',
    'multi/images/mobile/screenshotButton' => 'ui/screenshot-button'
  ];

  static final FOLDERS:Array<{from:String, to:String}> = [
    {from: 'multi/images/bluetooth/controller-', to: 'ui/controllers/'},
    {from: 'multi/images/gamebanana/', to: 'ui/gamebanana/'},
    {from: 'multi/images/icons/', to: 'ui/icons/'},
    {from: 'multi/images/modchart/', to: 'ui/editors/modchart-editor/'},
    {from: 'multi/images/online/', to: 'ui/online/'},
    {from: 'multi/images/quickpanel/', to: 'ui/quick-panel/icons/'},
    {from: 'multi/images/versus/', to: 'ui/versus/'},
    {from: 'multi/languages/', to: 'languages/'}
  ];

  public static final ROOTS:Array<String> = ['multi'];

  public static function isOld(path:String):Bool
  {
    for (root in ROOTS)
      if (path.startsWith('$root/')) return true;
    return false;
  }

  public static function find(path:String):Null<String>
  {
    if (!isOld(path)) return null;
    final extension:String = haxe.io.Path.extension(path);
    final name:String = haxe.io.Path.withoutExtension(path);
    final file:Null<String> = FILES.get(name);
    if (file != null) return extension == '' ? file : '$file.$extension';
    for (folder in FOLDERS)
      if (path.startsWith(folder.from)) return folder.to + path.substr(folder.from.length);
    return null;
  }

  public static function findAsset(path:String):Null<String>
  {
    if (!path.startsWith('assets/')) return null;
    final moved:Null<String> = find(path.substr(7));
    return moved == null ? null : 'assets/$moved';
  }
}
