package funkin.play.event;

import funkin.assets.Assets.AssetType;
import funkin.assets.Paths.AssetPath;
import funkin.data.character.CharacterRegistry;
import funkin.data.event.SongEventSchema;
import funkin.data.song.SongData.SongEventData;
import funkin.modding.events.ScriptEvent;
import funkin.modding.events.ScriptEvent.UpdateScriptEvent;
import funkin.play.character.BaseCharacter;
import funkin.play.character.BaseCharacter.CharacterType;
import funkin.play.stage.Stage;

class ChangeCharacterSongEvent extends SongEvent
{
  public static final EVENT_ID:String = 'ChangeCharacter';

  static final HIDDEN_ALPHA:Float = 0.00001;

  static final DEFAULT_TARGET:String = 'dad';

  static var cache:Map<String, Array<BaseCharacter>> = [];

  static var originals:Map<String, String> = [];

  static var warmFrames:Int = 0;

  public function new()
  {
    super(EVENT_ID, {
      processOldEvents: true
    });
  }

  override public function queryAssets(type:AssetType, data:SongEventData):Array<AssetPath>
  {
    final results:Array<AssetPath> = super.queryAssets(type, data);
    final id:Null<String> = getCharacterId(data);
    if (id == null) return results;
    try
    {
      for (path in CharacterRegistry.instance.queryAssets(type, id)) results.push(path);
    }
    catch (e:Dynamic) {}
    return results;
  }

  override public function handleEvent(data:SongEventData):Void
  {
    final id:Null<String> = getCharacterId(data);
    if (id == null) return;
    changeCharacter(normalizeTarget(data.value?.target), id, data.value?.keepAnimation ?? true);
  }

  public static function changeCharacter(target:String, id:String, keepAnimation:Bool = true):Bool
  {
    final game:Null<PlayState> = PlayState.instance;
    final stage:Null<Stage> = game?.currentStage;
    if (game == null || stage == null) return false;

    final slot:String = normalizeTarget(target);
    final current:Null<BaseCharacter> = stage.getCharacter(slot);
    if (current != null && current.characterId == id) return true;

    final next:Null<BaseCharacter> = take(id) ?? CharacterRegistry.instance.fetchEntry(id);
    if (next == null) return false;

    if (!originals.exists(slot) && current != null) originals.set(slot, current.characterId);

    final previousAnimation:Null<String> = current?.getCurrentAnimation();
    final previousFrame:Int = current?.animation?.curAnim?.curFrame ?? 0;

    if (current != null)
    {
      popCharacter(stage, slot);
      if (funkin.graphics.TextureBudget.hasRoom()) stash(stage, current);
      else
      {
        stage.remove(current, true);
        current.destroy();
      }
    }

    stage.remove(next, true);
    next.visible = true;
    stage.addCharacter(next, toCharacterType(slot));

    if (keepAnimation && previousAnimation != null && previousAnimation.length > 0 && next.hasAnimation(previousAnimation))
    {
      next.playAnimation(previousAnimation, true);
      final animation = next.animation?.curAnim;
      if (animation != null && previousFrame < animation.numFrames) animation.curFrame = previousFrame;
    }
    else
    {
      next.dance(true);
    }

    stage.refresh();
    return true;
  }

  public static function preload(id:String):Void
  {
    final stage:Null<Stage> = PlayState.instance?.currentStage;
    if (stage == null) return;
    for (slot in ['bf', 'dad', 'gf'])
    {
      if (stage.getCharacter(slot)?.characterId == id) return;
    }
    if (cache.exists(id) && (cache.get(id) ?? []).length > 0) return;
    if (!funkin.graphics.TextureBudget.hasRoom()) return;
    final created:Null<BaseCharacter> = CharacterRegistry.instance.fetchEntry(id);
    if (created == null) return;
    stash(stage, created);
  }

  static function stash(stage:Stage, character:BaseCharacter):Void
  {
    character.alpha = HIDDEN_ALPHA;
    character.visible = true;
    warmFrames = 3;
    if (!stage.members.contains(character)) stage.add(character);
    final list:Array<BaseCharacter> = cache.get(character.characterId) ?? [];
    if (!list.contains(character)) list.push(character);
    cache.set(character.characterId, list);
  }

  static function take(id:String):Null<BaseCharacter>
  {
    final list:Null<Array<BaseCharacter>> = cache.get(id);
    if (list == null || list.length == 0) return null;
    final character:Null<BaseCharacter> = list.shift();
    if (list.length == 0) cache.remove(id);
    return character;
  }

  static function popCharacter(stage:Stage, slot:String):Void
  {
    switch (slot)
    {
      case 'bf':
        stage.getBoyfriend(true);
      case 'gf':
        stage.getGirlfriend(true);
      default:
        stage.getDad(true);
    }
  }

  static function toCharacterType(slot:String):CharacterType
  {
    return switch (slot)
    {
      case 'bf': BF;
      case 'gf': GF;
      default: DAD;
    };
  }

  public static function normalizeTarget(value:Dynamic):String
  {
    if (value == null) return DEFAULT_TARGET;
    return switch (Std.string(value).toLowerCase())
    {
      case 'bf' | 'boyfriend' | 'player' | '0': 'bf';
      case 'gf' | 'girlfriend' | 'spectator' | '2': 'gf';
      default: 'dad';
    };
  }

  static function getCharacterId(data:SongEventData):Null<String>
  {
    final value:Dynamic = data.value;
    if (value == null) return null;
    final raw:Dynamic = Std.isOfType(value, String) ? value : (value.char ?? value.character ?? value.id);
    if (raw == null) return null;
    final id:String = StringTools.trim(Std.string(raw));
    return id.length == 0 ? null : id;
  }

  override public function onCreate(event:ScriptEvent):Void
  {
    super.onCreate(event);
    cache = [];
    originals = [];
    final game:Null<PlayState> = PlayState.instance;
    if (game == null) return;
    @:privateAccess
    final events:Array<SongEventData> = game.songEvents ?? [];
    for (songEvent in events)
    {
      if (songEvent.eventKind != EVENT_ID) continue;
      final id:Null<String> = getCharacterId(songEvent);
      if (id == null) continue;
      if (!funkin.graphics.TextureBudget.hasRoom()) break;
      preload(id);
    }
  }

  override public function onUpdate(event:UpdateScriptEvent):Void
  {
    super.onUpdate(event);
    if (warmFrames <= 0) return;
    warmFrames--;
    if (warmFrames > 0) return;
    for (list in cache)
    {
      for (character in list) character.visible = false;
    }
  }

  override public function onScriptEvent(event:ScriptEvent):Void
  {
    super.onScriptEvent(event);
    if (event.type != SONG_RETRY) return;
    for (slot => id in originals) changeCharacter(slot, id, false);
    originals = [];
  }

  override public function onDestroy(event:ScriptEvent):Void
  {
    super.onDestroy(event);
    cache = [];
    originals = [];
  }

  override public function getTitle():String
  {
    return 'Change Character';
  }

  override public function getEventSchema():SongEventSchema
  {
    return new SongEventSchema([
      {
        name: 'target',
        title: 'Target',
        defaultValue: DEFAULT_TARGET,
        type: SongEventFieldType.ENUM,
        keys: ['Player' => 'bf', 'Opponent' => 'dad', 'Girlfriend' => 'gf']
      },
      {
        name: 'char',
        title: 'Character ID',
        defaultValue: 'dad',
        type: SongEventFieldType.STRING
      },
      {
        name: 'keepAnimation',
        title: 'Keep Animation',
        defaultValue: true,
        type: SongEventFieldType.BOOL
      }
    ]);
  }
}
