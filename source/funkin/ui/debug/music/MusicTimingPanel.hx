package funkin.ui.debug.music;

#if FEATURE_HAXEUI
import funkin.data.song.SongData.SongMetadata;
import funkin.data.song.SongData.SongTimeChange;
import funkin.ui.haxeui.HaxeUITouch;
import haxe.ui.components.Button;
import haxe.ui.components.Label;
import haxe.ui.components.NumberStepper;
import haxe.ui.containers.HBox;
import haxe.ui.containers.ListView;
import haxe.ui.containers.VBox;

class MusicTimingPanel
{
  static inline final LABEL_WIDTH:Float = 92;

  public final dock:EditorDock;

  final editor:MusicEditorState;

  final list:ListView;

  final timeStepper:NumberStepper;

  final bpmStepper:NumberStepper;

  final numeratorStepper:NumberStepper;

  final denominatorStepper:NumberStepper;

  final tapLabel:Label;

  final detectLabel:Label;

  final scoreLabel:Label;

  final instStepper:NumberStepper;

  final playerStepper:NumberStepper;

  final opponentStepper:NumberStepper;

  final startStepper:NumberStepper;

  final endStepper:NumberStepper;

  final previewLabel:Label;

  final shown:Map<NumberStepper, Float> = [];

  var listed:Array<String> = [];

  var syncing:Bool = false;

  public function new(editor:MusicEditorState, width:Float)
  {
    this.editor = editor;
    final inner:Float = width - 32;

    final built = EditorUI.panel(100, 100);
    final page:VBox = built.content;
    page.addComponent(EditorUI.title('Tempo of the song'));
    list = new ListView();
    list.percentWidth = 100;
    list.height = 124;
    if (HaxeUITouch.enabled) list.scrollMode = haxe.ui.constants.ScrollMode.INERTIAL;
    list.onChange = _ ->
    {
      final index:Int = list.selectedIndex;
      if (syncing || index < 0 || index == editor.selectedChange) return;
      haxe.ui.Toolkit.callLater(() ->
      {
        editor.selectChange(index);
        editor.goToChange();
      });
    };
    page.addComponent(list);
    addButtons(page, inner, [
      EditorUI.button('Add Here', () -> editor.addChangeAt(editor.position)),
      EditorUI.button('Delete', editor.deleteChange)
    ]);

    bpmStepper = number(1, 999, 0.5, 3, value -> editor.changeSelected('bpm', change -> change.bpm = Math.max(1, value)));
    page.addComponent(EditorUI.labeled('BPM', bpmStepper, LABEL_WIDTH));
    timeStepper = number(0, 3600000, 10, 1, value -> editor.setChangeTime(value));
    page.addComponent(EditorUI.labeled('Start (ms)', timeStepper, LABEL_WIDTH));
    numeratorStepper = number(1, 32, 1, 0, value -> editor.changeSelected('signature', change -> change.timeSignatureNum = Std.int(Math.max(1, value))));
    denominatorStepper = number(1, 32, 1, 0, value -> editor.changeSelected('signature', change -> change.timeSignatureDen = Std.int(Math.max(1, value))));
    final signature:HBox = EditorUI.row();
    signature.addComponent(EditorUI.centered(EditorUI.label('Bar', LABEL_WIDTH)));
    signature.addComponent(numeratorStepper);
    signature.addComponent(EditorUI.centered(EditorUI.label('/')));
    signature.addComponent(denominatorStepper);
    page.addComponent(signature);
    addButtons(page, inner, [EditorUI.button('Half', () -> editor.scaleBpm(0.5)), EditorUI.button('Double', () -> editor.scaleBpm(2))]);

    page.addComponent(EditorUI.title('Find the tempo'));
    detectLabel = dim(page, 'It listens to the instrumental and finds its tempo and first beat.');
    addButtons(page, inner, [EditorUI.button('Find', editor.detectTempo), EditorUI.button('Use It', editor.useDetected)]);
    tapLabel = dim(page, 'Or tap with the music.');
    addButtons(page, inner, [EditorUI.button('Tap (T)', editor.tap), EditorUI.button('Use It', editor.useTapped)]);

    page.addComponent(EditorUI.title('Make it exact'));
    scoreLabel = dim(page, '');
    addButtons(page, inner, [EditorUI.button('Fit to the Hits', editor.fitTempo), EditorUI.button('A Beat Is Here', editor.beatIsHere)]);
    dim(page, 'Fit moves the BPM and the first beat a little so the beats land on the hits of the music. A Beat Is Here changes the BPM so the closest beat goes to the playhead.');

    final other = EditorUI.panel(100, 100);
    final offsets:VBox = other.content;
    offsets.addComponent(EditorUI.title('Delay (ms)'));
    instStepper = number(-10000, 10000, 1, 1, value -> editor.setInstOffset(value));
    offsets.addComponent(EditorUI.labeled('Song', instStepper, LABEL_WIDTH));
    playerStepper = number(-10000, 10000, 1, 1, value -> editor.setVocalOffset(1, value));
    offsets.addComponent(EditorUI.labeled('Player', playerStepper, LABEL_WIDTH));
    opponentStepper = number(-10000, 10000, 1, 1, value -> editor.setVocalOffset(2, value));
    offsets.addComponent(EditorUI.labeled('Opponent', opponentStepper, LABEL_WIDTH));
    dim(offsets, 'The song one moves the beats against the music. The other two move the voices, and you can also drag them in the timeline.');
    addButtons(offsets, inner, [EditorUI.button('First Beat Is Here', editor.firstBeatIsHere)]);

    offsets.addComponent(EditorUI.title('Freeplay preview (seconds)'));
    startStepper = number(0, 3600, 0.1, 2, value -> editor.setPreview(true, value * 1000));
    offsets.addComponent(EditorUI.labeled('From', startStepper, LABEL_WIDTH));
    endStepper = number(0, 3600, 0.1, 2, value -> editor.setPreview(false, value * 1000));
    offsets.addComponent(EditorUI.labeled('To', endStepper, LABEL_WIDTH));
    previewLabel = dim(offsets, '');
    addButtons(offsets, inner, [
      EditorUI.button('From Here', () -> editor.setPreview(true, editor.position)),
      EditorUI.button('To Here', () -> editor.setPreview(false, editor.position))
    ]);
    addButtons(offsets, inner, [EditorUI.button('Listen', editor.playPreview), EditorUI.button('Choose It for Me', editor.suggestPreview)]);

    dock = new EditorDock([{title: 'Tempo', icon: 'metronome', content: built.scroll}, {title: 'Delays', icon: 'clock', content: other.scroll}], width);
  }

  function number(min:Float, max:Float, step:Float, precision:Int, write:Float->Void):NumberStepper
  {
    final result:NumberStepper = EditorUI.stepper(min > 0 ? min : 0, min, max, step, precision);
    final tolerance:Float = 0.6 * Math.pow(10, -precision);
    shown.set(result, result.pos);
    result.onChange = _ ->
    {
      final before:Float = shown.get(result) ?? 0;
      final value:Float = EditorUI.stepperValue(result, before);
      if (syncing || editor.metadata == null || Math.abs(value - before) < tolerance) return;
      shown.set(result, value);
      write(value);
    };
    return result;
  }

  static function dim(panel:VBox, text:String):Label
  {
    final result:Label = EditorUI.wrapLabel(text);
    result.customStyle.color = EditorUI.DIM_TEXT_COLOR;
    panel.addComponent(result);
    return result;
  }

  static function addButtons(panel:VBox, inner:Float, buttons:Array<Button>):Void
  {
    final row:HBox = EditorUI.row();
    for (button in buttons) row.addComponent(button);
    EditorUI.shareWidth(buttons, inner);
    panel.addComponent(row);
  }

  public function setTapText(text:String):Void
  {
    tapLabel.text = text;
  }

  public function setDetectText(text:String):Void
  {
    detectLabel.text = text;
  }

  public function setScore(text:String):Void
  {
    final message:String = text.length == 0 ? 'There are no clear hits in this music.' : '$text.';
    if (scoreLabel.text != message) scoreLabel.text = message;
  }

  function put(stepper:NumberStepper, value:Float):Void
  {
    if (shown.get(stepper) == value) return;
    shown.set(stepper, value);
    stepper.pos = value;
  }

  public function refresh():Void
  {
    final meta:Null<SongMetadata> = editor.metadata;
    if (meta == null) return;
    syncing = true;
    final texts:Array<String> = [
      for (change in meta.timeChanges)
        '${EditorUI.formatTime(change.timeStamp)}   ${EditorUI.formatNumber(change.bpm, 3)} BPM   ${change.timeSignatureNum}/${change.timeSignatureDen}'
    ];
    if (texts.join('|') != listed.join('|'))
    {
      listed = texts;
      list.dataSource.clear();
      for (text in texts) list.dataSource.add({text: text});
    }
    if (list.selectedIndex != editor.selectedChange) list.selectedIndex = editor.selectedChange;
    final change:Null<SongTimeChange> = meta.timeChanges[editor.selectedChange];
    if (change != null)
    {
      put(timeStepper, change.timeStamp);
      put(bpmStepper, change.bpm);
      put(numeratorStepper, change.timeSignatureNum);
      put(denominatorStepper, change.timeSignatureDen);
      final first:Bool = editor.selectedChange == 0;
      if (timeStepper.disabled != first) timeStepper.disabled = first;
    }
    put(instStepper, editor.instOffset);
    put(playerStepper, editor.audio.player.offset);
    put(opponentStepper, editor.audio.opponent.offset);
    final start:Float = meta.playData.previewStart * editor.songLength;
    final end:Float = meta.playData.previewEnd * editor.songLength;
    put(startStepper, Math.round(start / 10) / 100);
    put(endStepper, Math.round(end / 10) / 100);
    previewLabel.text = 'It plays ${EditorUI.formatNumber((end - start) / 1000, 1)} seconds.';
    syncing = false;
  }
}
#end
