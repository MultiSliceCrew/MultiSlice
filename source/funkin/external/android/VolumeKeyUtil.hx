package funkin.external.android;

#if android
import lime.system.JNI;

class VolumeKeyUtil
{
  static final CLASS_NAME:String = 'funkin/util/VolumeKeyUtil';

  public static function install():Void
  {
    try
    {
      final method:Null<Dynamic> = JNIUtil.createStaticMethod(CLASS_NAME, 'install', '()V');
      if (method != null) JNI.callStatic(method, []);
    }
    catch (e:Dynamic) {}
  }

  public static function setEnabled(value:Bool):Void
  {
    try
    {
      final method:Null<Dynamic> = JNIUtil.createStaticMethod(CLASS_NAME, 'setEnabled', '(Z)V');
      if (method != null) JNI.callStatic(method, [value]);
    }
    catch (e:Dynamic) {}
  }

  public static function consumeSteps():Int
  {
    try
    {
      final method:Null<Dynamic> = JNIUtil.createStaticMethod(CLASS_NAME, 'consumeSteps', '()I');
      return method == null ? 0 : JNI.callStatic(method, []);
    }
    catch (e:Dynamic)
    {
      return 0;
    }
  }

  public static function consumeMute():Bool
  {
    try
    {
      final method:Null<Dynamic> = JNIUtil.createStaticMethod(CLASS_NAME, 'consumeMute', '()Z');
      return method == null ? false : JNI.callStatic(method, []);
    }
    catch (e:Dynamic)
    {
      return false;
    }
  }
}
#end
