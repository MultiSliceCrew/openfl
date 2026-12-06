package openfl.display;

#if (!flash && !html5 && sys && lime_cffi)
import haxe.crypto.Md5;
import haxe.io.Bytes;
import lime.graphics.opengl.GL;
import lime.graphics.opengl.GLProgram;
import lime.utils.DataPointer;
import sys.FileSystem;
import sys.io.File;
#end

class ShaderCache
{
	public static var enabled:Bool = true;
	public static var directory(default, null):Null<String> = null;
	public static var hits(default, null):Int = 0;
	public static var misses(default, null):Int = 0;
	public static var saved(default, null):Int = 0;
	public static var rejected(default, null):Int = 0;
	public static var savedMs(default, null):Float = 0;
	public static var supported(get, never):Bool;

	#if (!flash && !html5 && sys && lime_cffi)
	static inline final NUM_PROGRAM_BINARY_FORMATS:Int = 0x87FE;
	static inline final PROGRAM_BINARY_FORMATS:Int = 0x87FF;
	static inline final PROGRAM_BINARY_RETRIEVABLE_HINT:Int = 0x8257;
	static inline final PROGRAM_BINARY_LENGTH:Int = 0x8741;
	static inline final MAGIC:Int = 0x4F534843;

	static var checked:Bool = false;
	static var available:Bool = false;
	static var format:Int = 0;
	static var deviceKey:String = "";
	static var compileStarted:Float = 0;
	static var compileTotal:Float = 0;
	static var compileCount:Int = 0;
	#end

	public static function setDirectory(path:Null<String>):Void
	{
		directory = path;
		#if (!flash && !html5 && sys && lime_cffi)
		if (path != null && !FileSystem.exists(path))
		{
			try
			{
				FileSystem.createDirectory(path);
			}
			catch (_:Dynamic)
			{
				directory = null;
			}
		}
		#end
	}

	public static function clear():Int
	{
		var removed:Int = 0;
		#if (!flash && !html5 && sys && lime_cffi)
		if (directory == null || !FileSystem.exists(directory)) return 0;
		for (file in FileSystem.readDirectory(directory))
		{
			if (!StringTools.endsWith(file, ".glbin")) continue;
			try
			{
				FileSystem.deleteFile(directory + "/" + file);
				removed++;
			}
			catch (_:Dynamic) {}
		}
		#end
		return removed;
	}

	public static function report():String
	{
		return 'shader cache: ${supported ? "on" : "off"}, $hits hits, $misses compiled, $saved saved, $rejected rejected, about ${Math.round(savedMs)}ms saved';
	}

	#if (!flash && !html5 && sys && lime_cffi)
	@:noCompletion private static function __check():Bool
	{
		if (checked) return available;
		checked = true;
		available = false;
		try
		{
			var es:Bool = GL.type == OPENGLES;
			var version:Float = GL.version;
			if ((es && version < 3) || (!es && version < 4.1)) return false;
			var counts = Bytes.alloc(4);
			counts.setInt32(0, 0);
			GL.getIntegerv(NUM_PROGRAM_BINARY_FORMATS, DataPointer.fromBytes(counts));
			var count:Int = counts.getInt32(0);
			if (count <= 0 || count > 64) return false;
			var formats = Bytes.alloc(count * 4 + 16);
			GL.getIntegerv(PROGRAM_BINARY_FORMATS, DataPointer.fromBytes(formats));
			format = formats.getInt32(0);
			deviceKey = Std.string(GL.getString(GL.VENDOR)) + "|" + Std.string(GL.getString(GL.RENDERER)) + "|" + Std.string(GL.getString(GL.VERSION));
			available = true;
		}
		catch (_:Dynamic)
		{
			available = false;
		}
		return available;
	}

	@:noCompletion private static function __path(vertex:String, fragment:String):Null<String>
	{
		if (!enabled || directory == null || !__check()) return null;
		return directory + "/" + Md5.encode(deviceKey + "\n" + vertex + "\n" + fragment) + ".glbin";
	}

	@:noCompletion private static function __load(vertex:String, fragment:String):Null<GLProgram>
	{
		var path:Null<String> = __path(vertex, fragment);
		if (path == null || !FileSystem.exists(path)) return null;
		try
		{
			var bytes:Bytes = File.getBytes(path);
			if (bytes.length <= 12 || bytes.getInt32(0) != MAGIC)
			{
				__drop(path);
				return null;
			}
			var binaryFormat:Int = bytes.getInt32(4);
			var length:Int = bytes.getInt32(8);
			if (length <= 0 || length + 12 > bytes.length)
			{
				__drop(path);
				return null;
			}
			var program = GL.createProgram();
			var payload = Bytes.alloc(length);
			payload.blit(0, bytes, 12, length);
			GL.programBinary(program, binaryFormat, DataPointer.fromBytes(payload), length);
			if (GL.getProgramParameter(program, GL.LINK_STATUS) == 0)
			{
				GL.deleteProgram(program);
				__drop(path);
				return null;
			}
			hits++;
			savedMs += compileCount > 0 ? compileTotal / compileCount : 20;
			return program;
		}
		catch (_:Dynamic)
		{
			__drop(path);
			return null;
		}
	}

	@:noCompletion private static function __prepare(program:GLProgram):Void
	{
		compileStarted = haxe.Timer.stamp();
		if (!enabled || directory == null || !__check()) return;
		try
		{
			GL.programParameteri(program, PROGRAM_BINARY_RETRIEVABLE_HINT, 1);
		}
		catch (_:Dynamic) {}
	}

	@:noCompletion private static function __store(program:GLProgram, vertex:String, fragment:String):Void
	{
		misses++;
		if (compileStarted > 0)
		{
			compileTotal += (haxe.Timer.stamp() - compileStarted) * 1000;
			compileCount++;
			compileStarted = 0;
		}
		var path:Null<String> = __path(vertex, fragment);
		if (path == null) return;
		try
		{
			var binary:Bytes = GL.getProgramBinary(program, format);
			if (binary == null || binary.length == 0) return;
			var out = Bytes.alloc(binary.length + 12);
			out.setInt32(0, MAGIC);
			out.setInt32(4, format);
			out.setInt32(8, binary.length);
			out.blit(12, binary, 0, binary.length);
			File.saveBytes(path, out);
			saved++;
		}
		catch (_:Dynamic) {}
	}

	static function __drop(path:String):Void
	{
		rejected++;
		try
		{
			FileSystem.deleteFile(path);
		}
		catch (_:Dynamic) {}
	}
	#end

	static function get_supported():Bool
	{
		#if (!flash && !html5 && sys && lime_cffi)
		return enabled && directory != null && __check();
		#else
		return false;
		#end
	}
}
