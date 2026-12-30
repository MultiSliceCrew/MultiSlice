package funkin.audio.effects;

#if (lime_miniaudio && FEATURE_MINIAUDIO && cpp)
import lime.media.filters.bridge.BridgeFilterProcessor;
import lime.utils.Float32Array;
import miniaudio.MiniAudioChain;
import miniaudio.MiniAudioProfile;

class ProfileProcessor extends BridgeFilterProcessor
{
  public final chain:MiniAudioChain;
  public var profile(default, set):Dynamic;
  public var amount(default, set):Float = 1;
  public var mix(default, set):Float = 1;

  public function new(profile:Dynamic, amount:Float = 1, sampleRate:Int = 48000, channels:Int = 2)
  {
    super();
    chain = new MiniAudioChain(sampleRate, channels);
    @:bypassAccessor this.amount = amount;
    this.profile = profile;
  }

  override public function process(frames:Float32Array, frameCount:Int, channels:Int, sampleRate:Int):Void
  {
    if (channels == chain.channels) chain.processBytes(frames.buffer, frameCount, frames.byteOffset);
  }

  public function dispose():Void
  {
    chain.release();
  }

  function refresh():Void
  {
    chain.apply(MiniAudioProfile.parse(profile), amount);
  }

  function set_profile(value:Dynamic):Dynamic
  {
    profile = value;
    refresh();
    return value;
  }

  function set_amount(value:Float):Float
  {
    if (amount == value) return value;
    amount = value;
    refresh();
    return value;
  }

  function set_mix(value:Float):Float
  {
    mix = value;
    chain.setMix(value, 200);
    return value;
  }
}
#end
