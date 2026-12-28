package funkin.ui.debug;

#if FEATURE_HAXEUI
import haxe.ui.components.Button;
import haxe.ui.containers.HBox;
import haxe.ui.containers.VBox;
import haxe.ui.core.Component;

typedef EditorDockPage =
{
  title:String,
  icon:String,
  content:Component
}

/**
 * A panel at a side of an editor, with one page per tab.
 */
class EditorDock extends VBox
{
  public static inline final HEADER_HEIGHT:Float = 36;

  static inline final ICON_LETTERS:Int = 8;

  public var current(default, null):Int = -1;

  final pages:Array<EditorDockPage>;
  final tabs:Array<Button> = [];
  final body:VBox = new VBox();

  public function new(pages:Array<EditorDockPage>, width:Float)
  {
    super();
    this.pages = pages;
    this.width = width;
    styleNames = 'dock';

    final header:HBox = new HBox();
    header.styleNames = 'dockHeader';
    header.percentWidth = 100;
    header.height = HEADER_HEIGHT;
    var letters:Int = 0;
    for (page in pages)
      letters += page.title.length + ICON_LETTERS;
    for (index => page in pages)
    {
      final tab:Button = new Button();
      tab.allowFocus = false;
      tab.styleNames = 'dockTab';
      tab.percentWidth = 100 * (page.title.length + ICON_LETTERS) / letters;
      tab.percentHeight = 100;
      tab.text = page.title;
      tab.icon = EditorToolbar.picture(page.icon);
      tab.onClick = _ -> open(index);
      tabs.push(tab);
      header.addComponent(tab);
    }
    addComponent(header);

    body.percentWidth = 100;
    body.percentHeight = 100;
    addComponent(body);
    for (page in pages)
    {
      page.content.percentWidth = 100;
      page.content.percentHeight = 100;
      page.content.hidden = true;
      body.addComponent(page.content);
    }
    open(0);
  }

  public function open(index:Int):Void
  {
    if (index == current || index < 0 || index >= pages.length) return;
    current = index;
    for (i => page in pages)
    {
      page.content.hidden = i != index;
      if (i == index) tabs[i].addClass('dockTabOpen');
      else
        tabs[i].removeClass('dockTabOpen');
    }
  }
}
#end
