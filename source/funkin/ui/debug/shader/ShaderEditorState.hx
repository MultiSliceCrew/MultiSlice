package funkin.ui.debug.shader;

#if FEATURE_HAXEUI
import flixel.FlxSprite;
import flixel.addons.display.FlxRuntimeShader;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.data.character.CharacterRegistry;
import funkin.data.notestyle.NoteStyleRegistry;
import funkin.data.stage.StageRegistry;
import funkin.graphics.FunkinCamera;
import funkin.input.Cursor;
import funkin.modding.events.ScriptEvent;
import funkin.modding.events.ScriptEventDispatcher;
import funkin.play.character.BaseCharacter;
import funkin.play.character.BaseCharacter.CharacterType;
import funkin.play.notes.Strumline;
import funkin.play.stage.Stage;
import funkin.ui.transition.Transition;
import funkin.util.FileUtil;
import openfl.net.FileFilter;
import haxe.ui.backend.flixel.UIState;
import haxe.ui.components.Button;
import haxe.ui.components.CheckBox;
import haxe.ui.components.DropDown;
import haxe.ui.components.Label;
import haxe.ui.components.NumberStepper;
import haxe.ui.components.TextArea;
import haxe.ui.containers.HBox;
import haxe.ui.containers.ScrollView;
import haxe.ui.containers.VBox;
import haxe.ui.focus.FocusManager;
import openfl.filters.ShaderFilter;

class ShaderEditorState extends UIState
{
  static final PANEL_WIDTH:Int = 460;

  static final DEFAULT_STAGE:String = 'mainStage';

  static final UNIFORM_PATTERN:EReg = ~/uniform\s+(float|int|bool)\s+(\w+)\s*;/g;

  static final AUTO_UNIFORMS:Array<String> = ['iTime'];

  static final DANCE_INTERVAL:Float = 0.6;

  var camGame:FunkinCamera;

  var camHUD:FunkinCamera;

  var camUI:FunkinCamera;

  var stage:Null<Stage> = null;

  var hudStrumline:Null<Strumline> = null;

  var hudText:FlxText;

  var shader:Null<FlxRuntimeShader> = null;

  var shaderTime:Float = 0;

  var danceTimer:Float = 0;

  var uniformValues:Map<String, Float> = [];

  var panelScroll:ScrollView;

  var panelVisible:Bool = true;

  var toggleButton:Button;

  var stageDropDown:DropDown;

  var templateDropDown:DropDown;

  var fragmentArea:TextArea;

  var vertexArea:TextArea;

  var useVertex:CheckBox;

  var targetGame:CheckBox;

  var targetHUD:CheckBox;

  var targetStage:CheckBox;

  var targetBoyfriend:CheckBox;

  var targetGirlfriend:CheckBox;

  var targetDad:CheckBox;

  var uniformBox:VBox;

  var statusLabel:Label;

  var lastFileName:String = 'shader';

  public static function queryAssets(type:funkin.assets.Assets.AssetType):Array<funkin.assets.Paths.AssetPath>
  {
    final results:Array<funkin.assets.Paths.AssetPath> = [];
    try
    {
      for (path in StageRegistry.instance.queryAssets(type, DEFAULT_STAGE, {})) results.push(path);
      for (id in ['bf', 'gf', 'dad'])
      {
        for (path in CharacterRegistry.instance.queryAssets(type, id)) results.push(path);
      }
    }
    catch (e:Dynamic) {}
    return results;
  }

  override public function create():Void
  {
    FlxG.sound.music?.stop();

    camGame = new FunkinCamera('shaderGame');
    camHUD = new FunkinCamera('shaderHUD');
    camHUD.bgColor.alpha = 0;
    camUI = new FunkinCamera('shaderUI');
    camUI.bgColor.alpha = 0;
    FlxG.cameras.reset(camGame);
    FlxG.cameras.add(camHUD, false);
    FlxG.cameras.add(camUI, false);
    FlxG.cameras.setDefaultDrawTarget(camGame, true);

    super.create();
    root.cameras = [camUI];

    loadStage(DEFAULT_STAGE);
    buildHUD();
    buildPanel();

    #if FEATURE_TOUCH_CONTROLS
    addBackButton(FlxG.width - 230, FlxG.height - 200, FlxColor.WHITE, exitEditor, 0.5);
    #end

    Cursor.show();
    loadTemplate('Basic');
    setStatus('Pick a template or write your own shader, choose targets and press Apply.');
  }

  function loadStage(id:String):Void
  {
    clearShaderTargets();
    if (stage != null)
    {
      remove(stage, true);
      try
      {
        stage.destroy();
      }
      catch (e:Dynamic) {}
      stage = null;
    }

    try
    {
      final created:Null<Stage> = StageRegistry.instance.fetchEntry(id);
      if (created == null)
      {
        setStatus('Stage $id was not found.');
        return;
      }
      created.revive();
      final event:ScriptEvent = ScriptEvent.get(CREATE);
      ScriptEventDispatcher.callEvent(created, event);
      event.finish();
      created.cameras = [camGame];
      insert(0, created);
      addCharacter(created, 'gf', GF);
      addCharacter(created, 'dad', DAD);
      addCharacter(created, 'bf', BF);
      created.refresh();
      stage = created;
      focusStage();
    }
    catch (e:Dynamic)
    {
      setStatus('Could not load stage $id: $e');
    }
  }

  function addCharacter(target:Stage, id:String, type:CharacterType):Void
  {
    try
    {
      final character:Null<BaseCharacter> = CharacterRegistry.instance.fetchEntry(id);
      if (character == null) return;
      character.cameras = [camGame];
      target.addCharacter(character, type);
    }
    catch (e:Dynamic) {}
  }

  function focusStage():Void
  {
    if (stage == null) return;
    final boyfriend:Null<BaseCharacter> = stage.getBoyfriend();
    final dad:Null<BaseCharacter> = stage.getDad();
    if (boyfriend != null && dad != null)
    {
      final left = dad.getMidpoint();
      final right = boyfriend.getMidpoint();
      camGame.focusOn(left.add(right.x, right.y).scale(0.5));
      left.put();
      right.put();
    }
    camGame.zoom = stage.camZoom;
  }

  function buildHUD():Void
  {
    try
    {
      final strumline:Strumline = new Strumline(NoteStyleRegistry.instance.fetchDefault(), false, 1.0);
      strumline.x = FlxG.width / 2 + Constants.STRUMLINE_X_OFFSET;
      strumline.y = Preferences.downscroll ? FlxG.height - strumline.height - Constants.STRUMLINE_Y_OFFSET : Constants.STRUMLINE_Y_OFFSET;
      strumline.cameras = [camHUD];
      add(strumline);
      hudStrumline = strumline;
    }
    catch (e:Dynamic)
    {
      hudStrumline = null;
    }

    hudText = new FlxText(0, FlxG.height - 60, FlxG.width, 'Score: 0 | Misses: 0 | Rating: ?', 20);
    hudText.alignment = CENTER;
    hudText.setBorderStyle(OUTLINE, FlxColor.BLACK, 2);
    hudText.cameras = [camHUD];
    add(hudText);
  }

  function buildPanel():Void
  {
    toggleButton = makeButton('Hide Panel', togglePanel);
    toggleButton.cameras = [camUI];
    add(toggleButton);
    toggleButton.x = PANEL_WIDTH + 8;
    toggleButton.y = 8;

    panelScroll = new ScrollView();
    panelScroll.width = PANEL_WIDTH;
    panelScroll.height = FlxG.height;
    panelScroll.percentContentWidth = 100;
    panelScroll.cameras = [camUI];
    add(panelScroll);
    panelScroll.x = 0;
    panelScroll.y = 0;

    final panel:VBox = new VBox();
    panel.percentWidth = 100;
    panel.customStyle.paddingLeft = 8;
    panel.customStyle.paddingRight = 8;
    panel.customStyle.paddingTop = 8;
    panel.customStyle.paddingBottom = 8;
    panelScroll.addComponent(panel);

    panel.addComponent(makeTitle('Shader Editor'));

    panel.addComponent(makeLabel('Stage'));
    stageDropDown = new DropDown();
    stageDropDown.percentWidth = 100;
    stageDropDown.searchable = true;
    final stageIds:Array<String> = StageRegistry.instance.listEntryIds();
    stageIds.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
    for (id in stageIds) stageDropDown.dataSource.add({id: id, text: id});
    selectById(stageDropDown, DEFAULT_STAGE);
    stageDropDown.onChange = function(_):Void
    {
      final item:Dynamic = stageDropDown.selectedItem;
      if (item != null && (stage == null || stage.id != item.id))
      {
        loadStage(item.id);
        if (shader != null) applyShaderToTargets(shader);
      }
    };
    panel.addComponent(stageDropDown);

    panel.addComponent(makeTitle('Targets'));
    final targetsA:HBox = makeRow();
    targetGame = makeCheck('camGame', true);
    targetHUD = makeCheck('camHUD', false);
    targetStage = makeCheck('Stage', false);
    targetsA.addComponent(targetGame);
    targetsA.addComponent(targetHUD);
    targetsA.addComponent(targetStage);
    panel.addComponent(targetsA);
    final targetsB:HBox = makeRow();
    targetBoyfriend = makeCheck('Boyfriend', false);
    targetGirlfriend = makeCheck('Girlfriend', false);
    targetDad = makeCheck('Dad', false);
    targetsB.addComponent(targetBoyfriend);
    targetsB.addComponent(targetGirlfriend);
    targetsB.addComponent(targetDad);
    panel.addComponent(targetsB);
    for (check in [targetGame, targetHUD, targetStage, targetBoyfriend, targetGirlfriend, targetDad])
    {
      check.onChange = function(_):Void
      {
        if (shader != null) applyShaderToTargets(shader);
      };
    }

    panel.addComponent(makeTitle('Shader'));
    panel.addComponent(makeLabel('Template'));
    templateDropDown = new DropDown();
    templateDropDown.percentWidth = 100;
    for (name in ShaderTemplates.NAMES) templateDropDown.dataSource.add({id: name, text: name});
    templateDropDown.selectedIndex = 0;
    panel.addComponent(templateDropDown);
    panel.addComponent(makeButton('Load Template', () -> loadTemplate(templateDropDown.selectedItem?.id ?? 'Basic')));

    panel.addComponent(makeLabel('Fragment shader'));
    fragmentArea = new TextArea();
    fragmentArea.percentWidth = 100;
    fragmentArea.height = 300;
    panel.addComponent(fragmentArea);

    useVertex = makeCheck('Use custom vertex shader', false);
    panel.addComponent(useVertex);
    vertexArea = new TextArea();
    vertexArea.percentWidth = 100;
    vertexArea.height = 140;
    vertexArea.text = ShaderTemplates.DEFAULT_VERTEX;
    panel.addComponent(vertexArea);

    final actions:HBox = makeRow();
    actions.addComponent(makeButton('Apply', compileAndApply));
    actions.addComponent(makeButton('Clear', clearShader));
    actions.addComponent(makeButton('Reset Time', () -> shaderTime = 0));
    panel.addComponent(actions);

    panel.addComponent(makeTitle('Uniforms'));
    uniformBox = new VBox();
    uniformBox.percentWidth = 100;
    panel.addComponent(uniformBox);

    panel.addComponent(makeTitle('File'));
    final files:HBox = makeRow();
    files.addComponent(makeButton('Open .frag', openShader));
    files.addComponent(makeButton('Save .frag', saveShader));
    files.addComponent(makeButton('Exit', exitEditor));
    panel.addComponent(files);

    statusLabel = makeLabel('');
    statusLabel.percentWidth = 100;
    statusLabel.wordWrap = true;
    panel.addComponent(statusLabel);

    panel.addComponent(makeLabel('iTime is updated automatically. Ctrl+Enter applies, Tab hides the panel.'));
  }

  function makeTitle(text:String):Label
  {
    final label:Label = new Label();
    label.text = text;
    label.customStyle.fontBold = true;
    label.customStyle.fontSize = 16;
    label.customStyle.marginTop = 6;
    return label;
  }

  function makeLabel(text:String):Label
  {
    final label:Label = new Label();
    label.text = text;
    return label;
  }

  function makeRow():HBox
  {
    final row:HBox = new HBox();
    row.percentWidth = 100;
    return row;
  }

  function makeButton(text:String, callback:Void->Void):Button
  {
    final button:Button = new Button();
    button.text = text;
    button.onClick = (_) -> callback();
    return button;
  }

  function makeCheck(text:String, selected:Bool):CheckBox
  {
    final check:CheckBox = new CheckBox();
    check.text = text;
    check.selected = selected;
    return check;
  }

  function selectById(dropDown:DropDown, id:Dynamic):Void
  {
    for (i in 0...dropDown.dataSource.size)
    {
      if (dropDown.dataSource.get(i).id == id)
      {
        dropDown.selectedIndex = i;
        return;
      }
    }
  }

  function togglePanel():Void
  {
    panelVisible = !panelVisible;
    panelScroll.visible = panelVisible;
    toggleButton.text = panelVisible ? 'Hide Panel' : 'Show Panel';
    toggleButton.x = panelVisible ? PANEL_WIDTH + 8 : 8;
  }

  function loadTemplate(name:String):Void
  {
    fragmentArea.text = ShaderTemplates.get(name);
    uniformValues.clear();
    compileAndApply();
  }

  function compileAndApply():Void
  {
    final fragment:String = fragmentArea.text ?? '';
    final vertex:Null<String> = useVertex.selected ? vertexArea.text : null;
    final result = compileShader(fragment, vertex);
    if (result.shader == null)
    {
      setStatus('Compile error:\n${result.error}');
      return;
    }
    shader = result.shader;
    rebuildUniforms(fragment);
    applyShaderToTargets(shader);
    setStatus('Shader compiled and applied.');
  }

  public static function compileShader(fragment:String, ?vertex:String):{shader:Null<FlxRuntimeShader>, error:String}
  {
    final previous:Bool = lime.utils.Log.throwErrors;
    lime.utils.Log.throwErrors = true;
    try
    {
      final compiled:FlxRuntimeShader = new FlxRuntimeShader(fragment, vertex);
      @:privateAccess
      {
        compiled.__context = FlxG.stage.context3D;
        compiled.__init();
      }
      lime.utils.Log.throwErrors = previous;
      return {shader: compiled, error: ''};
    }
    catch (e:Dynamic)
    {
      lime.utils.Log.throwErrors = previous;
      return {shader: null, error: Std.string(e)};
    }
  }

  function rebuildUniforms(source:String):Void
  {
    uniformBox.removeAllComponents();
    final found:Array<{type:String, name:String}> = [];
    var position:Int = 0;
    while (UNIFORM_PATTERN.matchSub(source, position))
    {
      final name:String = UNIFORM_PATTERN.matched(2);
      var duplicate:Bool = false;
      for (entry in found)
      {
        if (entry.name == name) duplicate = true;
      }
      if (!AUTO_UNIFORMS.contains(name) && !duplicate)
      {
        found.push({type: UNIFORM_PATTERN.matched(1), name: name});
      }
      final matchedPosition = UNIFORM_PATTERN.matchedPos();
      position = matchedPosition.pos + matchedPosition.len;
    }

    if (found.length == 0)
    {
      uniformBox.addComponent(makeLabel('No editable uniforms.'));
      return;
    }

    for (entry in found)
    {
      final name:String = entry.name;
      if (!uniformValues.exists(name)) uniformValues.set(name, ShaderTemplates.getDefaultUniform(name));
      final row:HBox = makeRow();
      final label:Label = makeLabel(name);
      label.width = 120;
      row.addComponent(label);
      if (entry.type == 'bool')
      {
        final check:CheckBox = makeCheck('', uniformValues.get(name) != 0);
        check.onChange = function(_):Void
        {
          uniformValues.set(name, check.selected ? 1 : 0);
          pushUniforms();
        };
        row.addComponent(check);
      }
      else
      {
        final stepper:NumberStepper = new NumberStepper();
        stepper.percentWidth = 100;
        stepper.min = -10000;
        stepper.max = 10000;
        stepper.step = entry.type == 'int' ? 1 : 0.05;
        stepper.precision = entry.type == 'int' ? 0 : 3;
        stepper.pos = uniformValues.get(name);
        stepper.onChange = function(_):Void
        {
          final value:Null<Float> = stepper.pos;
          uniformValues.set(name, value == null || Math.isNaN(value) ? 0 : value);
          pushUniforms();
        };
        row.addComponent(stepper);
      }
      uniformBox.addComponent(row);
      Reflect.setField(uniformTypes, name, entry.type);
    }
    pushUniforms();
  }

  var uniformTypes:Dynamic = {};

  function pushUniforms():Void
  {
    final current:Null<FlxRuntimeShader> = shader;
    if (current == null) return;
    for (name => value in uniformValues)
    {
      try
      {
        switch (Reflect.field(uniformTypes, name))
        {
          case 'int':
            current.setInt(name, Std.int(value));
          case 'bool':
            current.setBool(name, value != 0);
          default:
            current.setFloat(name, value);
        }
      }
      catch (e:Dynamic) {}
    }
  }

  function applyShaderToTargets(current:FlxRuntimeShader):Void
  {
    clearShaderTargets();
    if (targetGame.selected) camGame.filters = [new ShaderFilter(current)];
    if (targetHUD.selected) camHUD.filters = [new ShaderFilter(current)];
    if (stage == null) return;
    if (targetStage.selected)
    {
      for (member in stage.members)
      {
        if (member == null || Std.isOfType(member, BaseCharacter)) continue;
        member.shader = current;
      }
    }
    if (targetBoyfriend.selected) setCharacterShader(stage.getBoyfriend(), current);
    if (targetGirlfriend.selected) setCharacterShader(stage.getGirlfriend(), current);
    if (targetDad.selected) setCharacterShader(stage.getDad(), current);
  }

  function setCharacterShader(character:Null<BaseCharacter>, current:Null<FlxRuntimeShader>):Void
  {
    if (character != null) character.shader = current;
  }

  function clearShaderTargets():Void
  {
    if (camGame != null) camGame.filters = [];
    if (camHUD != null) camHUD.filters = [];
    if (stage == null) return;
    for (member in stage.members)
    {
      if (member != null) member.shader = null;
    }
  }

  function clearShader():Void
  {
    clearShaderTargets();
    shader = null;
    setStatus('Shader removed from every target.');
  }

  function openShader():Void
  {
    FileUtil.browseForFile('Open Shader', [new FileFilter('GLSL Fragment Shader', '*.frag;*.glsl')], function(file:funkin.util.FileUtil.SelectedFileData):Void
    {
      final text:Null<String> = file?.bytes?.toString();
      if (text == null)
      {
        setStatus('Could not read that file.');
        return;
      }
      lastFileName = haxe.io.Path.withoutExtension(file.name);
      fragmentArea.text = text;
      uniformValues.clear();
      compileAndApply();
    });
  }

  function saveShader():Void
  {
    final bytes:haxe.io.Bytes = haxe.io.Bytes.ofString(fragmentArea.text ?? '');
    FileUtil.saveFile('Save Shader', bytes, [new FileFilter('GLSL Fragment Shader', '*.frag')], function(path:String):Void
    {
      setStatus('Saved to $path');
    }, null, '$lastFileName.frag');
  }

  function setStatus(text:String):Void
  {
    if (statusLabel != null) statusLabel.text = text;
  }

  function exitEditor():Void
  {
    clearShaderTargets();
    Transition.switchState(() -> new funkin.ui.debug.DebugMenuState(), {
      assetQuery: Transition.NO_ASSETS,
      transition: None
    });
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    shaderTime += elapsed;
    final current:Null<FlxRuntimeShader> = shader;
    if (current != null)
    {
      try
      {
        current.setFloat('iTime', shaderTime);
      }
      catch (e:Dynamic) {}
    }

    danceTimer += elapsed;
    if (danceTimer >= DANCE_INTERVAL && stage != null)
    {
      danceTimer = 0;
      for (character in [stage.getBoyfriend(), stage.getGirlfriend(), stage.getDad()])
      {
        if (character != null) character.dance(true);
      }
    }

    if (FocusManager.instance.focus == null)
    {
      if (FlxG.keys.justPressed.ESCAPE) exitEditor();
      if (FlxG.keys.justPressed.TAB) togglePanel();
    }
    if (FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.ENTER) compileAndApply();
    #if android
    if (FlxG.android.justReleased.BACK) exitEditor();
    #end
  }
}
#end
