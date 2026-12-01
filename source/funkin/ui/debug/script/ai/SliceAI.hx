package funkin.ui.debug.script.ai;

import funkin.ui.debug.script.ScriptTemplates.ScriptLanguage;

enum AITrigger
{
  CREATE;
  UPDATE;
  BEAT;
  STEP;
  NOTE_HIT;
  NOTE_MISS;
  SONG_START;
  SONG_END;
  COUNTDOWN;
  PAUSE;
  GAME_OVER;
}

enum AIAction
{
  CameraZoom(amount:Float);
  CameraShake(intensity:Float, duration:Float);
  CameraFlash(color:String, duration:Float);
  Sprite(tag:String, image:String, x:Float, y:Float, scale:Float, front:Bool);
  Text(tag:String, content:String, x:Float, y:Float, size:Int, color:String);
  Move(target:String, axis:String, value:Float, duration:Float);
  Fade(target:String, alpha:Float, duration:Float);
  Spin(target:String, degrees:Float, duration:Float);
  Health(amount:Float);
  PlaySound(name:String, volume:Float);
  ChangeCharacter(slot:String, id:String);
  SpinStrums(duration:Float);
  HudAlpha(alpha:Float, duration:Float);
  Print(message:String);
  Wave(amplitude:Float, speed:Float);
  ScrollSpeed(value:Float);
}

typedef AIIntent =
{
  var trigger:AITrigger;
  var every:Int;
  var side:String;
  var actions:Array<AIAction>;
}

typedef AIResult =
{
  var code:String;
  var fileName:String;
  var summary:Array<String>;
  var understood:Bool;
}

class SliceAI
{
  public static final NAME:String = 'Slice AI';

  public static final EXAMPLES:Array<String> = [
    'a cada 2 beats dar zoom na camera',
    'quando acertar uma nota tremer a camera e perder 2% de vida',
    'criar um sprite "bg" no fundo com escala 1.5 e um texto "Boa sorte!" no topo',
    'when the song starts flash the screen red and spin the notes',
    'quando errar uma nota tocar o som "missnote1" e piscar a tela',
    'every 4 beats make the notes wave and fade the hud to 0.5',
    'trocar o oponente para "pico" quando a musica comecar',
    'aumentar a velocidade das notas para 3 no inicio'
  ];

  static final COLORS:Map<String, String> = [
    'red' => 'FF0000', 'vermelho' => 'FF0000', 'vermelha' => 'FF0000',
    'green' => '00FF00', 'verde' => '00FF00',
    'blue' => '0080FF', 'azul' => '0080FF',
    'yellow' => 'FFFF00', 'amarelo' => 'FFFF00', 'amarela' => 'FFFF00',
    'purple' => 'B98CFF', 'roxo' => 'B98CFF', 'roxa' => 'B98CFF',
    'pink' => 'FF66CC', 'rosa' => 'FF66CC',
    'orange' => 'FF8800', 'laranja' => 'FF8800',
    'black' => '000000', 'preto' => '000000', 'preta' => '000000',
    'white' => 'FFFFFF', 'branco' => 'FFFFFF', 'branca' => 'FFFFFF',
    'cyan' => '00FFFF', 'ciano' => '00FFFF',
    'gray' => '808080', 'grey' => '808080', 'cinza' => '808080'
  ];

  public static function generate(prompt:String, language:ScriptLanguage, id:String):AIResult
  {
    final intents:Array<AIIntent> = understand(prompt);
    final summary:Array<String> = [for (intent in intents) describe(intent)];
    final safeId:String = id.length > 0 ? id : 'ai-script';
    final code:String = switch (language)
    {
      case HSCRIPT: AIHScript.build(intents, safeId);
      case MULTISCRIPT: AIMultiScript.build(intents);
      default: AILua.build(intents, language == LUAU);
    }
    final baseName:String = language == HSCRIPT ? ScriptTemplates.toClassName(safeId) + 'Module' : safeId;
    return {
      code: code,
      fileName: '$baseName.${language == PYTHON ? 'lua' : language.extension()}',
      summary: summary,
      understood: intents.length > 0
    };
  }

  public static function understand(prompt:String):Array<AIIntent>
  {
    final intents:Array<AIIntent> = [];
    var previous:Null<AIIntent> = null;
    var spriteCount:Int = 0;
    var textCount:Int = 0;
    for (sentence in splitSentences(prompt))
    {
      final clauses:Array<String> = splitClauses(sentence);
      final triggers:Array<Null<AITrigger>> = [for (clause in clauses) detectTrigger(normalize(stripQuotes(clause)))];
      var clauseTrigger:Null<AITrigger> = null;
      var clauseEvery:Int = 1;
      var clauseSide:String = 'any';
      for (index in 0...clauses.length)
      {
      final clause:String = clauses[index];
      final quotes:Array<String> = extractQuotes(clause);
      final text:String = normalize(stripQuotes(clause));
      if (text.trim().length == 0 && quotes.length == 0) continue;

      var trigger:Null<AITrigger> = triggers[index];
      var every:Int = 1;
      var side:String = 'any';
      if (trigger != null)
      {
        every = detectEvery(text, trigger);
        side = detectSide(text);
        clauseTrigger = trigger;
        clauseEvery = every;
        clauseSide = side;
      }
      else if (clauseTrigger != null)
      {
        trigger = clauseTrigger;
        every = clauseEvery;
        side = clauseSide;
      }
      else
      {
        var later:Null<Int> = null;
        for (next in index + 1...clauses.length) if (later == null && triggers[next] != null) later = next;
        final creates:Bool = has(text, ['criar', 'crie', 'adicionar', 'adicione', 'colocar', 'coloque', 'create', 'add ', 'spawn']);
        if (later != null && !creates)
        {
          final laterText:String = normalize(stripQuotes(clauses[later]));
          trigger = triggers[later];
          every = detectEvery(laterText, trigger);
          side = detectSide(laterText);
        }
        else if (previous != null && startsWithAny(text, ['e ', 'and ', 'tambem', 'also', 'entao', 'then']))
        {
          trigger = previous.trigger;
          every = previous.every;
          side = previous.side;
        }
        else
        {
          trigger = CREATE;
        }
      }

      final context:ActionContext = new ActionContext(text, quotes);
      context.spriteIndex = spriteCount;
      context.textIndex = textCount;
      final actions:Array<AIAction> = detectActions(context);
      spriteCount = context.spriteIndex;
      textCount = context.textIndex;
      if (actions.length == 0) continue;

      for (action in actions)
      {
        final actionTrigger:AITrigger = switch (action)
        {
          case Wave(_, _) if (trigger != UPDATE): UPDATE;
          default: trigger;
        }
        final target:AIIntent = findIntent(intents, actionTrigger, actionTrigger == trigger ? every : 1, side);
        target.actions.push(action);
        previous = target;
      }
      }
    }
    return intents;
  }

  static function findIntent(intents:Array<AIIntent>, trigger:AITrigger, every:Int, side:String):AIIntent
  {
    for (intent in intents)
    {
      if (intent.trigger == trigger && intent.every == every && intent.side == side) return intent;
    }
    final intent:AIIntent = {trigger: trigger, every: every, side: side, actions: []};
    intents.push(intent);
    return intent;
  }

  public static function normalize(text:String):String
  {
    final from:String = 'áàâãäéèêëíìîïóòôõöúùûüçñÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇÑ';
    final to:String = 'aaaaaeeeeiiiiooooouuuucnAAAAAEEEEIIIIOOOOOUUUUCN';
    final buffer:StringBuf = new StringBuf();
    for (i in 0...text.length)
    {
      final char:String = text.charAt(i);
      final index:Int = from.indexOf(char);
      buffer.add(index >= 0 ? to.charAt(index) : char);
    }
    return ' ' + ~/\s+/g.replace(buffer.toString().toLowerCase(), ' ') + ' ';
  }

  static function splitSentences(prompt:String):Array<String>
  {
    final result:Array<String> = [];
    var current:StringBuf = new StringBuf();
    var quote:Int = 0;
    for (i in 0...prompt.length)
    {
      final code:Int = StringTools.fastCodeAt(prompt, i);
      if (quote == 0 && (code == '"'.code || code == "'".code)) quote = code;
      else if (quote != 0 && code == quote) quote = 0;
      if (quote == 0 && (code == '.'.code || code == ';'.code || code == '\n'.code || code == '!'.code))
      {
        final next:Int = i + 1 < prompt.length ? StringTools.fastCodeAt(prompt, i + 1) : ' '.code;
        if (code == '.'.code && next >= '0'.code && next <= '9'.code)
        {
          current.addChar(code);
          continue;
        }
        result.push(current.toString());
        current = new StringBuf();
        continue;
      }
      current.addChar(code);
    }
    result.push(current.toString());
    final expanded:Array<String> = [];
    for (sentence in result)
    {
      for (part in ~/ (?:depois|then|and then|e depois|em seguida) /gi.split(' ' + sentence + ' ')) if (part.trim().length > 0) expanded.push(part);
    }
    return expanded;
  }

  static function splitClauses(sentence:String):Array<String>
  {
    final result:Array<String> = [];
    var current:StringBuf = new StringBuf();
    var quote:Int = 0;
    var index:Int = 0;
    final lower:String = sentence.toLowerCase();
    while (index < sentence.length)
    {
      final code:Int = StringTools.fastCodeAt(sentence, index);
      if (quote == 0 && (code == '"'.code || code == "'".code)) quote = code;
      else if (quote != 0 && code == quote) quote = 0;
      if (quote == 0)
      {
        var separator:Int = 0;
        if (code == ','.code) separator = 1;
        else if (lower.substr(index, 3) == ' e ') separator = 3;
        else if (lower.substr(index, 5) == ' and ') separator = 5;
        if (separator > 0)
        {
          result.push(current.toString());
          current = new StringBuf();
          current.add(separator == 1 ? '' : 'e ');
          index += separator;
          continue;
        }
      }
      current.addChar(code);
      index++;
    }
    result.push(current.toString());
    return [for (clause in result) if (clause.trim().length > 0 && clause.trim() != 'e') clause];
  }

  static function extractQuotes(text:String):Array<String>
  {
    final result:Array<String> = [];
    final pattern:EReg = ~/["']([^"']+)["']/;
    var rest:String = text;
    while (pattern.match(rest))
    {
      result.push(pattern.matched(1));
      rest = pattern.matchedRight();
    }
    return result;
  }

  static function stripQuotes(text:String):String
  {
    return ~/["'][^"']*["']/g.replace(text, ' QUOTE ');
  }

  static function has(text:String, words:Array<String>):Bool
  {
    for (word in words) if (text.indexOf(word) >= 0) return true;
    return false;
  }

  static function startsWithAny(text:String, words:Array<String>):Bool
  {
    final trimmed:String = text.trim();
    for (word in words) if (trimmed.startsWith(word.trim())) return true;
    return false;
  }

  static function detectTrigger(text:String):Null<AITrigger>
  {
    if (has(text, ['errar', 'erro ', 'errou', 'miss', 'perder uma nota', 'perder a nota'])) return NOTE_MISS;
    if (has(text, ['acertar', 'acerto', 'acertou', 'note hit', 'hit a note', 'hits a note', 'apertar uma nota', 'nota for', 'notes are hit', 'cantar', 'sing']))
      return NOTE_HIT;
    if (has(text, [' beat', 'batida'])) return BEAT;
    if (has(text, [' step', 'passo'])) return STEP;
    if (has(text, ['game over', 'morrer', 'morte', 'dies', 'die '])) return GAME_OVER;
    if (has(text, ['pausar', 'pause'])) return PAUSE;
    if (has(text, ['contagem', 'countdown'])) return COUNTDOWN;
    if (has(text, ['terminar', 'acabar', 'fim da musica', 'final da musica', 'song ends', 'song end', 'end of the song'])) return SONG_END;
    if (has(text, ['musica comecar', 'comecar a musica', 'musica comeca', 'inicio da musica', 'song starts', 'song start', 'start of the song']))
      return SONG_START;
    if (has(text, ['todo frame', 'cada frame', 'every frame', 'sempre', 'always', 'constantemente', 'continuamente', 'update'])) return UPDATE;
    if (has(text, [' no inicio', 'ao criar', 'on create', 'at start', 'when it loads', 'ao carregar'])) return CREATE;
    return null;
  }

  static function detectEvery(text:String, trigger:AITrigger):Int
  {
    if (trigger != BEAT && trigger != STEP) return 1;
    final pattern:EReg = ~/(?:a cada|cada|every|each|de)\s+(\d+)\s+(?:beats?|steps?|batidas?|passos?)/;
    if (pattern.match(text)) return Std.int(Math.max(1, Std.parseInt(pattern.matched(1))));
    if (has(text, ['every other', 'beat sim beat nao', 'alternad'])) return 2;
    return 1;
  }

  static function detectSide(text:String):String
  {
    if (has(text, ['oponente', 'opponent', 'inimigo', 'enemy', ' dad'])) return 'opponent';
    if (has(text, ['jogador', 'player', ' bf ', 'boyfriend', 'eu acertar', 'i hit'])) return 'player';
    return 'any';
  }

  static function detectActions(context:ActionContext):Array<AIAction>
  {
    final text:String = context.text;
    final actions:Array<AIAction> = [];

    if (has(text, ['zoom', 'aproximar', 'bop', 'pulsar']))
    {
      actions.push(CameraZoom(context.number(['zoom', 'by'], 0.03, 0.001, 1)));
    }
    if (has(text, ['tremer', 'treme', 'shake', 'balancar', 'terremoto']))
    {
      final strong:Bool = has(text, ['forte', 'strong', 'muito', 'hard']);
      actions.push(CameraShake(strong ? 0.02 : 0.008, context.seconds(0.2)));
    }
    if (has(text, ['flash', 'piscar', 'pisca', 'clarao', 'brilho']))
    {
      actions.push(CameraFlash(context.color('FFFFFF'), context.seconds(0.4)));
    }
    if (has(text, ['sprite', 'imagem', 'image', 'fundo', 'background', 'png']) && has(text, ['criar', 'crie', 'adicionar', 'adicione', 'colocar', 'coloque', 'mostrar', 'add', 'create', 'show', 'put', 'sprite']))
    {
      final image:String = context.quote(context.quotes.length > 0 ? context.quotes[0] : 'bg');
      final tag:String = 'sprite' + (++context.spriteIndex);
      final front:Bool = has(text, ['frente', 'front', 'na frente', 'em cima', 'on top']) && !has(text, ['fundo', 'background', 'atras', 'behind']);
      actions.push(Sprite(tag, image, context.coordinate('x', -200), context.coordinate('y', -100), context.scale(), front));
      context.lastTarget = tag;
    }
    if (has(text, ['texto', 'text', 'mensagem', 'message', 'escrever', 'write']) && !has(text, ['print', 'console', 'log']))
    {
      final content:String = context.quote(context.quotes.length > 0 ? context.quotes[0] : 'Hello!');
      final tag:String = 'text' + (++context.textIndex);
      final top:Bool = has(text, ['topo', 'top', 'cima']);
      final bottom:Bool = has(text, ['baixo', 'bottom', 'embaixo']);
      final y:Float = context.coordinate('y', top ? 40 : (bottom ? 620 : 320));
      actions.push(Text(tag, content, context.coordinate('x', 0), y, Std.int(context.number(['tamanho', 'size', 'fonte'], 32, 8, 200)),
        context.color('FFFFFF')));
      context.lastTarget = tag;
    }
    if (has(text, ['mover', 'move', 'deslizar', 'slide']))
    {
      final target:String = context.target();
      final vertical:Bool = has(text, [' y ', 'cima', 'baixo', 'up', 'down', 'vertical']);
      actions.push(Move(target, vertical ? 'y' : 'x', context.coordinate(vertical ? 'y' : 'x', vertical ? 100 : 400), context.seconds(1)));
    }
    if (has(text, ['girar', 'gire', 'rodar', 'spin', 'rotate', 'rotacionar']))
    {
      if (has(text, ['nota', 'notes', 'setas', 'arrows', 'strum'])) actions.push(SpinStrums(context.seconds(0.5)));
      else actions.push(Spin(context.target(), context.number(['graus', 'degrees'], 360, -3600, 3600), context.seconds(1)));
    }
    if (has(text, ['hud']) && has(text, ['esconder', 'sumir', 'hide', 'fade', 'transparente', 'mostrar', 'show', 'aparecer']))
    {
      final hide:Bool = !has(text, ['mostrar', 'show', 'aparecer']);
      actions.push(HudAlpha(hide ? context.number(['para', 'to', 'ate'], 0, 0, 1) : 1, context.seconds(0.5)));
    }
    else if (has(text, ['sumir', 'desaparecer', 'fade out', 'esconder', 'hide', 'aparecer', 'fade in', 'fade']))
    {
      final appear:Bool = has(text, ['aparecer', 'fade in', 'mostrar']);
      actions.push(Fade(context.target(), appear ? 1 : 0, context.seconds(1)));
    }
    if (has(text, ['vida', 'health', 'hp']))
    {
      final gain:Bool = has(text, ['ganhar', 'curar', 'recuperar', 'gain', 'heal', 'aumentar', 'restore']);
      final percent:Float = context.number(['%', 'vida', 'health'], 2, 0, 100);
      final amount:Float = (text.indexOf('%') >= 0 || percent > 1 ? percent / 100 : percent) * 2;
      actions.push(Health(gain ? amount : -amount));
    }
    if (has(text, ['som', 'sound', 'audio', 'efeito sonoro', 'sfx', 'tocar', 'play ']) && !has(text, ['musica comecar', 'song starts']))
    {
      if (has(text, ['som', 'sound', 'sfx', 'audio']) || context.quotes.length > 0)
      {
        actions.push(PlaySound(context.quote(context.quotes.length > 0 ? context.quotes[context.quotes.length - 1] : 'confirmMenu'), 1));
      }
    }
    if (has(text, ['trocar', 'mudar', 'change', 'switch']) && has(text, ['personagem', 'character', 'oponente', 'opponent', 'jogador', 'player', ' bf', ' gf', 'namorada']))
    {
      final slot:String = has(text, ['gf', 'namorada', 'girlfriend']) ? 'gf' : (has(text, ['jogador', 'player', ' bf', 'boyfriend']) ? 'bf' : 'dad');
      actions.push(ChangeCharacter(slot, context.quote(context.quotes.length > 0 ? context.quotes[0] : 'pico')));
    }
    if (has(text, ['onda', 'wave', 'ondular', 'balancar as notas', 'sway']))
    {
      actions.push(Wave(context.number(['amplitude', 'altura', 'height'], 20, 1, 300), context.number(['velocidade', 'speed'], 4, 0.1, 30)));
    }
    if (has(text, ['velocidade', 'speed', 'scroll']) && has(text, ['nota', 'notes', 'scroll']))
    {
      actions.push(ScrollSpeed(context.number(['para', 'to', 'velocidade', 'speed'], 2.5, 0.1, 10)));
    }
    if (has(text, ['print', 'console', 'log', 'debug']))
    {
      actions.push(Print(context.quotes.length > 0 ? context.quotes[0] : 'Hello from ' + NAME));
    }
    return actions;
  }

  public static function describe(intent:AIIntent):String
  {
    final when:String = switch (intent.trigger)
    {
      case CREATE: 'When the script loads';
      case UPDATE: 'Every frame';
      case BEAT: intent.every > 1 ? 'Every ${intent.every} beats' : 'Every beat';
      case STEP: intent.every > 1 ? 'Every ${intent.every} steps' : 'Every step';
      case NOTE_HIT: intent.side == 'opponent' ? 'When the opponent hits a note' : (intent.side == 'player' ? 'When the player hits a note' : 'When a note is hit');
      case NOTE_MISS: 'When a note is missed';
      case SONG_START: 'When the song starts';
      case SONG_END: 'When the song ends';
      case COUNTDOWN: 'When the countdown starts';
      case PAUSE: 'When the game is paused';
      case GAME_OVER: 'On game over';
    }
    return when + ': ' + [for (action in intent.actions) describeAction(action)].join(', ');
  }

  static function describeAction(action:AIAction):String
  {
    return switch (action)
    {
      case CameraZoom(amount): 'camera zoom +$amount';
      case CameraShake(intensity, duration): 'camera shake $intensity for ${duration}s';
      case CameraFlash(color, duration): 'flash #$color for ${duration}s';
      case Sprite(tag, image, x, y, scale, front): 'sprite $tag ("$image") at $x, $y' + (scale != 1 ? ' scale $scale' : '') + (front ? ' in front' : ' behind');
      case Text(tag, content, x, y, size, color): 'text $tag "$content" size $size';
      case Move(target, axis, value, duration): 'move $target $axis to $value in ${duration}s';
      case Fade(target, alpha, duration): 'fade $target to $alpha in ${duration}s';
      case Spin(target, degrees, duration): 'spin $target $degrees degrees';
      case Health(amount): amount >= 0 ? 'gain ${amount} health' : 'lose ${-amount} health';
      case PlaySound(name, _): 'play sound "$name"';
      case ChangeCharacter(slot, id): 'change $slot to "$id"';
      case SpinStrums(duration): 'spin the strums';
      case HudAlpha(alpha, duration): 'fade the HUD to $alpha';
      case Print(message): 'print "$message"';
      case Wave(amplitude, speed): 'wave the notes (amplitude $amplitude)';
      case ScrollSpeed(value): 'scroll speed $value';
    }
  }
}

class ActionContext
{
  public var text:String;

  public var quotes:Array<String>;

  public var spriteIndex:Int = 0;

  public var textIndex:Int = 0;

  public var lastTarget:Null<String> = null;

  public function new(text:String, quotes:Array<String>)
  {
    this.text = text;
    this.quotes = quotes;
  }

  public function quote(value:String):String
  {
    return StringTools.replace(StringTools.replace(value, '\\', ''), '"', '');
  }

  public function number(keywords:Array<String>, fallback:Float, min:Float, max:Float):Float
  {
    for (keyword in keywords)
    {
      final after:EReg = new EReg(EReg.escape(keyword) + '\\s*(?:de|of|para|to|=|:)?\\s*(-?\\d+(?:[.,]\\d+)?)', '');
      if (after.match(text)) return clamp(parse(after.matched(1)), min, max);
      final before:EReg = new EReg('(-?\\d+(?:[.,]\\d+)?)\\s*' + EReg.escape(keyword), '');
      if (before.match(text)) return clamp(parse(before.matched(1)), min, max);
    }
    return fallback;
  }

  public function seconds(fallback:Float):Float
  {
    final pattern:EReg = ~/(\d+(?:[.,]\d+)?)\s*(?:segundos?|seconds?|secs?|s\b)/;
    if (pattern.match(text)) return clamp(parse(pattern.matched(1)), 0.01, 600);
    final ms:EReg = ~/(\d+)\s*ms\b/;
    if (ms.match(text)) return clamp(parse(ms.matched(1)) / 1000, 0.01, 600);
    return fallback;
  }

  public function coordinate(axis:String, fallback:Float):Float
  {
    final pattern:EReg = new EReg('\\b' + axis + '\\s*(?:=|:)?\\s*(-?\\d+(?:[.,]\\d+)?)', '');
    if (pattern.match(text)) return parse(pattern.matched(1));
    return fallback;
  }

  public function scale():Float
  {
    final pattern:EReg = ~/(?:escala|scale|tamanho)\s*(?:de|of|=|:)?\s*(\d+(?:[.,]\d+)?)/;
    if (pattern.match(text)) return clamp(parse(pattern.matched(1)), 0.01, 50);
    return 1;
  }

  public function color(fallback:String):String
  {
    final hex:EReg = ~/#([0-9a-f]{6})/;
    if (hex.match(text)) return hex.matched(1).toUpperCase();
    @:privateAccess
    for (name => value in SliceAI.COLORS)
    {
      if (text.indexOf(' ' + name + ' ') >= 0 || text.indexOf(' ' + name + ',') >= 0) return value;
    }
    return fallback;
  }

  public function target():String
  {
    if (text.indexOf('oponente') >= 0 || text.indexOf('opponent') >= 0 || text.indexOf(' dad') >= 0) return 'dad';
    if (text.indexOf(' gf') >= 0 || text.indexOf('namorada') >= 0 || text.indexOf('girlfriend') >= 0) return 'gf';
    if (text.indexOf(' bf') >= 0 || text.indexOf('boyfriend') >= 0 || text.indexOf('jogador') >= 0 || text.indexOf('player') >= 0) return 'boyfriend';
    if (text.indexOf('camera') >= 0 || text.indexOf('camara') >= 0) return 'camGame';
    if (text.indexOf('hud') >= 0) return 'camHUD';
    return lastTarget != null ? lastTarget : 'boyfriend';
  }

  static function parse(value:String):Float
  {
    final parsed:Float = Std.parseFloat(StringTools.replace(value, ',', '.'));
    return Math.isNaN(parsed) ? 0 : parsed;
  }

  static function clamp(value:Float, min:Float, max:Float):Float
  {
    return value < min ? min : (value > max ? max : value);
  }
}
