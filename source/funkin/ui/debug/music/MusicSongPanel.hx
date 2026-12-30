package funkin.ui.debug.music;

#if FEATURE_HAXEUI
import funkin.data.song.SongData.SongMetadata;
import funkin.data.song.SongRegistry;
import funkin.play.song.Song;
import funkin.ui.debug.music.MusicEditorAudio.MusicLane;
import haxe.ui.components.Button;
import haxe.ui.components.CheckBox;
import haxe.ui.components.DropDown;
import haxe.ui.components.HorizontalSlider;
import haxe.ui.components.Label;
import haxe.ui.components.TextField;
import haxe.ui.containers.HBox;
import haxe.ui.containers.VBox;

private typedef LaneRow =
{
  var volume:HorizontalSlider;
  var volumeLabel:Label;
  var pan:HorizontalSlider;
  var mute:Button;
  var solo:Button;
  var stats:Label;
}

class MusicSongPanel
{
  static inline final LABEL_WIDTH:Float = 102;

  static final MAIN:String = 'Main';

  public final dock:EditorDock;

  final editor:MusicEditorState;

  final songDropDown:DropDown;

  final variationDropDown:DropDown;

  final instDropDown:DropDown;

  final nameField:TextField;

  final artistField:TextField;

  final charterField:TextField;

  final loopedCheck:CheckBox;

  final fileLabel:Label;

  final rows:Array<LaneRow> = [];

  final masterLabel:Label;

  var syncing:Bool = false;

  public function new(editor:MusicEditorState, width:Float, songId:String)
  {
    this.editor = editor;
    final inner:Float = width - 32;

    final built = EditorUI.panel(100, 100);
    final page:VBox = built.content;
    page.addComponent(EditorUI.title('Song'));
    songDropDown = EditorUI.dropDown(EditorUI.sorted(SongRegistry.instance.listEntryIds()), true);
    EditorUI.select(songDropDown, songId);
    songDropDown.onChange = _ -> if (!syncing) ask();
    page.addComponent(songDropDown);
    variationDropDown = EditorUI.dropDown([Constants.DEFAULT_VARIATION]);
    variationDropDown.onChange = _ -> if (!syncing) ask();
    page.addComponent(EditorUI.labeled('Variation', variationDropDown, LABEL_WIDTH));
    instDropDown = EditorUI.dropDown([MAIN]);
    instDropDown.onChange = _ -> if (!syncing && instrumental() != editor.instId) haxe.ui.Toolkit.callLater(editor.reloadAudio);
    page.addComponent(EditorUI.labeled('Instrumental', instDropDown, LABEL_WIDTH));

    page.addComponent(EditorUI.title('Details'));
    nameField = field(value -> editor.metadata.songName = value, 'name');
    page.addComponent(EditorUI.labeled('Name', nameField, LABEL_WIDTH));
    artistField = field(value -> editor.metadata.artist = value, 'artist');
    page.addComponent(EditorUI.labeled('Artist', artistField, LABEL_WIDTH));
    charterField = field(value -> editor.metadata.charter = value.length == 0 ? null : value, 'charter');
    page.addComponent(EditorUI.labeled('Charter', charterField, LABEL_WIDTH));
    loopedCheck = EditorUI.check('It starts again when it ends', false, value ->
    {
      if (syncing || editor.metadata == null) return;
      editor.edit('looped', () -> editor.metadata.looped = value);
    });
    page.addComponent(loopedCheck);

    page.addComponent(EditorUI.title('File'));
    fileLabel = EditorUI.wrapLabel('');
    fileLabel.customStyle.color = EditorUI.DIM_TEXT_COLOR;
    page.addComponent(fileLabel);
    final openButton:Button = EditorUI.button('Open a Sound File...', editor.openAudio);
    openButton.width = inner;
    page.addComponent(openButton);
    final note:Label = EditorUI.wrapLabel('Finds the tempo of a song that is not in the game yet. Its data is saved like the ones of the others.');
    note.customStyle.color = EditorUI.DIM_TEXT_COLOR;
    page.addComponent(note);

    final mixed = EditorUI.panel(100, 100);
    final mixer:VBox = mixed.content;
    masterLabel = EditorUI.label('100%', 44);
    mixer.addComponent(EditorUI.title('Everything'));
    final masterRow:HBox = EditorUI.row();
    final master:HorizontalSlider = slider(0, 200, 100, value ->
    {
      editor.audio.masterVolume = value / 100;
      masterLabel.text = '${Math.round(value)}%';
    });
    masterRow.addComponent(EditorUI.centered(EditorUI.label('Volume', 52)));
    masterRow.addComponent(master);
    masterRow.addComponent(EditorUI.centered(masterLabel));
    mixer.addComponent(masterRow);
    for (lane in editor.audio.lanes) addLane(mixer, lane, inner);
    mixer.addComponent(EditorUI.title('Waveforms'));
    final gainRow:HBox = EditorUI.row();
    gainRow.addComponent(EditorUI.centered(EditorUI.label('Height', 52)));
    gainRow.addComponent(slider(50, 600, 100, value -> editor.timeline?.setGain(Math.round(value / 25) / 4)));
    mixer.addComponent(gainRow);

    dock = new EditorDock([{title: 'Song', icon: 'song', content: built.scroll}, {title: 'Mixer', icon: 'panel-left', content: mixed.scroll}], width);
  }

  function field(write:String->Void, key:String):TextField
  {
    final result:TextField = EditorUI.textField('');
    result.onChange = _ ->
    {
      if (syncing || editor.metadata == null) return;
      editor.edit(key, () -> write(result.text ?? ''));
    };
    return result;
  }

  static function slider(min:Float, max:Float, value:Float, action:Float->Void):HorizontalSlider
  {
    final result:HorizontalSlider = new HorizontalSlider();
    result.percentWidth = 100;
    result.min = min;
    result.max = max;
    result.pos = value;
    result.verticalAlign = 'center';
    result.onChange = _ -> action(result.pos);
    return result;
  }

  function addLane(panel:VBox, lane:MusicLane, inner:Float):Void
  {
    panel.addComponent(EditorUI.title(lane.name));
    final volumeLabel:Label = EditorUI.label('100%', 44);
    final volume:HorizontalSlider = slider(0, 200, 100, value ->
    {
      lane.volume = value / 100;
      volumeLabel.text = '${Math.round(value)}%';
    });
    final volumeRow:HBox = EditorUI.row();
    volumeRow.addComponent(EditorUI.centered(EditorUI.label('Volume', 52)));
    volumeRow.addComponent(volume);
    volumeRow.addComponent(EditorUI.centered(volumeLabel));
    panel.addComponent(volumeRow);
    final pan:HorizontalSlider = slider(-100, 100, 0, value -> lane.pan = Math.abs(value) < 6 ? 0 : value / 100);
    final panRow:HBox = EditorUI.row();
    panRow.addComponent(EditorUI.centered(EditorUI.label('Side', 52)));
    panRow.addComponent(pan);
    panel.addComponent(panRow);
    final mute:Button = EditorUI.toggle('Mute', () ->
    {
      lane.muted = !lane.muted;
      showLanes();
    });
    final solo:Button = EditorUI.toggle('Only This', () ->
    {
      lane.solo = !lane.solo;
      showLanes();
    });
    final buttons:HBox = EditorUI.row();
    buttons.addComponent(mute);
    buttons.addComponent(solo);
    EditorUI.shareWidth([mute, solo], inner);
    panel.addComponent(buttons);
    final stats:Label = EditorUI.wrapLabel('');
    stats.customStyle.color = EditorUI.DIM_TEXT_COLOR;
    stats.customStyle.fontSize = 12;
    panel.addComponent(stats);
    rows.push({
      volume: volume,
      volumeLabel: volumeLabel,
      pan: pan,
      mute: mute,
      solo: solo,
      stats: stats
    });
  }

  public function showLanes():Void
  {
    for (i => row in rows)
    {
      final lane:MusicLane = editor.audio.lanes[i];
      EditorUI.setOn(row.mute, lane.muted);
      EditorUI.setOn(row.solo, lane.solo);
      row.stats.text = lane.loaded ? lane.stats : 'This song does not have it.';
    }
  }

  function ask():Void
  {
    haxe.ui.Toolkit.callLater(() -> editor.askSong(EditorUI.selectedId(songDropDown, ''), EditorUI.selectedId(variationDropDown, Constants.DEFAULT_VARIATION)));
  }

  public function instrumental():String
  {
    final id:String = EditorUI.selectedId(instDropDown, MAIN);
    return id == MAIN ? '' : id;
  }

  public function showSong(songId:String, variation:String):Void
  {
    syncing = true;
    EditorUI.select(songDropDown, songId);
    final selected:Null<Song> = SongRegistry.instance.fetchEntry(songId);
    final ids:Array<String> = selected == null ? [] : selected.variations.copy();
    if (ids.length == 0) ids.push(Constants.DEFAULT_VARIATION);
    EditorUI.setItems(variationDropDown, ids, variation);
    final instruments:Array<String> = [MAIN];
    final characters = editor.metadata?.playData.characters;
    if (characters != null)
    {
      for (id in [characters.instrumental ?? ''].concat(characters.altInstrumentals ?? [])) if (id.length > 0 && !instruments.contains(id)) instruments.push(id);
    }
    EditorUI.setItems(instDropDown, instruments, MAIN);
    syncing = false;
  }

  public function refresh():Void
  {
    final meta:Null<SongMetadata> = editor.metadata;
    if (meta == null) return;
    syncing = true;
    if (nameField.text != meta.songName) nameField.text = meta.songName;
    if (artistField.text != meta.artist) artistField.text = meta.artist;
    if (charterField.text != (meta.charter ?? '')) charterField.text = meta.charter ?? '';
    loopedCheck.selected = meta.looped;
    syncing = false;
    fileLabel.text = editor.describeFile();
  }
}
#end
