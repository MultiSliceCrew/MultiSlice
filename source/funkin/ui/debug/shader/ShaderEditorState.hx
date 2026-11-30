package funkin.ui.debug.shader;

#if FEATURE_HAXEUI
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
import funkin.ui.debug.EditorUI;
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
import haxe.ui.components.TextField;
import haxe.ui.containers.HBox;
import haxe.ui.containers.ScrollView;
import haxe.ui.containers.VBox;
import haxe.ui.focus.FocusManager;
import openfl.filters.ShaderFilter;

class ShaderEditorState extends UIState
{
  static final PANEL_WIDTH:Int = 460;

  static final DEFAULT_STAGE:String = 'mainStage';

  static final UNIFORM_PATTERN:EReg = ~/uniform\s+(float|int|bool|vec2|vec3|vec4)\s+(\w+)\s*;/g;

  static final AUTO_UNIFORMS:Array<String> = ['iTime', 'iResolution', 'iMouse'];

  static final DANCE_INTERVAL:Float = 0.6;

  static final LIVE_DELAY:Float = 0.7;

  static final ERROR_LINE:EReg = ~/(?:ERROR|WARNING):\s*\d+:(\d+):/g;

  var camGame:FunkinCamera;

  var camHUD:FunkinCamera;

  var camUI:FunkinCamera;

  var stage:Null<Stage> = null;

  var hudStrumline:Null<Strumline> = null;

  var hudText:FlxText;

  var shader:Null<FlxRuntimeShader> = null;

  var shaderTime:Float = 0;

  var danceTimer:Float = 0;

  var uniformValues:Map<String, Array<Float>> = [];

  var uniformTypes:Map<String, String> = [];

  var declaredTypes:Map<String, String> = [];

  var panelScroll:ScrollView;

  var panelVisible:Bool = true;

  var toggleButton:Button;

  var stageDropDown:DropDown;

  var templateDropDown:DropDown;

  var modShaderDropDown:DropDown;

  var fragmentArea:TextArea;

  var vertexArea:TextArea;

  var useVertex:CheckBox;

  var liveCheck:CheckBox;

  var pauseTimeCheck:CheckBox;

  var timeSpeedStepper:NumberStepper;

  var zoomStepper:NumberStepper;

  var targetGame:CheckBox;

  var targetHUD:CheckBox;

  var targetStage:CheckBox;

  var targetBoyfriend:CheckBox;

  var targetGirlfriend:CheckBox;

  var targetDad:CheckBox;

  var uniformBox:VBox;

  var statusLabel:Label;

  var timeLabel:Label;

  var exportNameField:TextField;

  var lastFileName:String = 'shader';

  var lastCompiledFragment:String = '';

  var lastCompiledVertex:String = '';

  var liveTimer:Float = 0;

  var liveDirty:Bool = false;

  var watchedFragment:String = '';

  var baseZoom:Float = 1;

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
    setStatus('Pick a template, a mod shader or paste a Shadertoy shader, choose targets and press Apply.');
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
    baseZoom = stage.camZoom;
    applyZoom();
  }

  function applyZoom():Void
  {
    final multiplier:Float = zoomStepper != null ? EditorUI.stepperValue(zoomStepper, 1) : 1;
    camGame.zoom = baseZoom * Math.max(0.05, multiplier);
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
    toggleButton = EditorUI.button('Hide Panel', togglePanel);
    toggleButton.cameras = [camUI];
    add(toggleButton);
    toggleButton.x = PANEL_WIDTH + 8;
    toggleButton.y = 8;

    final built = EditorUI.panel(PANEL_WIDTH, FlxG.height);
    panelScroll = built.scroll;
    panelScroll.cameras = [camUI];
    add(panelScroll);
    final panel:VBox = built.content;

    panel.addComponent(EditorUI.title('Shader Editor'));

    stageDropDown = EditorUI.dropDown(EditorUI.sorted(StageRegistry.instance.listEntryIds()), true);
    EditorUI.select(stageDropDown, DEFAULT_STAGE);
    stageDropDown.onChange = function(_):Void
    {
      final item:Dynamic = stageDropDown.selectedItem;
      if (item != null && (stage == null || stage.id != item.id))
      {
        loadStage(item.id);
        if (shader != null) applyShaderToTargets(shader);
      }
    };
    panel.addComponent(EditorUI.labeled('Stage', stageDropDown, 80));

    zoomStepper = EditorUI.stepper(1, 0.1, 4, 0.05, 2);
    zoomStepper.onChange = _ -> applyZoom();
    final viewRow:HBox = EditorUI.row();
    viewRow.addComponent(EditorUI.label('Zoom', 80));
    viewRow.addComponent(zoomStepper);
    viewRow.addComponent(EditorUI.button('Reset', () ->
    {
      zoomStepper.pos = 1;
      focusStage();
    }));
    panel.addComponent(viewRow);

    panel.addComponent(EditorUI.title('Targets'));
    final targetsA:HBox = EditorUI.row();
    targetGame = EditorUI.check('camGame', true);
    targetHUD = EditorUI.check('camHUD', false);
    targetStage = EditorUI.check('Stage', false);
    targetsA.addComponent(targetGame);
    targetsA.addComponent(targetHUD);
    targetsA.addComponent(targetStage);
    panel.addComponent(targetsA);
    final targetsB:HBox = EditorUI.row();
    targetBoyfriend = EditorUI.check('Boyfriend', false);
    targetGirlfriend = EditorUI.check('Girlfriend', false);
    targetDad = EditorUI.check('Dad', false);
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

    panel.addComponent(EditorUI.title('Shader'));
    templateDropDown = EditorUI.dropDown(ShaderTemplates.NAMES);
    final templateRow:HBox = EditorUI.row();
    templateRow.addComponent(EditorUI.label('Template', 80));
    templateRow.addComponent(templateDropDown);
    templateRow.addComponent(EditorUI.button('Load', () -> loadTemplate(EditorUI.selectedId(templateDropDown, 'Basic'))));
    panel.addComponent(templateRow);

    modShaderDropDown = EditorUI.dropDown([], true);
    final modRow:HBox = EditorUI.row();
    modRow.addComponent(EditorUI.label('Game / mods', 80));
    modRow.addComponent(modShaderDropDown);
    modRow.addComponent(EditorUI.button('Load', loadModShader));
    panel.addComponent(modRow);
    refreshModShaders();

    panel.addComponent(EditorUI.label('Fragment shader'));
    fragmentArea = new TextArea();
    fragmentArea.percentWidth = 100;
    fragmentArea.height = 300;
    fragmentArea.wrap = false;
    panel.addComponent(fragmentArea);

    useVertex = EditorUI.check('Use custom vertex shader', false);
    panel.addComponent(useVertex);
    vertexArea = new TextArea();
    vertexArea.percentWidth = 100;
    vertexArea.height = 140;
    vertexArea.wrap = false;
    vertexArea.text = ShaderTemplates.DEFAULT_VERTEX;
    panel.addComponent(vertexArea);

    final actions:HBox = EditorUI.row();
    actions.addComponent(EditorUI.button('Apply', compileAndApply));
    actions.addComponent(EditorUI.button('Clear', clearShader));
    actions.addComponent(EditorUI.button('Convert Shadertoy', convertShadertoy));
    panel.addComponent(actions);
    liveCheck = EditorUI.check('Live update while typing', false);
    panel.addComponent(liveCheck);

    panel.addComponent(EditorUI.title('Time'));
    final timeRow:HBox = EditorUI.row();
    pauseTimeCheck = EditorUI.check('Pause', false);
    timeRow.addComponent(pauseTimeCheck);
    timeSpeedStepper = EditorUI.stepper(1, 0, 10, 0.1, 2);
    timeRow.addComponent(EditorUI.label('Speed'));
    timeRow.addComponent(timeSpeedStepper);
    timeRow.addComponent(EditorUI.button('Reset', () -> shaderTime = 0));
    panel.addComponent(timeRow);
    timeLabel = EditorUI.label('iTime: 0');
    panel.addComponent(timeLabel);

    panel.addComponent(EditorUI.title('Uniforms'));
    uniformBox = new VBox();
    uniformBox.percentWidth = 100;
    panel.addComponent(uniformBox);
    panel.addComponent(EditorUI.button('Reset Uniforms', () ->
    {
      uniformValues.clear();
      rebuildUniforms(fragmentArea.text ?? '');
    }));

    panel.addComponent(EditorUI.title('File'));
    final files:HBox = EditorUI.row();
    files.addComponent(EditorUI.button('Open .frag', openShader));
    files.addComponent(EditorUI.button('Save .frag', saveShader));
    files.addComponent(EditorUI.button('Save .vert', saveVertex));
    files.addComponent(EditorUI.button('Exit', exitEditor));
    panel.addComponent(files);

    panel.addComponent(EditorUI.title('Use it in a script'));
    exportNameField = EditorUI.textField(lastFileName, 'Shader file name');
    panel.addComponent(EditorUI.labeled('Name', exportNameField, 80));
    final exportRow:HBox = EditorUI.row();
    exportRow.addComponent(EditorUI.button('Copy HScript', () -> copyExport(false)));
    exportRow.addComponent(EditorUI.button('Copy Lua', () -> copyExport(true)));
    panel.addComponent(exportRow);
    panel.addComponent(EditorUI.wrapLabel('Save the shader as shaders/<name>.frag in your mod, then paste the copied code in a song or stage script.'));

    statusLabel = EditorUI.wrapLabel('');
    panel.addComponent(statusLabel);

    panel.addComponent(EditorUI.wrapLabel('iTime, iResolution and iMouse are filled automatically. Ctrl+Enter applies, Tab hides the panel.'));
  }

  function togglePanel():Void
  {
    panelVisible = !panelVisible;
    panelScroll.visible = panelVisible;
    toggleButton.text = panelVisible ? 'Hide Panel' : 'Show Panel';
    toggleButton.x = panelVisible ? PANEL_WIDTH + 8 : 8;
  }

  function refreshModShaders():Void
  {
    final found:Array<String> = [];
    for (id in openfl.utils.Assets.list())
    {
      if (id.toLowerCase().endsWith('.frag') && !found.contains(id)) found.push(id);
    }
    EditorUI.setItems(modShaderDropDown, EditorUI.sorted(found));
  }

  function loadModShader():Void
  {
    final id:String = EditorUI.selectedId(modShaderDropDown, '');
    if (id.length == 0) return;
    try
    {
      fragmentArea.text = openfl.utils.Assets.getText(id);
      final vertexId:String = id.substr(0, id.length - 5) + '.vert';
      final hasVertex:Bool = openfl.utils.Assets.exists(vertexId);
      useVertex.selected = hasVertex;
      vertexArea.text = hasVertex ? openfl.utils.Assets.getText(vertexId) : ShaderTemplates.DEFAULT_VERTEX;
      lastFileName = haxe.io.Path.withoutExtension(haxe.io.Path.withoutDirectory(id));
      exportNameField.text = lastFileName;
      uniformValues.clear();
      compileAndApply();
    }
    catch (e:Dynamic)
    {
      setStatus('Could not load $id: $e');
    }
  }

  function loadTemplate(name:String):Void
  {
    fragmentArea.text = ShaderTemplates.get(name);
    uniformValues.clear();
    compileAndApply();
  }

  function convertShadertoy():Void
  {
    final source:String = fragmentArea.text ?? '';
    if (!ShaderTemplates.isShadertoy(source))
    {
      setStatus('This is not a Shadertoy shader (it needs a mainImage function).');
      return;
    }
    fragmentArea.text = ShaderTemplates.convertShadertoy(source);
    uniformValues.clear();
    compileAndApply();
  }

  function compileAndApply():Void
  {
    compile(false);
  }

  function compile(live:Bool):Void
  {
    final fragment:String = fragmentArea.text ?? '';
    final vertex:Null<String> = useVertex.selected ? vertexArea.text : null;
    watchedFragment = fragment;
    liveDirty = false;
    final result = compileShader(fragment, vertex);
    final compiled:Null<FlxRuntimeShader> = result.shader;
    if (compiled == null)
    {
      setStatus((live ? 'Live update failed, keeping the last working shader.\n' : 'Compile error:\n') + result.error);
      return;
    }
    shader = compiled;
    lastCompiledFragment = fragment;
    lastCompiledVertex = vertex ?? '';
    rebuildUniforms(fragment);
    applyShaderToTargets(compiled);
    setStatus(live ? 'Live update applied.' : 'Shader compiled and applied.');
  }

  public static function compileShader(fragment:String, ?vertex:String):{shader:Null<FlxRuntimeShader>, error:String}
  {
    final previous:Bool = lime.utils.Log.throwErrors;
    lime.utils.Log.throwErrors = true;
    var compiled:Null<FlxRuntimeShader> = null;
    try
    {
      compiled = new FlxRuntimeShader(fragment, vertex);
      final created:FlxRuntimeShader = compiled;
      @:privateAccess
      {
        created.__context = FlxG.stage.context3D;
        created.__init();
      }
      lime.utils.Log.throwErrors = previous;
      return {shader: created, error: ''};
    }
    catch (e:Dynamic)
    {
      lime.utils.Log.throwErrors = previous;
      return {shader: null, error: describeError(Std.string(e), fragment, compiled)};
    }
  }

  static function describeError(error:String, fragment:String, compiled:Null<FlxRuntimeShader>):String
  {
    if (compiled == null) return error;
    var offset:Int = 0;
    try
    {
      @:privateAccess
      {
        offset += countLines(compiled.__buildSourcePrefix(true)) - 1;
      }
      final headerIndex:Int = fragment.indexOf('#pragma header');
      if (headerIndex >= 0) offset += countLines(compiled.glFragmentHeaderRaw ?? '') - 1;
    }
    catch (e:Dynamic)
    {
      return error;
    }

    final userLines:Array<String> = fragment.split('\n');
    final notes:Array<String> = [];
    var position:Int = 0;
    while (ERROR_LINE.matchSub(error, position))
    {
      final reported:Null<Int> = Std.parseInt(ERROR_LINE.matched(1));
      final matched = ERROR_LINE.matchedPos();
      position = matched.pos + matched.len;
      if (reported == null) continue;
      final line:Int = reported - offset;
      if (line >= 1 && line <= userLines.length)
      {
        final note:String = 'Line $line: ${StringTools.trim(userLines[line - 1])}';
        if (!notes.contains(note)) notes.push(note);
      }
      if (notes.length >= 4) break;
    }
    return notes.length == 0 ? error : error + '\n' + notes.join('\n');
  }

  static function countLines(text:String):Int
  {
    return text.split('\n').length;
  }

  function rebuildUniforms(source:String):Void
  {
    uniformBox.removeAllComponents();
    uniformTypes.clear();
    declaredTypes.clear();
    final found:Array<{type:String, name:String}> = [];
    var position:Int = 0;
    while (UNIFORM_PATTERN.matchSub(source, position))
    {
      final type:String = UNIFORM_PATTERN.matched(1);
      final name:String = UNIFORM_PATTERN.matched(2);
      declaredTypes.set(name, type);
      var duplicate:Bool = false;
      for (entry in found)
      {
        if (entry.name == name) duplicate = true;
      }
      if (!AUTO_UNIFORMS.contains(name) && !duplicate) found.push({type: type, name: name});
      final matchedPosition = UNIFORM_PATTERN.matchedPos();
      position = matchedPosition.pos + matchedPosition.len;
    }

    if (found.length == 0)
    {
      uniformBox.addComponent(EditorUI.label('No editable uniforms.'));
      return;
    }

    for (entry in found)
    {
      final name:String = entry.name;
      final size:Int = componentCount(entry.type);
      final existing:Null<Array<Float>> = uniformValues.get(name);
      if (existing == null || existing.length != size)
      {
        uniformValues.set(name, size == 1 ? [ShaderTemplates.getDefaultUniform(name)] : ShaderTemplates.getDefaultVector(name, size));
      }
      uniformTypes.set(name, entry.type);
      final values:Array<Float> = uniformValues.get(name) ?? [0];

      final row:HBox = EditorUI.row();
      row.addComponent(EditorUI.label('$name (${entry.type})', 150));
      if (entry.type == 'bool')
      {
        final check:CheckBox = EditorUI.check('', values[0] != 0);
        check.onChange = function(_):Void
        {
          values[0] = check.selected ? 1 : 0;
          pushUniforms();
        };
        row.addComponent(check);
      }
      else
      {
        for (i in 0...size)
        {
          final index:Int = i;
          final stepper:NumberStepper = EditorUI.stepper(values[index], -10000, 10000, entry.type == 'int' ? 1 : (size > 1 ? 0.05 : 0.05), entry.type == 'int' ? 0 : 3);
          if (size > 1)
          {
            stepper.percentWidth = null;
            stepper.width = Std.int((PANEL_WIDTH - 190) / size);
          }
          stepper.onChange = function(_):Void
          {
            values[index] = EditorUI.stepperValue(stepper, 0);
            pushUniforms();
          };
          row.addComponent(stepper);
        }
      }
      uniformBox.addComponent(row);
    }
    pushUniforms();
  }

  static function componentCount(type:String):Int
  {
    return switch (type)
    {
      case 'vec2': 2;
      case 'vec3': 3;
      case 'vec4': 4;
      default: 1;
    };
  }

  function pushUniforms():Void
  {
    final current:Null<FlxRuntimeShader> = shader;
    if (current == null) return;
    for (name => values in uniformValues)
    {
      final type:Null<String> = uniformTypes.get(name);
      if (type == null) continue;
      try
      {
        switch (type)
        {
          case 'int':
            current.setInt(name, Std.int(values[0]));
          case 'bool':
            current.setBool(name, values[0] != 0);
          case 'float':
            current.setFloat(name, values[0]);
          default:
            current.setFloatArray(name, values.copy());
        }
      }
      catch (e:Dynamic) {}
    }
  }

  function pushAutoUniforms():Void
  {
    final current:Null<FlxRuntimeShader> = shader;
    if (current == null) return;
    try
    {
      if (declaredTypes.exists('iTime')) current.setFloat('iTime', shaderTime);
      final resolution:Null<String> = declaredTypes.get('iResolution');
      if (resolution != null)
      {
        final values:Array<Float> = [FlxG.width, FlxG.height, 1];
        current.setFloatArray('iResolution', values.slice(0, componentCount(resolution)));
      }
      final mouse:Null<String> = declaredTypes.get('iMouse');
      if (mouse != null)
      {
        final pressed:Float = FlxG.mouse.pressed ? 1 : 0;
        final values:Array<Float> = [FlxG.mouse.viewX, FlxG.height - FlxG.mouse.viewY, pressed, 0];
        current.setFloatArray('iMouse', values.slice(0, componentCount(mouse)));
      }
    }
    catch (e:Dynamic) {}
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
    FileUtil.browseForFile('Open Shader', [new FileFilter('GLSL Shader', '*.frag;*.glsl;*.fs')], function(file:funkin.util.FileUtil.SelectedFileData):Void
    {
      final text:Null<String> = file?.bytes?.toString();
      if (text == null)
      {
        setStatus('Could not read that file.');
        return;
      }
      lastFileName = haxe.io.Path.withoutExtension(file.name);
      exportNameField.text = lastFileName;
      fragmentArea.text = text;
      uniformValues.clear();
      if (ShaderTemplates.isShadertoy(text)) convertShadertoy();
      else
        compileAndApply();
    });
  }

  function saveShader():Void
  {
    final bytes:haxe.io.Bytes = haxe.io.Bytes.ofString(fragmentArea.text ?? '');
    FileUtil.saveFile('Save Shader', bytes, [new FileFilter('GLSL Fragment Shader', '*.frag')], function(path:String):Void
    {
      lastFileName = haxe.io.Path.withoutExtension(haxe.io.Path.withoutDirectory(path));
      exportNameField.text = lastFileName;
      setStatus('Saved to $path');
    }, null, '${exportName()}.frag');
  }

  function saveVertex():Void
  {
    final bytes:haxe.io.Bytes = haxe.io.Bytes.ofString(vertexArea.text ?? '');
    FileUtil.saveFile('Save Vertex Shader', bytes, [new FileFilter('GLSL Vertex Shader', '*.vert')], function(path:String):Void
    {
      setStatus('Saved to $path');
    }, null, '${exportName()}.vert');
  }

  function exportName():String
  {
    final name:String = StringTools.trim(exportNameField?.text ?? '');
    return name.length > 0 ? name : lastFileName;
  }

  function copyExport(lua:Bool):Void
  {
    final name:String = exportName();
    final lines:Array<String> = [];
    final targets:Array<{lua:String, hx:String}> = [];
    if (targetGame.selected) targets.push({lua: 'camera:game', hx: 'FlxG.camera'});
    if (targetHUD.selected) targets.push({lua: 'camera:hud', hx: 'PlayState.instance.camHUD'});
    if (targetBoyfriend.selected) targets.push({lua: 'boyfriend', hx: 'PlayState.instance.currentStage.getBoyfriend()'});
    if (targetGirlfriend.selected) targets.push({lua: 'gf', hx: 'PlayState.instance.currentStage.getGirlfriend()'});
    if (targetDad.selected) targets.push({lua: 'dad', hx: 'PlayState.instance.currentStage.getDad()'});
    if (targets.length == 0) targets.push({lua: 'camera:game', hx: 'FlxG.camera'});

    if (lua)
    {
      lines.push('function onCreatePost()');
      lines.push('  initLuaShader(\'$name\')');
      for (target in targets)
      {
        final owner:String = target.lua.startsWith('camera:') ? target.lua.substr(7) : target.lua;
        if (target.lua.startsWith('camera:')) lines.push('  setCameraShader(\'$owner\', \'$name\')');
        else
          lines.push('  setSpriteShader(\'$owner\', \'$name\')');
        for (uniform in uniformLines(true, owner)) lines.push('  $uniform');
      }
      lines.push('end');
    }
    else
    {
      lines.push('import flixel.addons.display.FlxRuntimeShader;');
      lines.push('import openfl.filters.ShaderFilter;');
      lines.push('import funkin.play.PlayState;');
      lines.push('');
      lines.push('var shader:FlxRuntimeShader = new FlxRuntimeShader(Assets.getText(Paths.frag(\'shaders/$name\')), null);');
      for (uniform in uniformLines(false, 'shader')) lines.push(uniform);
      for (target in targets)
      {
        if (target.lua.startsWith('camera:')) lines.push('${target.hx}.filters = [new ShaderFilter(shader)];');
        else
          lines.push('${target.hx}.shader = shader;');
      }
      if (declaredTypes.exists('iTime')) lines.push('// update with shader.setFloat(\'iTime\', time) in onUpdate');
    }
    lime.system.Clipboard.text = lines.join('\n');
    setStatus('Copied the ${lua ? 'Lua' : 'HScript'} code to the clipboard.');
  }

  function uniformLines(lua:Bool, owner:String):Array<String>
  {
    final result:Array<String> = [];
    for (name => values in uniformValues)
    {
      final type:Null<String> = uniformTypes.get(name);
      if (type == null) continue;
      final value:String = EditorUI.formatNumber(values[0], 3);
      if (lua)
      {
        result.push(switch (type)
        {
          case 'int': 'setShaderInt(\'$owner\', \'$name\', ${Std.int(values[0])})';
          case 'bool': 'setShaderBool(\'$owner\', \'$name\', ${values[0] != 0})';
          case 'float': 'setShaderFloat(\'$owner\', \'$name\', $value)';
          default: 'setShaderFloatArray(\'$owner\', \'$name\', {${[for (v in values) EditorUI.formatNumber(v, 3)].join(', ')}})';
        });
      }
      else
      {
        result.push(switch (type)
        {
          case 'int': '$owner.setInt(\'$name\', ${Std.int(values[0])});';
          case 'bool': '$owner.setBool(\'$name\', ${values[0] != 0});';
          case 'float': '$owner.setFloat(\'$name\', $value);';
          default: '$owner.setFloatArray(\'$name\', [${[for (v in values) EditorUI.formatNumber(v, 3)].join(', ')}]);';
        });
      }
    }
    return result;
  }

  function setStatus(text:String):Void
  {
    if (statusLabel != null) statusLabel.text = text;
  }

  function exitEditor():Void
  {
    clearShaderTargets();
    funkin.ui.debug.DebugMenuState.leaveEditor();
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    #if FLX_TOUCH
    if (funkin.util.TouchGestureUtil.update() && zoomStepper != null)
    {
      if (funkin.util.TouchGestureUtil.zoomRatio != 1)
      {
        zoomStepper.pos = Math.min(4, Math.max(0.1, EditorUI.stepperValue(zoomStepper, 1) * funkin.util.TouchGestureUtil.zoomRatio));
        applyZoom();
      }
      camGame.scroll.x -= funkin.util.TouchGestureUtil.panX / camGame.zoom;
      camGame.scroll.y -= funkin.util.TouchGestureUtil.panY / camGame.zoom;
    }
    #end

    if (!pauseTimeCheck.selected) shaderTime += elapsed * EditorUI.stepperValue(timeSpeedStepper, 1);
    timeLabel.text = 'iTime: ${EditorUI.formatNumber(shaderTime, 2)}';
    pushAutoUniforms();

    if (liveCheck.selected)
    {
      final fragment:String = fragmentArea.text ?? '';
      if (fragment != watchedFragment)
      {
        watchedFragment = fragment;
        liveDirty = true;
        liveTimer = 0;
      }
      if (liveDirty)
      {
        liveTimer += elapsed;
        if (liveTimer >= LIVE_DELAY && fragment != lastCompiledFragment) compile(true);
      }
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
