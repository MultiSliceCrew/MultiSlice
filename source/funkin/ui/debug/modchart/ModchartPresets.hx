package funkin.ui.debug.modchart;

import funkin.play.modchart.ModchartData;
import funkin.play.modchart.ModchartData.ModchartEventData;

private typedef PresetStep =
{
  at:Float,
  modifier:String,
  value:Float,
  length:Float,
  ease:String,
  ?target:String
}

typedef ModchartPreset =
{
  name:String,
  group:String,
  hint:String,
  steps:Array<PresetStep>
}

/**
 * Ready-made groups of events for the Modchart Editor.
 */
class ModchartPresets
{
  public static final RESET:String = 'Reset All';

  public static final LIST:Array<ModchartPreset> = [
    wave('Drunk Wave', 'The notes sway for two bars.', ['drunk' => 1], 'quadOut', 'quadIn'),
    wave('Tipsy Groove', 'The receptors bob for two bars.', ['tipsy' => 1], 'sineOut', 'sineIn'),
    wave('Tornado', 'The notes swirl across the lanes for two bars.', ['tornado' => 1], 'sineInOut', 'sineInOut', 4),
    wave('Wavy Path', 'The notes ride a wave for two bars.', ['wave' => 1, 'bumpy' => 0.5], 'sineOut', 'sineIn'),
    wave('Zig Zag', 'The notes go in a zig zag for two bars.', ['zigzag' => 1], 'quadOut', 'quadIn'),
    {
      name: 'Beat Bounce',
      group: 'Waves',
      hint: 'The lanes bounce on every beat for two bars.',
      steps: [step(0, 'beat', 1, 0, 'instant'), step(8, 'beat', 0, 0, 'instant')]
    },
    {
      name: 'Earthquake',
      group: 'Waves',
      hint: 'A hit that shakes everything and calms down.',
      steps: [step(0, 'shake', 1, 0, 'instant'), step(0.25, 'shake', 0, 2, 'quadOut')]
    },
    {
      name: 'Spin Receptors',
      group: 'Turn',
      hint: 'Every receptor makes a full turn in one bar.',
      steps: [step(0, 'angle', 360, 4, 'cubeInOut'), step(4, 'angle', 0, 0, 'instant')]
    },
    {
      name: 'Strumline Spin',
      group: 'Turn',
      hint: 'The whole strumline makes a full turn in one bar.',
      steps: [step(0, 'rotate', 360, 4, 'cubeInOut'), step(4, 'rotate', 0, 0, 'instant')]
    },
    {
      name: 'Dizzy Notes',
      group: 'Turn',
      hint: 'The notes spin for two bars.',
      steps: [step(0, 'dizzy', 1, 0, 'instant'), step(8, 'dizzy', 0, 0, 'instant')]
    },
    {
      name: 'Tilt and Return',
      group: 'Turn',
      hint: 'The strumline leans to a side and comes back.',
      steps: [step(0, 'rotate', 12, 1, 'backOut'), step(2, 'rotate', -12, 1, 'backOut'), step(4, 'rotate', 0, 1, 'quadOut')]
    },
    {
      name: 'Swap Sides',
      group: 'Move',
      hint: 'The player and the opponent trade places.',
      steps: [step(0, 'x', -0.5, 2, 'quadInOut', 'player'), step(0, 'x', 0.5, 2, 'quadInOut', 'opponent')]
    },
    {
      name: 'Center Stage',
      group: 'Move',
      hint: 'The strumline goes to the middle and the other one fades.',
      steps: [step(0, 'centered', 1, 2, 'cubeInOut', 'player'), step(0, 'alpha', 0.25, 2, 'linear', 'opponent')]
    },
    {
      name: 'Jump',
      group: 'Move',
      hint: 'The strumline jumps and lands on the beat.',
      steps: [step(0, 'y', -60, 0.5, 'quadOut'), step(0.5, 'y', 0, 0.5, 'quadIn')]
    },
    {name: 'Flip Lanes', group: 'Move', hint: 'Mirrors the four lanes.', steps: [step(0, 'flip', 1, 2, 'quadInOut')]},
    {name: 'Invert Lanes', group: 'Move', hint: 'Swaps each lane with the one next to it.', steps: [step(0, 'invert', 1, 2, 'quadInOut')]},
    {name: 'Reverse Scroll', group: 'Scroll', hint: 'The notes come from the other side.', steps: [step(0, 'reverse', 1, 2, 'quadInOut')]},
    {name: 'Speed Up', group: 'Scroll', hint: 'The notes scroll one and a half times faster.', steps: [step(0, 'speed', 1.5, 2, 'quadOut')]},
    {
      name: 'Freeze',
      group: 'Scroll',
      hint: 'The notes slow down for a bar and rush back.',
      steps: [step(0, 'speed', 0.4, 0.5, 'expoOut'), step(3, 'speed', 1, 1, 'expoIn')]
    },
    {
      name: 'Hide Notes',
      group: 'Look',
      hint: 'The notes fade out for two bars.',
      steps: [step(0, 'stealth', 1, 2, 'linear'), step(8, 'stealth', 0, 2, 'linear')]
    },
    {
      name: 'Hidden + Sudden',
      group: 'Look',
      hint: 'The notes show only in the middle of the way.',
      steps: [step(0, 'hidden', 0.8, 2, 'linear'), step(0, 'sudden', 0.8, 2, 'linear')]
    },
    {name: 'Big Notes', group: 'Look', hint: 'Notes and receptors grow.', steps: [step(0, 'noteScale', 1.4, 1, 'backOut'), step(0, 'scale', 1.4, 1, 'backOut')]},
    {
      name: 'Beat Pulse',
      group: 'Look',
      hint: 'The receptors pulse on four beats.',
      steps: [
        for (beat in 0...4)
          for (part in [step(beat, 'scale', 1.25, 0, 'instant'), step(beat, 'scale', 1, 0.75, 'quadOut')])
            part
      ]
    },
    {name: 'Fade Out Lanes', group: 'Look', hint: 'The strumline disappears.', steps: [step(0, 'alpha', 0, 2, 'linear')]},
    {name: RESET, group: 'Reset', hint: 'Every effect that was used goes back to normal.', steps: []}
  ];

  static function step(at:Float, modifier:String, value:Float, length:Float, ease:String, ?target:String):PresetStep
  {
    return {
      at: at,
      modifier: modifier,
      value: value,
      length: length,
      ease: ease,
      target: target
    };
  }

  static function wave(name:String, hint:String, values:Map<String, Float>, easeIn:String, easeOut:String, length:Float = 2):ModchartPreset
  {
    final steps:Array<PresetStep> = [];
    for (modifier => value in values) steps.push(step(0, modifier, value, length, easeIn));
    for (modifier => value in values) steps.push(step(8, modifier, 0, length, easeOut));
    return {name: name, group: 'Waves', hint: hint, steps: steps};
  }

  public static function find(name:String):Null<ModchartPreset>
  {
    for (preset in LIST)
      if (preset.name == name) return preset;
    return null;
  }

  /**
   * Makes the events of a preset.
   * @param used The modifiers that the song already has, for the preset that resets them.
   */
  public static function build(name:String, beat:Float, target:String, lane:Int, used:Array<String>):Array<ModchartEventData>
  {
    if (name == RESET)
      return [for (modifier in used) event(beat, modifier, ModchartData.getDefaultValue(modifier), 1, 'quadOut', 'both', -1)];
    final preset:Null<ModchartPreset> = find(name);
    if (preset == null) return [];
    return [
      for (part in preset.steps)
        event(beat + part.at, part.modifier, part.modifier == 'x' ? part.value * FlxG.width : part.value, part.length, part.ease, part.target ?? target,
          part.target == null ? lane : -1)
    ];
  }

  static function event(beat:Float, modifier:String, value:Float, length:Float, ease:String, target:String, lane:Int):ModchartEventData
  {
    return {
      beat: beat,
      duration: length,
      target: target,
      lane: lane,
      modifier: modifier,
      value: value,
      ease: ease
    };
  }
}
