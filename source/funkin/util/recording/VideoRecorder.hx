package funkin.util.recording;

#if FEATURE_VIDEO_RECORDING
import flixel.util.FlxSignal.FlxTypedSignal;
import haxe.io.Bytes;
import haxe.io.Path;
import lime.graphics.RenderContext;
import lime.graphics.opengl.GL;
import sys.FileSystem;

@:cppFileCode('
#ifdef _WIN32
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#else
#include <stdio.h>
#include <signal.h>
#endif
#include <cstring>
#include <deque>
#include <vector>
#include <thread>
#include <mutex>
#include <condition_variable>
#include <atomic>

namespace ms_recorder
{
  static std::thread worker;
  static std::mutex queueLock;
  static std::condition_variable queueSignal;
  static std::deque<std::vector<unsigned char> > frames;
  static std::atomic<bool> running(false);
  static std::atomic<bool> failed(false);
  static std::atomic<int> written(0);
  static std::atomic<int> dropped(0);
  static size_t maxFrames = 120;

  #ifdef _WIN32
  static HANDLE pipeHandle = NULL;
  static PROCESS_INFORMATION processInfo;

  static bool openEncoder(const char *command)
  {
    SECURITY_ATTRIBUTES attributes;
    attributes.nLength = sizeof(attributes);
    attributes.lpSecurityDescriptor = NULL;
    attributes.bInheritHandle = TRUE;
    HANDLE readHandle = NULL;
    if (!CreatePipe(&readHandle, &pipeHandle, &attributes, 0)) return false;
    SetHandleInformation(pipeHandle, HANDLE_FLAG_INHERIT, 0);
    STARTUPINFOA startup;
    ZeroMemory(&startup, sizeof(startup));
    startup.cb = sizeof(startup);
    startup.dwFlags = STARTF_USESTDHANDLES;
    startup.hStdInput = readHandle;
    startup.hStdOutput = GetStdHandle(STD_OUTPUT_HANDLE);
    startup.hStdError = GetStdHandle(STD_ERROR_HANDLE);
    ZeroMemory(&processInfo, sizeof(processInfo));
    std::vector<char> line(command, command + strlen(command) + 1);
    BOOL created = CreateProcessA(NULL, line.data(), NULL, NULL, TRUE, CREATE_NO_WINDOW, NULL, NULL, &startup, &processInfo);
    CloseHandle(readHandle);
    if (!created)
    {
      CloseHandle(pipeHandle);
      pipeHandle = NULL;
      return false;
    }
    return true;
  }

  static bool writeEncoder(const unsigned char *data, size_t length)
  {
    size_t offset = 0;
    while (offset < length)
    {
      DWORD amount = 0;
      if (!WriteFile(pipeHandle, data + offset, (DWORD)(length - offset), &amount, NULL)) return false;
      offset += amount;
    }
    return true;
  }

  static int closeEncoder()
  {
    if (pipeHandle != NULL) CloseHandle(pipeHandle);
    pipeHandle = NULL;
    DWORD code = 0;
    if (processInfo.hProcess != NULL)
    {
      WaitForSingleObject(processInfo.hProcess, 30000);
      GetExitCodeProcess(processInfo.hProcess, &code);
      CloseHandle(processInfo.hProcess);
      CloseHandle(processInfo.hThread);
    }
    ZeroMemory(&processInfo, sizeof(processInfo));
    return (int)code;
  }
  #else
  static FILE *pipeFile = NULL;

  static bool openEncoder(const char *command)
  {
    signal(SIGPIPE, SIG_IGN);
    pipeFile = popen(command, "w");
    return pipeFile != NULL;
  }

  static bool writeEncoder(const unsigned char *data, size_t length)
  {
    return fwrite(data, 1, length, pipeFile) == length;
  }

  static int closeEncoder()
  {
    if (pipeFile == NULL) return -1;
    int code = pclose(pipeFile);
    pipeFile = NULL;
    return code;
  }
  #endif

  static void loop()
  {
    while (true)
    {
      std::vector<unsigned char> frame;
      {
        std::unique_lock<std::mutex> lock(queueLock);
        queueSignal.wait(lock, [] { return !frames.empty() || !running; });
        if (frames.empty()) break;
        frame.swap(frames.front());
        frames.pop_front();
      }
      if (failed) continue;
      if (writeEncoder(frame.data(), frame.size())) written++;
      else failed = true;
    }
  }

  static bool start(const char *command, int queueSize)
  {
    if (running) return false;
    if (!openEncoder(command)) return false;
    maxFrames = queueSize > 0 ? (size_t)queueSize : 120;
    written = 0;
    dropped = 0;
    failed = false;
    running = true;
    worker = std::thread(loop);
    return true;
  }

  static bool push(const unsigned char *data, int length, int copies)
  {
    if (!running || failed) return false;
    {
      std::lock_guard<std::mutex> lock(queueLock);
      for (int i = 0; i < copies; i++)
      {
        if (frames.size() >= maxFrames)
        {
          dropped++;
          continue;
        }
        frames.emplace_back(data, data + length);
      }
    }
    queueSignal.notify_one();
    return true;
  }

  static int stop()
  {
    if (!running) return -1;
    {
      std::lock_guard<std::mutex> lock(queueLock);
      running = false;
    }
    queueSignal.notify_all();
    if (worker.joinable()) worker.join();
    {
      std::lock_guard<std::mutex> lock(queueLock);
      frames.clear();
    }
    return closeEncoder();
  }
}
')
@:nullSafety
class VideoRecorder
{
  public static final FOLDER:String = 'recordings';

  public static var fps:Int = 60;

  public static var quality:Int = 18;

  public static var preset:String = 'veryfast';

  public static var bufferFrames:Int = 120;

  public static var recording(default, null):Bool = false;
  public static var outputPath(default, null):String = '';
  public static var lastError(default, null):String = '';

  public static var onStart(default, null):FlxTypedSignal<String->Void> = new FlxTypedSignal<String->Void>();
  public static var onStop(default, null):FlxTypedSignal<String->Void> = new FlxTypedSignal<String->Void>();

  static var buffer:Null<Bytes> = null;
  static var width:Int = 0;
  static var height:Int = 0;
  static var lastStamp:Float = 0;
  static var accumulator:Float = 0;
  static var startStamp:Float = 0;
  static var hooked:Bool = false;
  static var cachedEncoder:Null<String> = null;

  public static var elapsed(get, never):Float;

  static function get_elapsed():Float
  {
    return recording ? haxe.Timer.stamp() - startStamp : 0;
  }

  public static var framesWritten(get, never):Int;

  static function get_framesWritten():Int
  {
    return untyped __cpp__('ms_recorder::written.load()');
  }

  public static var framesDropped(get, never):Int;

  static function get_framesDropped():Int
  {
    return untyped __cpp__('ms_recorder::dropped.load()');
  }

  public static function isAvailable():Bool
  {
    return findEncoder() != null;
  }

  public static function findEncoder():Null<String>
  {
    if (cachedEncoder != null) return cachedEncoder;

    final name:String = #if windows 'ffmpeg.exe' #else 'ffmpeg' #end;
    final candidates:Array<String> = [];
    final custom:Null<String> = Sys.getEnv('FFMPEG_PATH');
    if (custom != null && custom.length > 0) candidates.push(custom);
    final programFolder:String = Path.directory(Sys.programPath());
    candidates.push(Path.join([programFolder, name]));
    candidates.push(Path.join([programFolder, 'ffmpeg', 'bin', name]));
    candidates.push(Path.join([programFolder, 'ffmpeg', name]));
    final systemPath:Null<String> = Sys.getEnv('PATH');
    if (systemPath != null)
    {
      for (folder in systemPath.split(#if windows ';' #else ':' #end))
      {
        if (folder.length > 0) candidates.push(Path.join([folder, name]));
      }
    }
    #if mac
    candidates.push('/opt/homebrew/bin/ffmpeg');
    candidates.push('/usr/local/bin/ffmpeg');
    #end

    for (candidate in candidates)
    {
      if (FileSystem.exists(candidate) && !FileSystem.isDirectory(candidate))
      {
        cachedEncoder = candidate;
        return candidate;
      }
    }
    return null;
  }

  public static function start(?path:String):Bool
  {
    if (recording) return false;

    final encoder:Null<String> = findEncoder();
    if (encoder == null)
    {
      lastError = 'FFmpeg was not found. Put ffmpeg next to the game or add it to PATH.';
      return false;
    }

    final window = FlxG.stage.window;
    width = Std.int(window.width * window.scale);
    height = Std.int(window.height * window.scale);
    if (width <= 0 || height <= 0)
    {
      lastError = 'The window has no size.';
      return false;
    }

    var target:String = path ?? '';
    if (target.length == 0)
    {
      if (!FileSystem.exists(FOLDER)) FileSystem.createDirectory(FOLDER);
      target = Path.join([FOLDER, 'recording-' + DateTools.format(Date.now(), '%Y-%m-%d_%H-%M-%S') + '.mp4']);
    }
    else
    {
      final folder:String = Path.directory(target);
      if (folder.length > 0 && !FileSystem.exists(folder)) FileSystem.createDirectory(folder);
    }
    target = FileSystem.absolutePath(target);

    final command:String = '"$encoder" -y -loglevel error -f rawvideo -pix_fmt rgba -s ${width}x${height} -r $fps -i - '
      + '-vf "vflip,scale=trunc(iw/2)*2:trunc(ih/2)*2" -c:v libx264 -preset $preset -crf $quality -pix_fmt yuv420p -movflags +faststart "$target"';

    final started:Bool = untyped __cpp__('ms_recorder::start({0}.utf8_str(), {1})', command, bufferFrames);
    if (!started)
    {
      lastError = 'Could not start FFmpeg.';
      return false;
    }

    buffer = Bytes.alloc(width * height * 4);
    outputPath = target;
    recording = true;
    accumulator = 1 / fps;
    lastStamp = haxe.Timer.stamp();
    startStamp = lastStamp;
    lastError = '';

    if (!hooked)
    {
      hooked = true;
      window.onRender.add(capture, false, -10000);
    }

    onStart.dispatch(target);
    return true;
  }

  public static function stop():Null<String>
  {
    if (!recording) return null;
    recording = false;
    final code:Int = untyped __cpp__('ms_recorder::stop()');
    buffer = null;
    if (code != 0) lastError = 'FFmpeg finished with code $code.';
    onStop.dispatch(outputPath);
    return outputPath;
  }

  public static function toggle():Bool
  {
    if (recording)
    {
      stop();
      return false;
    }
    return start();
  }

  static function capture(context:RenderContext):Void
  {
    if (!recording) return;

    final frameData:Null<Bytes> = buffer;
    if (frameData == null) return;

    final window = FlxG.stage.window;
    if (Std.int(window.width * window.scale) != width || Std.int(window.height * window.scale) != height)
    {
      lastError = 'The window was resized, so the recording stopped.';
      stop();
      return;
    }

    final now:Float = haxe.Timer.stamp();
    accumulator += now - lastStamp;
    lastStamp = now;

    final interval:Float = 1 / fps;
    var copies:Int = Std.int(accumulator / interval);
    if (copies <= 0) return;
    accumulator -= copies * interval;
    if (copies > 6) copies = 6;

    GL.pixelStorei(GL.PACK_ALIGNMENT, 1);
    GL.readPixels(0, 0, width, height, GL.RGBA, GL.UNSIGNED_BYTE, frameData);

    final data:haxe.io.BytesData = frameData.getData();
    final pushed:Bool = untyped __cpp__('ms_recorder::push((const unsigned char *){0}->GetBase(), {1}, {2})', data, frameData.length, copies);
    if (!pushed)
    {
      lastError = 'FFmpeg stopped receiving frames.';
      stop();
    }
  }
}
#end
