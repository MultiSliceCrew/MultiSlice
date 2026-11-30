package funkin.modding.archive;

#if sys
interface ModStorage
{
  public function exists(path:String):Bool;

  public function isFile(path:String):Bool;

  public function isDirectory(path:String):Bool;

  public function readDirectory(path:String):Array<String>;

  public function getContent(path:String):Null<String>;

  public function getBytes(path:String):Null<haxe.io.Bytes>;

  public function stamp(path:String):String;

  public function write(path:String, content:String):Void;

  public function delete(path:String):Void;

  public function listFiles():Array<String>;
}
#end
