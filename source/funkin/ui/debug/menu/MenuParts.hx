package funkin.ui.debug.menu;

#if FEATURE_HAXEUI
import funkin.data.menu.MenuData;

enum abstract MenuFieldKind(Int)
{
  var TEXT;
  var IMAGE;

  var ATLAS;

  var ANIMATION;

  var MUSIC;
  var COLOR;
  var CHECK;
  var NUMBER;
  var FRAMES;
  var ACTION;
}

typedef MenuField =
{
  id:String,
  name:String,
  kind:MenuFieldKind,
  fallback:Dynamic,
  ?hint:String,
  ?min:Float,
  ?max:Float,
  ?step:Float,
  ?precision:Int,

  ?needs:String
}

typedef MenuPart =
{
  id:String,
  name:String,
  icon:String,
  hint:String,
  fields:Array<MenuField>,

  object:String
}

class MenuParts
{
  public static inline final ITEM:String = 'item';

  static final MUSIC_FIELD:MenuField = {id: 'music', name: 'Music', kind: MUSIC, fallback: 'ui/main-menu/freaky-menu/freaky-menu'};

  static final PARTS:Map<String, Array<MenuPart>> = [
    'title' => [
      {
        id: 'screen',
        name: 'Screen',
        icon: 'stage',
        object: '',
        hint: 'What is behind everything. A picture covers the galaxy, and without both there is only the color.',
        fields: [
          {id: 'galaxy', name: 'Galaxy', kind: CHECK, fallback: true, hint: 'The Galaxy Menu option can turn it off'},
          {id: 'backgroundImage', name: 'Picture', kind: IMAGE, fallback: ''},
          {id: 'backgroundColor', name: 'Color', kind: COLOR, fallback: '#000000'},
          MUSIC_FIELD
        ]
      },
      {
        id: 'logo',
        name: 'Logo',
        icon: 'box',
        object: 'logo',
        hint: 'Drag it in the preview, or its corner to resize it.',
        fields: sprite('ui/title/logo-bumpin', 'logo bumpin')
      },
      {
        id: 'girlfriend',
        name: 'Girlfriend',
        icon: 'user',
        object: 'girlfriend',
        hint: 'Dances to the music, with some frames to each side.',
        fields: sprite('ui/title/gf-dance-title', 'gfDance').concat([
          {id: 'danceLeft', name: 'To the left', kind: FRAMES, fallback: [30, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14], hint: 'Frames of the animation, like 0-14'},
          {id: 'danceRight', name: 'To the right', kind: FRAMES, fallback: [15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29], hint: 'Frames of the animation, like 15-29'}
        ])
      },
      {
        id: 'enterText',
        name: 'Press Enter',
        icon: 'hit',
        object: 'enterText',
        hint: 'The text that asks to start.',
        fields: place()
      },
      {
        id: 'intro',
        name: 'Intro',
        icon: 'bars',
        object: '',
        hint: 'The texts before the title, one step on each beat of the music. The strip below has them all.',
        fields: []
      }
    ],
    'main-menu' => [
      {
        id: 'screen',
        name: 'Screen',
        icon: 'stage',
        object: '',
        hint: 'The background of the menu.',
        fields: [
          {id: 'galaxy', name: 'Galaxy', kind: CHECK, fallback: true, hint: 'The Galaxy Menu option can turn it off'},
          {id: 'background', name: 'Picture', kind: IMAGE, fallback: 'ui/main-menu/menu-bg'},
          {
            id: 'backgroundAlpha',
            name: 'Opacity',
            kind: NUMBER,
            fallback: 0.4,
            min: 0,
            max: 1,
            step: 0.05,
            precision: 2,
            needs: 'galaxy',
            hint: 'How much of the picture is seen over the galaxy'
          },
          {id: 'flashing', name: 'Flash when choosing', kind: CHECK, fallback: true},
          {id: 'flashBackground', name: 'Flash Picture', kind: IMAGE, fallback: 'ui/main-menu/menu-bg-magenta', needs: 'flashing'},
          {id: 'warpTransition', name: 'Warp when choosing', kind: CHECK, fallback: true, needs: 'galaxy'},
          {id: 'modern', name: 'Grid, shadows and descriptions', kind: CHECK, fallback: true},
          {id: 'gridAlpha', name: 'Grid', kind: NUMBER, fallback: 0.5, min: 0, max: 1, step: 0.05, precision: 2, needs: 'modern'},
          {id: 'accentColor', name: 'Line Color', kind: COLOR, fallback: '#FD719B', needs: 'modern', hint: 'The line over the description'},
          MUSIC_FIELD
        ]
      },
      {
        id: 'layout',
        name: 'Buttons',
        icon: 'list',
        object: '',
        hint: 'Drag a button in the preview: sideways moves them all, up and down changes the space between them.',
        fields: [
          {id: 'x', name: 'Center X', kind: NUMBER, fallback: 640, min: -4000, max: 4000, step: 5, precision: 1},
          {id: 'spacing', name: 'Space', kind: NUMBER, fallback: 160, min: 0, max: 1000, step: 5, precision: 1},
          {id: 'scale', name: 'Size', kind: NUMBER, fallback: 1, min: 0.05, max: 10, step: 0.05, precision: 2},
          {id: 'scrollY', name: 'Scroll', kind: NUMBER, fallback: 0.4, min: 0, max: 2, step: 0.05, precision: 2, hint: 'How much the buttons move when you go up and down'}
        ]
      }
    ],
    'story-menu' => [
      {
        id: 'screen',
        name: 'Screen',
        icon: 'stage',
        object: '',
        hint: 'What is behind the characters.',
        fields: [
          {id: 'galaxy', name: 'Galaxy', kind: CHECK, fallback: true, hint: 'The Galaxy Menu option can turn it off'},
          {
            id: 'backgroundAlpha',
            name: 'Week Color',
            kind: NUMBER,
            fallback: 0.32,
            min: 0,
            max: 1,
            step: 0.02,
            precision: 2,
            needs: 'galaxy',
            hint: 'How much of the color of the week is seen over the galaxy'
          },
          {id: 'warpTransition', name: 'Warp when choosing', kind: CHECK, fallback: true, needs: 'galaxy'},
          {id: 'pattern', name: 'Stripes', kind: CHECK, fallback: true},
          {id: 'patternAlpha', name: 'Stripes', kind: NUMBER, fallback: 0.08, min: 0, max: 1, step: 0.01, precision: 2, needs: 'pattern'},
          MUSIC_FIELD
        ]
      },
      {
        id: 'console',
        name: 'Console',
        icon: 'box',
        object: '',
        hint: 'The colors of the panel at the bottom.',
        fields: [
          {id: 'consoleColor', name: 'Panel', kind: COLOR, fallback: '#2A2840'},
          {id: 'consoleAlpha', name: 'Opacity', kind: NUMBER, fallback: 0.78, min: 0, max: 1, step: 0.02, precision: 2, needs: 'galaxy'},
          {id: 'plateColor', name: 'Plates', kind: COLOR, fallback: '#3D3A5C'},
          {id: 'screenColor', name: 'Screens', kind: COLOR, fallback: '#15141F'},
          {id: 'edgeColor', name: 'Edges', kind: COLOR, fallback: '#4B4870'},
          {id: 'glowColor', name: 'Neon', kind: COLOR, fallback: '#C77DFF', needs: 'galaxy'}
        ]
      },
      {
        id: 'text',
        name: 'Texts',
        icon: 'song',
        object: '',
        hint: 'The labels and their colors.',
        fields: [
          {id: 'tracksLabel', name: 'Tracks', kind: TEXT, fallback: 'TRACKS:'},
          {id: 'tracksColor', name: 'Its Color', kind: COLOR, fallback: '#E55777'},
          {id: 'highScoreLabel', name: 'High Score', kind: TEXT, fallback: 'HIGH SCORE'},
          {id: 'labelColor', name: 'Its Color', kind: COLOR, fallback: '#B8B5D6'},
          {id: 'counterColor', name: 'Week Count', kind: COLOR, fallback: '#8A87AD'}
        ]
      }
    ]
  ];

  static final ITEM_FIELDS:Array<MenuField> = [
    {id: 'image', name: 'Picture', kind: ATLAS, fallback: ''},
    {id: 'id', name: 'Animation', kind: ANIMATION, fallback: '', hint: 'It plays the one with "idle" after this name, and with "selected" when it is chosen'},
    {id: 'action', name: 'It Opens', kind: ACTION, fallback: 'none'},
    {id: 'value', name: 'Value', kind: TEXT, fallback: '', hint: 'The address for url, or the class for state'},
    {id: 'description', name: 'Text Below', kind: TEXT, fallback: ''}
  ];

  static final ACTION_NAMES:Map<String, String> = [
    'storymode' => 'Story Mode', 'freeplay' => 'Freeplay', 'online' => 'Online', 'upgrade' => 'Remove Ads', 'options' => 'Options', 'credits' => 'Credits',
    'mods' => 'Mods', 'url' => 'A web page', 'state' => 'A state of a script', 'none' => 'Nothing'
  ];

  static function place():Array<MenuField>
  {
    return [
      {id: 'visible', name: 'Show it', kind: CHECK, fallback: true},
      {id: 'x', name: 'X', kind: NUMBER, fallback: 0, min: -4000, max: 4000, step: 5, precision: 1},
      {id: 'y', name: 'Y', kind: NUMBER, fallback: 0, min: -4000, max: 4000, step: 5, precision: 1},
      {id: 'scale', name: 'Size', kind: NUMBER, fallback: 1, min: 0.05, max: 10, step: 0.05, precision: 3}
    ];
  }

  static function sprite(image:String, animation:String):Array<MenuField>
  {
    return place().concat([
      {id: 'image', name: 'Picture', kind: ATLAS, fallback: image},
      {id: 'animation', name: 'Animation', kind: ANIMATION, fallback: animation}
    ]);
  }

  public static function of(menu:String, data:Dynamic):Array<MenuPart>
  {
    final result:Array<MenuPart> = (PARTS.get(menu) ?? []).copy();
    if (menu != 'main-menu') return result;
    for (index => item in MenuData.array(data, 'items'))
    {
      final action:String = MenuData.string(item, 'action', 'none');
      result.push({
        id: '$ITEM$index',
        name: '${index + 1}. ${MenuData.string(item, 'id', '')}' + (isShown(item) ? '' : ' (hidden)'),
        icon: 'arrow-note',
        object: ITEM,
        hint: action == 'upgrade' ? 'A button to remove the ads. It is only on phones, until it is bought.' : 'A button that opens ${actionName(action).toLowerCase()}.',
        fields: ITEM_FIELDS
      });
    }
    return result;
  }

  public static function isShown(item:Dynamic):Bool
  {
    return MenuData.string(item, 'action', 'none') != 'upgrade' #if FEATURE_MOBILE_IAP || !funkin.Preferences.noAds #end;
  }

  public static function itemIndex(part:String):Int
  {
    return StringTools.startsWith(part, ITEM) ? Std.parseInt(part.substr(ITEM.length)) ?? -1 : -1;
  }

  public static function target(data:Dynamic, part:MenuPart):Dynamic
  {
    if (part.object == '') return data;
    if (part.object == ITEM) return MenuData.array(data, 'items')[itemIndex(part.id)];
    var result:Dynamic = Reflect.field(data, part.object);
    if (result == null || !Reflect.isObject(result))
    {
      result = {};
      Reflect.setField(data, part.object, result);
    }
    return result;
  }

  public static function actionName(action:String):String
  {
    return ACTION_NAMES.get(action) ?? action;
  }

  public static function introName(action:String):String
  {
    return switch (action)
    {
      case 'create': 'New text';
      case 'add': 'Add text';
      case 'clear': 'Clear';
      case 'newgrounds': 'Show Newgrounds';
      case 'hideNewgrounds': 'Hide Newgrounds';
      case 'skip': 'End';
      default: action;
    }
  }

  public static function parseFrames(text:String):Array<Int>
  {
    final result:Array<Int> = [];
    for (piece in text.split(','))
    {
      final ends:Array<Null<Int>> = [for (end in StringTools.trim(piece).split('-')) Std.parseInt(end)];
      final first:Null<Int> = ends[0];
      if (first == null) continue;
      final last:Int = ends[1] ?? first;
      if (last >= first && last - first < 1000) for (frame in first...last + 1) result.push(frame);
      else if (last < first && first - last < 1000) for (step in 0...first - last + 1) result.push(first - step);
    }
    return result;
  }

  public static function writeFrames(frames:Array<Int>):String
  {
    final pieces:Array<String> = [];
    var index:Int = 0;
    while (index < frames.length)
    {
      final first:Int = frames[index];
      var last:Int = first;
      while (index + 1 < frames.length && frames[index + 1] == last + 1)
      {
        last++;
        index++;
      }
      pieces.push(last - first >= 2 ? '$first-$last' : (last == first ? '$first' : '$first, $last'));
      index++;
    }
    return pieces.join(', ');
  }
}
#end
