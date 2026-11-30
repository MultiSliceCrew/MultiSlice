package funkin.ui.debug.noteskin;

#if FEATURE_HAXEUI
import flixel.FlxSprite;
import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.util.FlxColor;
import funkin.data.notestyle.NoteStyleRegistry;
import funkin.graphics.FunkinCamera;
import funkin.input.Cursor;
import funkin.ui.debug.EditorUI;
import funkin.util.FileUtil;
import haxe.Json;
import haxe.ui.backend.flixel.UIState;
import haxe.ui.components.CheckBox;
import haxe.ui.components.DropDown;
import haxe.ui.components.Label;
import haxe.ui.components.NumberStepper;
import haxe.ui.components.TextField;
import haxe.ui.containers.HBox;
import haxe.ui.containers.ScrollView;
import haxe.ui.containers.VBox;
import haxe.ui.focus.FocusManager;

class NoteSkinEditorState extends UIState
{
  static final PANEL_WIDTH:Int = 440;

  static final DIRECTIONS:Array<String> = ['left', 'down', 'up', 'right'];

  static final SECTIONS:Array<String> = ['note', 'holdNote', 'noteStrumline', 'noteSplash', 'holdNoteCover'];

  static final STRUM_STATES:Array<String> = ['Static', 'Press', 'Confirm', 'ConfirmHold'];

  static final COVER_PARTS:Array<String> = ['start', 'hold', 'end'];

  static final SPACING:Float = 150;

  static final NO_FALLBACK:String = '(none)';

  static final STYLE_PATH:String = 'gameplay/notestyles/';

  var data:Dynamic;

  var styleId:String = 'funkin';

  var rawStyles:Map<String, Dynamic> = [];

  var graphics:Map<String, FlxGraphic> = [];

  var atlases:Map<String, FlxAtlasFrames> = [];

  var camPreview:FunkinCamera;

  var camUI:FunkinCamera;

  var previewSprites:Array<FlxSprite> = [];

  var strums:Array<Null<NoteSkinPreviewSprite>> = [];

  var notes:Array<Null<NoteSkinPreviewSprite>> = [];

  var splashes:Array<Null<NoteSkinPreviewSprite>> = [];

  var covers:Array<Null<NoteSkinPreviewSprite>> = [];

  var splashCounts:Array<Int> = [0, 0, 0, 0];

  var strumStates:Array<String> = ['Static', 'Static', 'Static', 'Static'];

  var coverStates:Array<String> = ['', '', '', ''];

  var animKeys:Array<String> = [];

  var animPaths:Map<String, Array<Dynamic>> = [];

  var rebuildTimer:Float = -1;

  var syncing:Bool = false;

  var styleDropDown:DropDown;

  var idField:TextField;

  var nameField:TextField;

  var authorField:TextField;

  var fallbackDropDown:DropDown;

  var sectionDropDown:DropDown;

  var sectionInfo:Label;

  var assetField:TextField;

  var scaleStepper:NumberStepper;

  var alphaStepper:NumberStepper;

  var offsetXStepper:NumberStepper;

  var offsetYStepper:NumberStepper;

  var pixelCheck:CheckBox;

  var animatedCheck:CheckBox;

  var enabledCheck:CheckBox;

  var splashRow:HBox;

  var splashFpsStepper:NumberStepper;

  var splashVarianceStepper:NumberStepper;

  var animBox:VBox;

  var animDropDown:DropDown;

  var prefixField:TextField;

  var atlasDropDown:DropDown;

  var fpsStepper:NumberStepper;

  var loopedCheck:CheckBox;

  var flipXCheck:CheckBox;

  var animOffsetXStepper:NumberStepper;

  var animOffsetYStepper:NumberStepper;

  var coverAssetRow:HBox;

  var coverAssetField:TextField;

  var variantRow:HBox;

  var zoomStepper:NumberStepper;

  var statusLabel:Label;

  public function new(?initialStyle:String)
  {
    super();
    if (initialStyle != null) styleId = initialStyle;
  }

  override public function create():Void
  {
    FlxG.sound.music?.stop();

    final camBackground:FunkinCamera = new FunkinCamera('noteSkinBackground');
    camBackground.bgColor = 0xFF101018;
    camPreview = new FunkinCamera('noteSkinPreview', PANEL_WIDTH, 0, FlxG.width - PANEL_WIDTH, FlxG.height);
    camPreview.bgColor = 0xFF262636;
    camUI = new FunkinCamera('noteSkinUI');
    camUI.bgColor.alpha = 0;

    FlxG.cameras.reset(camBackground);
    FlxG.cameras.add(camPreview, true);
    FlxG.cameras.add(camUI, false);
    FlxG.cameras.setDefaultDrawTarget(camBackground, false);
    FlxG.cameras.setDefaultDrawTarget(camPreview, true);

    super.create();

    root.cameras = [camUI];
    root.scrollFactor.set();

    buildPanel();

    if (!loadStyle(styleId)) newStyle();

    #if FEATURE_TOUCH_CONTROLS
    addBackButton(FlxG.width - 230, FlxG.height - 160, FlxColor.WHITE, exitEditor, 0.5);
    #end

    Cursor.show();
  }

  function buildPanel():Void
  {
    final scroll:ScrollView = new ScrollView();
    scroll.width = PANEL_WIDTH;
    scroll.height = FlxG.height;
    scroll.percentContentWidth = 100;
    if (funkin.ui.haxeui.HaxeUITouch.enabled) scroll.scrollMode = haxe.ui.constants.ScrollMode.INERTIAL;
    scroll.cameras = [camUI];
    scroll.scrollFactor.set();
    add(scroll);

    final panel:VBox = new VBox();
    panel.percentWidth = 100;
    panel.customStyle.paddingLeft = 8;
    panel.customStyle.paddingRight = 8;
    panel.customStyle.paddingTop = 8;
    panel.customStyle.paddingBottom = 8;
    scroll.addComponent(panel);

    panel.addComponent(EditorUI.title('Note Skin Editor'));

    final fileRow:HBox = EditorUI.row();
    fileRow.addComponent(EditorUI.button('New', newStyle));
    fileRow.addComponent(EditorUI.button('Open', openFile));
    fileRow.addComponent(EditorUI.button('Save', saveFile));
    fileRow.addComponent(EditorUI.button('Validate', () -> validate(true)));
    panel.addComponent(fileRow);

    styleDropDown = EditorUI.dropDown(listStyles(), true);
    panel.addComponent(EditorUI.labeled('Note Style', styleDropDown));
    final loadRow:HBox = EditorUI.row();
    loadRow.addComponent(EditorUI.button('Load Style', () -> loadStyle(EditorUI.selectedId(styleDropDown, styleId))));
    loadRow.addComponent(EditorUI.button('Duplicate', duplicateStyle));
    panel.addComponent(loadRow);

    panel.addComponent(EditorUI.title('Info'));
    idField = EditorUI.textField('', 'my-noteskin');
    idField.onChange = _ -> if (!syncing) styleId = cleanId(idField.text);
    panel.addComponent(EditorUI.labeled('ID', idField));
    nameField = EditorUI.textField('');
    nameField.onChange = _ -> if (!syncing) data.name = nameField.text;
    panel.addComponent(EditorUI.labeled('Name', nameField));
    authorField = EditorUI.textField('');
    authorField.onChange = _ -> if (!syncing) data.author = authorField.text;
    panel.addComponent(EditorUI.labeled('Author', authorField));
    fallbackDropDown = EditorUI.dropDown([NO_FALLBACK].concat(listStyles()), true);
    fallbackDropDown.onChange = _ -> applyFallback();
    panel.addComponent(EditorUI.labeled('Fallback', fallbackDropDown));

    panel.addComponent(EditorUI.title('Asset'));
    sectionDropDown = EditorUI.dropDown(SECTIONS);
    sectionDropDown.onChange = _ -> if (!syncing) refreshSectionFields();
    panel.addComponent(EditorUI.labeled('Section', sectionDropDown));
    sectionInfo = EditorUI.wrapLabel('');
    panel.addComponent(sectionInfo);
    final sectionRow:HBox = EditorUI.row();
    sectionRow.addComponent(EditorUI.button('Make Own Copy', () -> {
      ensureSection(currentSection());
      refreshSectionFields();
    }));
    sectionRow.addComponent(EditorUI.button('Use Fallback', removeSection));
    panel.addComponent(sectionRow);

    assetField = EditorUI.textField('', 'shared:notes');
    assetField.onChange = _ -> applySectionField('assetPath', assetField.text);
    panel.addComponent(EditorUI.labeled('Asset Path', assetField));

    scaleStepper = EditorUI.stepper(1, 0.05, 20, 0.05, 2);
    scaleStepper.onChange = _ -> applySectionField('scale', EditorUI.stepperValue(scaleStepper, 1));
    panel.addComponent(EditorUI.labeled('Scale', scaleStepper));
    alphaStepper = EditorUI.stepper(1, 0, 1, 0.05, 2);
    alphaStepper.onChange = _ -> applySectionField('alpha', EditorUI.stepperValue(alphaStepper, 1));
    panel.addComponent(EditorUI.labeled('Alpha', alphaStepper));
    offsetXStepper = EditorUI.stepper(0, -9999, 9999, 1, 1);
    offsetXStepper.onChange = _ -> applySectionOffsets();
    panel.addComponent(EditorUI.labeled('Offset X', offsetXStepper));
    offsetYStepper = EditorUI.stepper(0, -9999, 9999, 1, 1);
    offsetYStepper.onChange = _ -> applySectionOffsets();
    panel.addComponent(EditorUI.labeled('Offset Y', offsetYStepper));

    final flagRow:HBox = EditorUI.row();
    pixelCheck = EditorUI.check('Pixel', false, value -> applySectionField('isPixel', value));
    animatedCheck = EditorUI.check('Animated', false, value -> applySectionField('animated', value));
    enabledCheck = EditorUI.check('Enabled', true, value -> applySectionData('enabled', value));
    flagRow.addComponent(pixelCheck);
    flagRow.addComponent(animatedCheck);
    flagRow.addComponent(enabledCheck);
    panel.addComponent(flagRow);

    splashRow = EditorUI.row();
    splashFpsStepper = EditorUI.stepper(24, 1, 120, 1, 0);
    splashFpsStepper.onChange = _ -> applySectionData('framerateDefault', Std.int(EditorUI.stepperValue(splashFpsStepper, 24)));
    splashVarianceStepper = EditorUI.stepper(2, 0, 60, 1, 0);
    splashVarianceStepper.onChange = _ -> applySectionData('framerateVariance', Std.int(EditorUI.stepperValue(splashVarianceStepper, 2)));
    splashRow.addComponent(EditorUI.label('FPS', 40));
    splashRow.addComponent(splashFpsStepper);
    splashRow.addComponent(EditorUI.label('Variance', 70));
    splashRow.addComponent(splashVarianceStepper);
    panel.addComponent(splashRow);

    animBox = new VBox();
    animBox.percentWidth = 100;
    panel.addComponent(animBox);
    animBox.addComponent(EditorUI.title('Animation'));
    animDropDown = EditorUI.dropDown([]);
    animDropDown.onChange = _ -> if (!syncing) refreshAnimFields();
    animBox.addComponent(EditorUI.labeled('Animation', animDropDown));
    prefixField = EditorUI.textField('', 'arrowLEFT');
    prefixField.onChange = _ -> applyAnimField('prefix', prefixField.text);
    animBox.addComponent(EditorUI.labeled('Prefix', prefixField));
    atlasDropDown = EditorUI.dropDown([], true);
    atlasDropDown.onChange = _ -> pickAtlasPrefix();
    animBox.addComponent(EditorUI.labeled('From Atlas', atlasDropDown));
    fpsStepper = EditorUI.stepper(24, 1, 120, 1, 0);
    fpsStepper.onChange = _ -> applyAnimField('frameRate', Std.int(EditorUI.stepperValue(fpsStepper, 24)));
    animBox.addComponent(EditorUI.labeled('Frame Rate', fpsStepper));
    final animFlags:HBox = EditorUI.row();
    loopedCheck = EditorUI.check('Looped', false, value -> applyAnimField('looped', value));
    flipXCheck = EditorUI.check('Flip X', false, value -> applyAnimField('flipX', value));
    animFlags.addComponent(loopedCheck);
    animFlags.addComponent(flipXCheck);
    animBox.addComponent(animFlags);
    animOffsetXStepper = EditorUI.stepper(0, -9999, 9999, 1, 1);
    animOffsetXStepper.onChange = _ -> applyAnimOffsets();
    animBox.addComponent(EditorUI.labeled('Anim Offset X', animOffsetXStepper));
    animOffsetYStepper = EditorUI.stepper(0, -9999, 9999, 1, 1);
    animOffsetYStepper.onChange = _ -> applyAnimOffsets();
    animBox.addComponent(EditorUI.labeled('Anim Offset Y', animOffsetYStepper));
    coverAssetField = EditorUI.textField('', 'holdCoverRed');
    coverAssetField.onChange = _ -> applyCoverAsset();
    coverAssetRow = EditorUI.labeled('Direction Asset', coverAssetField);
    animBox.addComponent(coverAssetRow);
    variantRow = EditorUI.row();
    variantRow.addComponent(EditorUI.button('Add Variant', addSplashVariant));
    variantRow.addComponent(EditorUI.button('Remove Variant', removeSplashVariant));
    animBox.addComponent(variantRow);

    panel.addComponent(EditorUI.title('Preview'));
    final strumRow:HBox = EditorUI.row();
    strumRow.addComponent(EditorUI.button('Static', () -> setAllStrums('Static')));
    strumRow.addComponent(EditorUI.button('Press', () -> setAllStrums('Press')));
    strumRow.addComponent(EditorUI.button('Confirm', () -> setAllStrums('Confirm')));
    panel.addComponent(strumRow);
    final effectRow:HBox = EditorUI.row();
    effectRow.addComponent(EditorUI.button('Splash', () -> for (i in 0...4) playSplash(i)));
    effectRow.addComponent(EditorUI.button('Hold Cover', () -> for (i in 0...4) startCover(i)));
    effectRow.addComponent(EditorUI.button('Release', () -> for (i in 0...4) endCover(i)));
    panel.addComponent(effectRow);
    zoomStepper = EditorUI.stepper(1, 0.25, 3, 0.05, 2);
    panel.addComponent(EditorUI.labeled('Zoom', zoomStepper));
    panel.addComponent(EditorUI.wrapLabel('Arrow keys or D F J K hit the notes. Ctrl+S saves, Esc leaves.'));

    statusLabel = EditorUI.wrapLabel('');
    statusLabel.customStyle.marginTop = 6;
    panel.addComponent(statusLabel);
  }

  function listStyles():Array<String>
  {
    return EditorUI.sorted(NoteStyleRegistry.instance.listEntryIds());
  }

  function cleanId(text:String):String
  {
    final trimmed:String = StringTools.trim(text ?? '');
    return trimmed == '' ? 'noteskin' : ~/[^A-Za-z0-9_\-]/g.replace(trimmed, '-');
  }

  function readRawStyle(id:String):Null<Dynamic>
  {
    if (id == null || id == '') return null;
    if (rawStyles.exists(id)) return rawStyles.get(id);
    var result:Null<Dynamic> = null;
    try
    {
      final file = funkin.modding.compat.RegistryData.loadEntryData(id, '', STYLE_PATH, true);
      result = Json.parse(file.contents);
    }
    catch (_:Dynamic)
    {
      result = null;
    }
    rawStyles.set(id, result);
    return result;
  }

  function loadStyle(id:String):Bool
  {
    rawStyles.remove(id);
    final raw:Null<Dynamic> = readRawStyle(id);
    if (raw == null)
    {
      setStatus('Could not read note style "$id".');
      return false;
    }
    styleId = id;
    setData(copy(raw));
    setStatus('Loaded "$id".');
    return true;
  }

  function newStyle():Void
  {
    styleId = 'new-noteskin';
    setData({
      version: Std.string(NoteStyleRegistry.NOTE_STYLE_DATA_VERSION),
      name: 'New Note Skin',
      author: '',
      fallback: 'funkin',
      assets: {}
    });
    setStatus('New note skin. Everything comes from the fallback until you make your own copy of a section.');
  }

  function duplicateStyle():Void
  {
    final source:String = EditorUI.selectedId(styleDropDown, styleId);
    if (!loadStyle(source)) return;
    styleId = '$source-copy';
    data.name = '${data.name ?? source} Copy';
    data.fallback = source;
    refreshInfoFields();
    setStatus('Duplicated "$source". It falls back to the original for anything you remove.');
  }

  function setData(value:Dynamic):Void
  {
    data = value;
    if (data.assets == null) data.assets = {};
    refreshInfoFields();
    refreshSectionFields();
    rebuildPreview();
  }

  function refreshInfoFields():Void
  {
    syncing = true;
    idField.text = styleId;
    nameField.text = data.name ?? '';
    authorField.text = data.author ?? '';
    if (!EditorUI.select(fallbackDropDown, data.fallback ?? NO_FALLBACK)) EditorUI.select(fallbackDropDown, NO_FALLBACK);
    EditorUI.select(styleDropDown, styleId);
    syncing = false;
  }

  function applyFallback():Void
  {
    if (syncing) return;
    final selected:String = EditorUI.selectedId(fallbackDropDown, NO_FALLBACK);
    if (selected == NO_FALLBACK) Reflect.deleteField(data, 'fallback');
    else if (selected == styleId) setStatus('A note style cannot fall back to itself.');
    else data.fallback = selected;
    refreshSectionFields();
    queueRebuild();
  }

  function currentSection():String
  {
    return EditorUI.selectedId(sectionDropDown, 'note');
  }

  function ownSection(name:String):Null<Dynamic>
  {
    return Reflect.field(data.assets, name);
  }

  function resolveSection(name:String):Null<Dynamic>
  {
    final own:Null<Dynamic> = ownSection(name);
    if (own != null) return own;
    return inheritedSection(name);
  }

  function inheritedSection(name:String):Null<Dynamic>
  {
    var fallbackId:Null<String> = data.fallback;
    var depth:Int = 0;
    while (fallbackId != null && depth < 8)
    {
      final style:Null<Dynamic> = readRawStyle(fallbackId);
      if (style == null) return null;
      final section:Null<Dynamic> = style.assets == null ? null : Reflect.field(style.assets, name);
      if (section != null) return section;
      fallbackId = style.fallback;
      depth++;
    }
    return null;
  }

  function ensureSection(name:String):Dynamic
  {
    var section:Null<Dynamic> = ownSection(name);
    if (section == null)
    {
      final inherited:Null<Dynamic> = inheritedSection(name);
      section = inherited == null ? {assetPath: ''} : copy(inherited);
      Reflect.setField(data.assets, name, section);
    }
    return section;
  }

  function removeSection():Void
  {
    final name:String = currentSection();
    Reflect.deleteField(data.assets, name);
    refreshSectionFields();
    queueRebuild();
    setStatus('"$name" now comes from the fallback.');
  }

  function refreshSectionFields():Void
  {
    syncing = true;
    final name:String = currentSection();
    final own:Bool = ownSection(name) != null;
    final section:Null<Dynamic> = resolveSection(name);
    sectionInfo.text = own ? 'This skin has its own "$name" data.' : (section != null ? '"$name" is inherited from the fallback. Editing makes a copy.' : '"$name" is not set anywhere yet.');
    assetField.text = section?.assetPath ?? '';
    scaleStepper.pos = number(section?.scale, 1);
    alphaStepper.pos = number(section?.alpha, 1);
    final offsets:Array<Float> = pair(section?.offsets);
    offsetXStepper.pos = offsets[0];
    offsetYStepper.pos = offsets[1];
    pixelCheck.selected = section?.isPixel == true;
    animatedCheck.selected = section?.animated == true;
    final sectionData:Null<Dynamic> = section?.data;
    final hasToggle:Bool = name == 'noteSplash' || name == 'holdNoteCover';
    enabledCheck.hidden = !hasToggle;
    enabledCheck.selected = sectionData?.enabled != false;
    splashRow.hidden = name != 'noteSplash';
    splashFpsStepper.pos = number(sectionData?.framerateDefault, 24);
    splashVarianceStepper.pos = number(sectionData?.framerateVariance, 2);
    syncing = false;
    rebuildAnimKeys();
  }

  function rebuildAnimKeys():Void
  {
    final name:String = currentSection();
    final section:Null<Dynamic> = resolveSection(name);
    animKeys = [];
    animPaths.clear();
    switch (name)
    {
      case 'note':
        for (dir in DIRECTIONS) addAnimKey(dir, ['data', dir]);
      case 'noteStrumline':
        for (dir in DIRECTIONS)
          for (state in STRUM_STATES)
            addAnimKey(dir + state, ['data', dir + state]);
      case 'noteSplash':
        for (dir in DIRECTIONS)
        {
          final list:Null<Array<Dynamic>> = navigate(section, ['data', dir + 'Splashes'], false);
          final count:Int = list == null ? 1 : Std.int(Math.max(1, list.length));
          for (i in 0...count)
            addAnimKey('$dir splash ${i + 1}', ['data', dir + 'Splashes', i]);
        }
      case 'holdNoteCover':
        for (dir in DIRECTIONS)
          for (part in COVER_PARTS)
            addAnimKey('$dir $part', ['data', dir, part]);
      default:
    }
    animBox.hidden = animKeys.length == 0;
    variantRow.hidden = name != 'noteSplash';
    coverAssetRow.hidden = name != 'holdNoteCover';
    syncing = true;
    final previous:String = EditorUI.selectedId(animDropDown, '');
    EditorUI.setItems(animDropDown, animKeys, previous);
    syncing = false;
    refreshAtlasPrefixes();
    refreshAnimFields();
  }

  function addAnimKey(key:String, path:Array<Dynamic>):Void
  {
    animKeys.push(key);
    animPaths.set(key, path);
  }

  function currentAnimKey():Null<String>
  {
    if (animKeys.length == 0) return null;
    return EditorUI.selectedId(animDropDown, animKeys[0]);
  }

  function currentDirection():String
  {
    final key:Null<String> = currentAnimKey();
    if (key == null) return 'left';
    for (dir in DIRECTIONS)
      if (StringTools.startsWith(key, dir)) return dir;
    return 'left';
  }

  function refreshAnimFields():Void
  {
    final key:Null<String> = currentAnimKey();
    final path:Null<Array<Dynamic>> = key == null ? null : animPaths.get(key);
    final anim:Null<Dynamic> = path == null ? null : navigate(resolveSection(currentSection()), path, false);
    syncing = true;
    prefixField.text = anim?.prefix ?? '';
    fpsStepper.pos = number(anim?.frameRate, 24);
    loopedCheck.selected = anim?.looped == true;
    flipXCheck.selected = anim?.flipX == true;
    final offsets:Array<Float> = pair(anim?.offsets);
    animOffsetXStepper.pos = offsets[0];
    animOffsetYStepper.pos = offsets[1];
    coverAssetField.text = navigate(resolveSection(currentSection()), ['data', currentDirection(), 'assetPath'], false) ?? '';
    syncing = false;
  }

  function refreshAtlasPrefixes():Void
  {
    final section:Null<Dynamic> = resolveSection(currentSection());
    var asset:Null<String> = section?.assetPath;
    if (currentSection() == 'holdNoteCover')
    {
      final direct:Null<String> = navigate(section, ['data', currentDirection(), 'assetPath'], false);
      if (direct != null && direct != '') asset = direct;
    }
    final frames:Null<FlxAtlasFrames> = loadAtlas(asset);
    final prefixes:Array<String> = [];
    if (frames != null)
    {
      final seen:Map<String, Bool> = [];
      for (frame in frames.frames)
      {
        if (frame == null || frame.name == null) continue;
        final prefix:String = ~/[0-9]+(\.png)?$/.replace(frame.name, '');
        if (!seen.exists(prefix))
        {
          seen.set(prefix, true);
          prefixes.push(prefix);
        }
      }
    }
    syncing = true;
    EditorUI.setItems(atlasDropDown, EditorUI.sorted(prefixes));
    atlasDropDown.selectedIndex = -1;
    syncing = false;
  }

  function pickAtlasPrefix():Void
  {
    if (syncing) return;
    final item:Dynamic = atlasDropDown.selectedItem;
    if (item == null || item.id == null) return;
    prefixField.text = Std.string(item.id);
    applyAnimField('prefix', prefixField.text);
  }

  function applySectionField(field:String, value:Dynamic):Void
  {
    if (syncing) return;
    Reflect.setField(ensureSection(currentSection()), field, value);
    markSectionOwned();
    if (field == 'assetPath') refreshAtlasPrefixes();
    queueRebuild();
  }

  function applySectionOffsets():Void
  {
    if (syncing) return;
    applySectionField('offsets', [EditorUI.stepperValue(offsetXStepper, 0), EditorUI.stepperValue(offsetYStepper, 0)]);
  }

  function applySectionData(field:String, value:Dynamic):Void
  {
    if (syncing) return;
    final target:Dynamic = navigate(ensureSection(currentSection()), ['data'], true);
    Reflect.setField(target, field, value);
    markSectionOwned();
    queueRebuild();
  }

  function applyAnimField(field:String, value:Dynamic):Void
  {
    if (syncing) return;
    final key:Null<String> = currentAnimKey();
    if (key == null) return;
    final anim:Dynamic = navigate(ensureSection(currentSection()), animPaths.get(key), true);
    if (field == 'flipX' && value == false) Reflect.deleteField(anim, field);
    else Reflect.setField(anim, field, value);
    markSectionOwned();
    queueRebuild();
  }

  function applyAnimOffsets():Void
  {
    if (syncing) return;
    applyAnimField('offsets', [EditorUI.stepperValue(animOffsetXStepper, 0), EditorUI.stepperValue(animOffsetYStepper, 0)]);
  }

  function applyCoverAsset():Void
  {
    if (syncing) return;
    final target:Dynamic = navigate(ensureSection('holdNoteCover'), ['data', currentDirection()], true);
    final value:String = StringTools.trim(coverAssetField.text ?? '');
    if (value == '') Reflect.deleteField(target, 'assetPath');
    else target.assetPath = value;
    markSectionOwned();
    refreshAtlasPrefixes();
    queueRebuild();
  }

  function addSplashVariant():Void
  {
    final dir:String = currentDirection();
    final list:Array<Dynamic> = navigate(ensureSection('noteSplash'), ['data', dir + 'Splashes'], true);
    list.push(list.length > 0 ? copy(list[list.length - 1]) : {prefix: ''});
    markSectionOwned();
    rebuildAnimKeys();
    EditorUI.select(animDropDown, '$dir splash ${list.length}');
    queueRebuild();
  }

  function removeSplashVariant():Void
  {
    final dir:String = currentDirection();
    final list:Array<Dynamic> = navigate(ensureSection('noteSplash'), ['data', dir + 'Splashes'], true);
    if (list.length <= 1)
    {
      setStatus('Each direction keeps at least one splash.');
      return;
    }
    list.pop();
    markSectionOwned();
    rebuildAnimKeys();
    queueRebuild();
  }

  function markSectionOwned():Void
  {
    sectionInfo.text = 'This skin has its own "${currentSection()}" data.';
  }

  function navigate(root:Null<Dynamic>, path:Array<Dynamic>, create:Bool):Dynamic
  {
    var current:Dynamic = root;
    for (i in 0...path.length)
    {
      if (current == null) return null;
      final segment:Dynamic = path[i];
      final isIndex:Bool = Std.isOfType(segment, Int);
      var next:Dynamic = null;
      if (isIndex)
      {
        if (Std.isOfType(current, Array))
        {
          final list:Array<Dynamic> = cast current;
          final index:Int = cast segment;
          if (index < list.length) next = list[index];
        }
      }
      else
      {
        next = Reflect.field(current, Std.string(segment));
      }
      if (next == null && create)
      {
        next = (i + 1 < path.length && Std.isOfType(path[i + 1], Int)) ? [] : {};
        if (isIndex)
        {
          if (!Std.isOfType(current, Array)) return null;
          final list:Array<Dynamic> = cast current;
          final index:Int = cast segment;
          while (list.length < index) list.push({prefix: ''});
          if (index < list.length) list[index] = next;
          else list.push(next);
        }
        else
        {
          Reflect.setField(current, Std.string(segment), next);
        }
      }
      current = next;
    }
    return current;
  }

  function copy(value:Dynamic):Dynamic
  {
    return value == null ? null : Json.parse(Json.stringify(value));
  }

  function number(value:Dynamic, fallback:Float):Float
  {
    if (value == null) return fallback;
    if (Std.isOfType(value, Float) || Std.isOfType(value, Int)) return value;
    final parsed:Float = Std.parseFloat(Std.string(value));
    return Math.isNaN(parsed) ? fallback : parsed;
  }

  function pair(value:Dynamic):Array<Float>
  {
    if (value == null || !Std.isOfType(value, Array)) return [0, 0];
    final list:Array<Dynamic> = cast value;
    return [number(list[0], 0), number(list[1], 0)];
  }

  function buildPath(raw:String, ext:String):funkin.assets.Paths.AssetPath
  {
    var filePath:String = haxe.io.Path.withoutExtension(raw);
    var library:Null<String> = null;
    final parts:Array<String> = filePath.split(Constants.LIBRARY_SEPARATOR);
    if (parts.length == 2)
    {
      library = parts[0];
      filePath = parts[1];
    }
    return funkin.assets.Paths.file(filePath, ext, false, library);
  }

  function loadGraphic(raw:Null<String>):Null<FlxGraphic>
  {
    if (raw == null || StringTools.trim(raw) == '') return null;
    if (graphics.exists(raw)) return graphics.get(raw);
    var result:Null<FlxGraphic> = null;
    try
    {
      final path = buildPath(raw, 'png');
      if (path.exists())
      {
        final key:String = path.toString();
        final bitmap:Null<openfl.display.BitmapData> = openfl.utils.Assets.getBitmapData(key, false);
        if (bitmap != null)
        {
          result = FlxGraphic.fromBitmapData(bitmap, false, 'noteskin-editor:$key', false);
          result.persist = true;
          result.destroyOnNoUse = false;
        }
      }
    }
    catch (_:Dynamic)
    {
      result = null;
    }
    graphics.set(raw, result);
    return result;
  }

  function loadAtlas(raw:Null<String>):Null<FlxAtlasFrames>
  {
    if (raw == null || StringTools.trim(raw) == '') return null;
    if (atlases.exists(raw)) return atlases.get(raw);
    var result:Null<FlxAtlasFrames> = null;
    final graphic:Null<FlxGraphic> = loadGraphic(raw);
    if (graphic != null)
    {
      try
      {
        final xmlPath = buildPath(raw, 'xml');
        if (xmlPath.exists()) result = FlxAtlasFrames.fromSparrow(graphic, openfl.utils.Assets.getText(xmlPath.toString()));
      }
      catch (_:Dynamic)
      {
        result = null;
      }
    }
    atlases.set(raw, result);
    return result;
  }

  function queueRebuild():Void
  {
    rebuildTimer = 0.25;
  }

  function clearPreview():Void
  {
    for (sprite in previewSprites)
    {
      remove(sprite, true);
      sprite.destroy();
    }
    previewSprites = [];
    strums = [null, null, null, null];
    notes = [null, null, null, null];
    splashes = [null, null, null, null];
    covers = [null, null, null, null];
  }

  function rebuildPreview():Void
  {
    rebuildTimer = -1;
    clearPreview();

    final width:Float = FlxG.width - PANEL_WIDTH;
    final strumY:Float = 150;
    final noteY:Float = 340;
    final holdY:Float = 540;

    final strumSection:Null<Dynamic> = resolveSection('noteStrumline');
    final noteSection:Null<Dynamic> = resolveSection('note');
    final splashSection:Null<Dynamic> = resolveSection('noteSplash');
    final coverSection:Null<Dynamic> = resolveSection('holdNoteCover');
    final holdSection:Null<Dynamic> = resolveSection('holdNote');
    var missing:Array<String> = [];

    for (i in 0...4)
    {
      final dir:String = DIRECTIONS[i];
      final centerX:Float = width / 2 + (i - 1.5) * SPACING;

      final strum:Null<NoteSkinPreviewSprite> = makeSprite(strumSection, null, centerX, strumY);
      if (strum != null)
      {
        for (state in STRUM_STATES)
          addAnim(strum, state, navigate(strumSection, ['data', dir + state], false), 24);
        strums[i] = strum;
        if (!strum.playAnim(strumStates[i])) strum.playAnim('Static');
      }
      else if (i == 0) missing.push('strums');

      final note:Null<NoteSkinPreviewSprite> = makeSprite(noteSection, null, centerX, noteY);
      if (note != null)
      {
        addAnim(note, 'scroll', navigate(noteSection, ['data', dir], false), 24);
        note.playAnim('scroll');
        notes[i] = note;
      }
      else if (i == 0) missing.push('notes');

      if (splashSection != null && navigate(splashSection, ['data', 'enabled'], false) != false)
      {
        final splash:Null<NoteSkinPreviewSprite> = makeSprite(splashSection, null, centerX, strumY);
        if (splash != null)
        {
          final list:Null<Array<Dynamic>> = navigate(splashSection, ['data', dir + 'Splashes'], false);
          final fps:Float = number(navigate(splashSection, ['data', 'framerateDefault'], false), 24);
          var count:Int = 0;
          if (list != null)
          {
            for (j in 0...list.length)
            {
              if (addAnim(splash, 'splash$j', list[j], fps)) count++;
            }
          }
          splashCounts[i] = count;
          splash.visible = false;
          splashes[i] = splash;
        }
      }

      if (coverSection != null && navigate(coverSection, ['data', 'enabled'], false) != false)
      {
        final direct:Null<String> = navigate(coverSection, ['data', dir, 'assetPath'], false);
        final cover:Null<NoteSkinPreviewSprite> = makeSprite(coverSection, direct, centerX, strumY);
        if (cover != null)
        {
          for (part in COVER_PARTS)
            addAnim(cover, part, navigate(coverSection, ['data', dir, part], false), 24);
          cover.visible = false;
          covers[i] = cover;
        }
      }

      if (coverStates[i] != '') resumeCover(i);
    }

    if (holdSection != null)
    {
      final graphic:Null<FlxGraphic> = loadGraphic(holdSection.assetPath);
      if (graphic != null)
      {
        final hold:NoteSkinPreviewSprite = new NoteSkinPreviewSprite();
        hold.loadGraphic(graphic);
        final scale:Float = number(holdSection.scale, 1);
        hold.scale.set(scale, scale);
        hold.antialiasing = holdSection.isPixel != true;
        hold.alpha = number(holdSection.alpha, 1);
        hold.centerX = width / 2;
        hold.centerY = holdY;
        hold.realign();
        addPreview(hold);
      }
      else missing.push('hold notes');
    }

    if (missing.length > 0) setStatus('Could not load the ${missing.join(', ')} texture. Check the asset path.');
  }

  function makeSprite(section:Null<Dynamic>, assetOverride:Null<String>, centerX:Float, centerY:Float):Null<NoteSkinPreviewSprite>
  {
    if (section == null) return null;
    final asset:Null<String> = (assetOverride != null && assetOverride != '') ? assetOverride : section.assetPath;
    final frames:Null<FlxAtlasFrames> = loadAtlas(asset);
    if (frames == null) return null;
    final sprite:NoteSkinPreviewSprite = new NoteSkinPreviewSprite();
    sprite.frames = frames;
    final scale:Float = number(section.scale, 1);
    sprite.scale.set(scale, scale);
    sprite.antialiasing = section.isPixel != true;
    sprite.alpha = number(section.alpha, 1);
    sprite.baseOffsets = pair(section.offsets);
    sprite.centerX = centerX;
    sprite.centerY = centerY;
    addPreview(sprite);
    return sprite;
  }

  function addPreview(sprite:FlxSprite):Void
  {
    sprite.cameras = [camPreview];
    add(sprite);
    previewSprites.push(sprite);
  }

  function addAnim(sprite:NoteSkinPreviewSprite, name:String, anim:Null<Dynamic>, defaultFps:Float):Bool
  {
    if (anim == null || anim.prefix == null || anim.prefix == '') return false;
    final prefix:String = Std.string(anim.prefix);
    final fps:Float = number(anim.frameRate, defaultFps);
    final looped:Bool = anim.looped == true;
    final indices:Null<Array<Int>> = Std.isOfType(anim.frameIndices, Array) ? cast anim.frameIndices : null;
    if (indices != null && indices.length > 0) sprite.animation.addByIndices(name, prefix, indices, '', fps, looped, anim.flipX == true, anim.flipY == true);
    else sprite.animation.addByPrefix(name, prefix, fps, looped, anim.flipX == true, anim.flipY == true);
    if (sprite.animation.getByName(name) == null || sprite.animation.getByName(name).numFrames == 0)
    {
      sprite.animation.remove(name);
      return false;
    }
    sprite.animOffsets.set(name, pair(anim.offsets));
    return true;
  }

  function setAllStrums(state:String):Void
  {
    for (i in 0...4) setStrum(i, state);
  }

  function setStrum(index:Int, state:String):Void
  {
    strumStates[index] = state;
    final strum:Null<NoteSkinPreviewSprite> = strums[index];
    if (strum == null) return;
    if (!strum.playAnim(state)) strum.playAnim('Static');
  }

  function playSplash(index:Int):Void
  {
    final splash:Null<NoteSkinPreviewSprite> = splashes[index];
    if (splash == null || splashCounts[index] == 0) return;
    splash.visible = true;
    splash.playAnim('splash${FlxG.random.int(0, splashCounts[index] - 1)}');
  }

  function startCover(index:Int):Void
  {
    coverStates[index] = 'start';
    resumeCover(index);
  }

  function resumeCover(index:Int):Void
  {
    final cover:Null<NoteSkinPreviewSprite> = covers[index];
    if (cover == null) return;
    cover.visible = true;
    if (!cover.playAnim(coverStates[index]))
    {
      coverStates[index] = 'hold';
      if (!cover.playAnim('hold')) cover.visible = false;
    }
  }

  function endCover(index:Int):Void
  {
    if (coverStates[index] == '') return;
    coverStates[index] = 'end';
    final cover:Null<NoteSkinPreviewSprite> = covers[index];
    if (cover == null || !cover.playAnim('end'))
    {
      coverStates[index] = '';
      if (cover != null) cover.visible = false;
    }
  }

  function hit(index:Int):Void
  {
    setStrum(index, 'Confirm');
    playSplash(index);
    startCover(index);
  }

  function release(index:Int):Void
  {
    setStrum(index, 'Static');
    endCover(index);
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    if (rebuildTimer >= 0)
    {
      rebuildTimer -= elapsed;
      if (rebuildTimer < 0) rebuildPreview();
    }

    camPreview.zoom = EditorUI.stepperValue(zoomStepper, 1);

    for (i in 0...4)
    {
      final splash:Null<NoteSkinPreviewSprite> = splashes[i];
      if (splash != null && splash.visible && splash.animation.finished) splash.visible = false;

      final cover:Null<NoteSkinPreviewSprite> = covers[i];
      if (cover != null && cover.visible && cover.animation.finished)
      {
        if (coverStates[i] == 'start')
        {
          coverStates[i] = 'hold';
          if (!cover.playAnim('hold')) cover.visible = false;
        }
        else if (coverStates[i] == 'end')
        {
          coverStates[i] = '';
          cover.visible = false;
        }
      }

      final strum:Null<NoteSkinPreviewSprite> = strums[i];
      if (strum != null && strumStates[i] == 'Confirm' && strum.animation.finished && strum.hasAnim('ConfirmHold') && coverStates[i] != '')
      {
        strumStates[i] = 'ConfirmHold';
        strum.playAnim('ConfirmHold');
      }
    }

    handleKeys();
  }

  function handleKeys():Void
  {
    if (FocusManager.instance.focus != null) return;
    final pressed:Array<Bool> = [
      FlxG.keys.justPressed.LEFT || FlxG.keys.justPressed.D,
      FlxG.keys.justPressed.DOWN || FlxG.keys.justPressed.F,
      FlxG.keys.justPressed.UP || FlxG.keys.justPressed.J,
      FlxG.keys.justPressed.RIGHT || FlxG.keys.justPressed.K
    ];
    final released:Array<Bool> = [
      FlxG.keys.justReleased.LEFT || FlxG.keys.justReleased.D,
      FlxG.keys.justReleased.DOWN || FlxG.keys.justReleased.F,
      FlxG.keys.justReleased.UP || FlxG.keys.justReleased.J,
      FlxG.keys.justReleased.RIGHT || FlxG.keys.justReleased.K
    ];
    for (i in 0...4)
    {
      if (pressed[i]) hit(i);
      if (released[i]) release(i);
    }
    if (FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.S) saveFile();
    if (FlxG.keys.justPressed.ESCAPE) exitEditor();
  }

  function serialize():String
  {
    if (data.version == null) data.version = Std.string(NoteStyleRegistry.NOTE_STYLE_DATA_VERSION);
    return Json.stringify(data, null, '  ');
  }

  function validate(report:Bool):Bool
  {
    final parsed = NoteStyleRegistry.instance.parseEntryDataRaw(serialize(), '$styleId.json');
    if (report) setStatus(parsed != null ? 'The note skin is valid.' : 'The note skin has errors. Check the log for details.');
    return parsed != null;
  }

  function saveFile():Void
  {
    styleId = cleanId(idField.text);
    final valid:Bool = validate(false);
    final bytes:haxe.io.Bytes = haxe.io.Bytes.ofString(serialize());
    FileUtil.saveFile('Save Note Skin', bytes, [FileUtil.FILE_FILTER_JSON], function(path:String):Void {
      final hint:String = 'Put it in data/$STYLE_PATH$styleId/ of your mod.';
      setStatus(valid ? 'Saved to $path. $hint' : 'Saved to $path, but it has errors. $hint');
    }, null, '$styleId.json');
  }

  function openFile():Void
  {
    FileUtil.browseForFile('Open Note Skin', [FileUtil.FILE_FILTER_JSON], function(file:funkin.util.FileUtil.SelectedFileData):Void {
      var parsed:Null<Dynamic> = null;
      try
      {
        parsed = Json.parse(file?.bytes?.toString() ?? '');
      }
      catch (_:Dynamic)
      {
        parsed = null;
      }
      if (parsed == null || parsed.assets == null)
      {
        setStatus('That file is not a note style.');
        return;
      }
      styleId = cleanId(haxe.io.Path.withoutExtension(file.name));
      setData(parsed);
      setStatus('Opened ${file.name}.');
    });
  }

  function exitEditor():Void
  {
    funkin.ui.debug.DebugMenuState.leaveEditor();
  }

  function setStatus(text:String):Void
  {
    if (statusLabel != null) statusLabel.text = text;
  }

  override public function destroy():Void
  {
    clearPreview();
    for (graphic in graphics)
    {
      if (graphic == null) continue;
      graphic.persist = false;
      FlxG.bitmap.remove(graphic);
    }
    graphics.clear();
    atlases.clear();
    super.destroy();
  }
}

class NoteSkinPreviewSprite extends FlxSprite
{
  public var baseOffsets:Array<Float> = [0, 0];

  public var animOffsets:Map<String, Array<Float>> = [];

  public var centerX:Float = 0;

  public var centerY:Float = 0;

  public function hasAnim(name:String):Bool
  {
    return animation.getByName(name) != null;
  }

  public function playAnim(name:String):Bool
  {
    if (!hasAnim(name)) return false;
    animation.play(name, true);
    realign();
    return true;
  }

  public function realign():Void
  {
    updateHitbox();
    x = centerX - width / 2;
    y = centerY - height / 2;
    final extra:Array<Float> = animOffsets.get(animation.name ?? '') ?? [0, 0];
    offset.x += baseOffsets[0] + extra[0];
    offset.y += baseOffsets[1] + extra[1];
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (animation.curAnim != null) realign();
  }
}
#end
