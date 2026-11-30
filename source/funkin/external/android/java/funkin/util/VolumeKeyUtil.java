package funkin.util;

import android.app.Activity;
import android.view.KeyEvent;
import android.view.Window;
import java.lang.reflect.InvocationHandler;
import java.lang.reflect.Method;
import java.lang.reflect.Proxy;
import org.haxe.extension.Extension;

public class VolumeKeyUtil
{
  private static volatile int pending = 0;
  private static volatile boolean mutePending = false;
  private static volatile boolean enabled = true;
  private static boolean installed = false;

  public static void install()
  {
    final Activity activity = Extension.mainActivity;
    if (activity == null || installed) return;
    installed = true;
    activity.runOnUiThread(new Runnable()
    {
      @Override
      public void run()
      {
        final Window window = activity.getWindow();
        if (window == null) return;
        final Window.Callback original = window.getCallback();
        if (original == null) return;
        final Window.Callback wrapped = (Window.Callback) Proxy.newProxyInstance(Window.Callback.class.getClassLoader(), new Class<?>[] {Window.Callback.class}, new InvocationHandler()
        {
          @Override
          public Object invoke(Object proxy, Method method, Object[] args) throws Throwable
          {
            if (enabled && "dispatchKeyEvent".equals(method.getName()) && args != null && args.length == 1 && args[0] instanceof KeyEvent)
            {
              final KeyEvent event = (KeyEvent) args[0];
              final int code = event.getKeyCode();
              if (code == KeyEvent.KEYCODE_VOLUME_UP || code == KeyEvent.KEYCODE_VOLUME_DOWN || code == KeyEvent.KEYCODE_VOLUME_MUTE)
              {
                if (event.getAction() == KeyEvent.ACTION_DOWN)
                {
                  if (code == KeyEvent.KEYCODE_VOLUME_UP) pending++;
                  else if (code == KeyEvent.KEYCODE_VOLUME_DOWN) pending--;
                  else if (event.getRepeatCount() == 0) mutePending = true;
                }
                return true;
              }
            }
            try
            {
              return method.invoke(original, args);
            }
            catch (java.lang.reflect.InvocationTargetException e)
            {
              throw e.getCause();
            }
          }
        });
        window.setCallback(wrapped);
      }
    });
  }

  public static void setEnabled(boolean value)
  {
    enabled = value;
  }

  public static int consumeSteps()
  {
    final int value = pending;
    pending = 0;
    return value;
  }

  public static boolean consumeMute()
  {
    final boolean value = mutePending;
    mutePending = false;
    return value;
  }
}
