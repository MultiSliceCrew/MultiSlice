package funkin.ui.quickpanel;

import funkin.data.quickpanel.PanelData;
import funkin.ui.transition.Transition;

typedef EditorPanelDefinition =
{
  var id:String;
  var text:String;
  var icon:String;
  var description:String;
  var open:Void->Void;
}

class EditorPanelEntries
{
  public static inline final PANEL:String = 'mainmenu';

  public static inline final ORDER:Int = 3;

  public static inline final DEFAULT_PANEL:String = 'default';

  static var entries:Null<Array<PanelEntry>> = null;

  static var defaultEntries:Null<Array<PanelEntry>> = null;

  public static function list(panel:String):Array<PanelEntry>
  {
    if (panel == DEFAULT_PANEL)
    {
      if (defaultEntries == null) defaultEntries = buildDefault();
      return defaultEntries;
    }
    if (panel != PANEL) return [];
    if (entries == null) entries = build();
    return entries;
  }

  static function buildDefault():Array<PanelEntry>
  {
    final data:PanelData = {
      version: '1.0.0',
      text: 'Versus',
      icon: 'versus',
      description: 'Turn the local P1 vs P2 mode on or off, then pick a song in Freeplay.',
      action: 'versus',
      panel: DEFAULT_PANEL,
      order: 3,
      disabled: false,
      visible: true,
      transitioning: true
    };
    return [new PanelEntry('versus', {data: data})];
  }

  static function definitions():Array<EditorPanelDefinition>
  {
    final result:Array<EditorPanelDefinition> = [];
    #if FEATURE_HAXEUI
    result.push({
      id: 'toolModchartEditor',
      text: 'Modchart Editor',
      icon: 'modchart-editor',
      description: 'Create modcharts that move and transform the notes.',
      open: () -> openEditor(() -> new funkin.ui.debug.modchart.ModchartEditorState(), Transition.NO_ASSETS)
    });
    result.push({
      id: 'toolScriptEditor',
      text: 'Script Editor',
      icon: 'script-editor',
      description: 'Write and test HScript and Lua scripts.',
      open: () -> openEditor(() -> new funkin.ui.debug.script.ScriptEditorState(), Transition.NO_ASSETS)
    });
    result.push({
      id: 'toolShaderEditor',
      text: 'Shader Editor',
      icon: 'shader-editor',
      description: 'Write shaders and preview them live.',
      open: () -> openEditor(() -> new funkin.ui.debug.shader.ShaderEditorState(), funkin.ui.debug.shader.ShaderEditorState.queryAssets)
    });
    result.push({
      id: 'toolMusicEditor',
      text: 'Music Editor',
      icon: 'music-editor',
      description: 'Edit song audio, timing and metadata.',
      open: () -> openEditor(() -> new funkin.ui.debug.music.MusicEditorState(), funkin.ui.debug.music.MusicEditorState.queryAssets)
    });
    result.push({
      id: 'toolCutsceneEditor',
      text: 'Cutscene Editor',
      icon: 'cutscene-editor',
      description: 'Build cutscenes with characters, cameras and dialogue.',
      open: () -> openEditor(() -> new funkin.ui.debug.cutscene.CutsceneEditorState(), Transition.NO_ASSETS)
    });
    result.push({
      id: 'toolNoteSkinEditor',
      text: 'Note Skin Editor',
      icon: 'note-skin-editor',
      description: 'Edit note styles with a live preview of notes, strums and splashes.',
      open: () -> openEditor(() -> new funkin.ui.debug.noteskin.NoteSkinEditorState(), Transition.NO_ASSETS)
    });
    result.push({
      id: 'toolPlayerEditor',
      text: 'Player Editor',
      icon: 'player-editor',
      description: 'Edit playable characters and where they sit in Character Select.',
      open: () -> openEditor(() -> new funkin.ui.debug.player.PlayerEditorState(), funkin.ui.PixelatedIcon.queryAssets)
    });
    result.push({
      id: 'toolMenuEditor',
      text: 'Menu Editor',
      icon: 'menu-editor',
      description: 'Edit the title screen, main menu and story mode menus as JSON with a live preview.',
      open: () -> openEditor(() -> new funkin.ui.debug.menu.MenuEditorState(), Transition.NO_ASSETS)
    });
    result.push({
      id: 'toolEngineEditor',
      text: 'Engine Editor',
      icon: 'engine-editor',
      description: 'Change the engine itself: name, gameplay rules, HUD and options, then export it as code or a mod.',
      open: () -> openEditor(() -> new funkin.ui.debug.engine.EngineEditorState(), Transition.NO_ASSETS)
    });
    #if FEATURE_FOXLITE
    result.push({
      id: 'tool3DEditor',
      text: '3D Editor',
      icon: '3d-editor',
      description: 'Build 3D scenes for stages, characters or your own game.',
      open: () -> openEditor(() -> new funkin.ui.debug.scene3d.Scene3DEditorState(), Transition.NO_ASSETS)
    });
    #end
    #end
    return result;
  }

  static function build():Array<PanelEntry>
  {
    final result:Array<PanelEntry> = [];
    for (definition in definitions())
    {
      final action:String = 'editor:' + definition.id;
      PanelActions.register(action, definition.open);
      final data:PanelData = {
        version: '1.0.0',
        text: definition.text,
        icon: definition.icon,
        description: definition.description,
        action: action,
        panel: PANEL,
        order: ORDER,
        disabled: false,
        visible: true,
        transitioning: true
      };
      result.push(new PanelEntry(definition.id, {data: data}));
    }
    return result;
  }

  static function openEditor(state:flixel.util.typeLimit.NextState, assetQuery:(funkin.assets.Assets.AssetType) -> Array<funkin.assets.Paths.AssetPath>):Void
  {
    QuickPanelState.stopMusic();
    Transition.switchState(state, {
      transition: Throbber,
      assetQuery: assetQuery
    });
  }
}
