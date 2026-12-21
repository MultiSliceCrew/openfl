package openfl.display;

import haxe.Timer;

/**
	Keeps a list of the bitmaps that are alive, so it is easy to see what uses the memory and to
	find bitmaps that were never disposed. Meant for debugging: while it is on, the list keeps
	every bitmap alive until `dispose()` is called on it, so turn it on, look, and turn it off.

	```haxe
	BitmapMemory.enabled = true;
	BitmapMemory.currentTag = "PlayState";
	// ...
	trace(BitmapMemory.report());
	```

	Sizes are estimates: 4 bytes per pixel for the pixels kept in memory, and 4 bytes per pixel
	for the texture on the GPU when the bitmap has one.
**/
@:access(openfl.display.BitmapData)
class BitmapMemory
{
	/**
		Whether new bitmaps are recorded. Turning it off forgets every recorded bitmap.
	**/
	public static var enabled(default, set):Bool = false;

	/**
		The tag given to bitmaps made from now on, like the name of the state that is loading.
	**/
	public static var currentTag:String = "";

	/**
		Whether the call stack is kept for each new bitmap, to find where a leaked one was made. Slow.
	**/
	public static var keepStacks:Bool = false;

	@:noCompletion private static var __entries:Array<BitmapMemoryEntry> = [];

	/**
		How many recorded bitmaps are still alive.
	**/
	public static var count(get, never):Int;

	/**
		Estimated bytes of pixels kept in memory by recorded bitmaps.
	**/
	public static var cpuBytes(get, never):Float;

	/**
		Estimated bytes of GPU textures of recorded bitmaps.
	**/
	public static var gpuBytes(get, never):Float;

	/**
		Gives a bitmap a tag after it was made.
	**/
	public static function tag(bitmap:BitmapData, name:String):Void
	{
		for (entry in __entries)
		{
			if (entry.bitmap == bitmap)
			{
				entry.tag = name;
				return;
			}
		}
	}

	/**
		Estimated bytes of pixels kept in memory by one bitmap.
	**/
	public static function cpuBytesOf(bitmap:BitmapData):Float
	{
		if (bitmap == null || bitmap.image == null) return 0;
		return bitmap.image.width * bitmap.image.height * 4.0;
	}

	/**
		Estimated bytes of the GPU texture of one bitmap.
	**/
	public static function gpuBytesOf(bitmap:BitmapData):Float
	{
		if (bitmap == null || bitmap.__texture == null) return 0;
		return bitmap.width * bitmap.height * 4.0;
	}

	/**
		The biggest alive bitmaps, biggest first.
	**/
	public static function largest(amount:Int = 10):Array<BitmapMemoryEntry>
	{
		var list = __entries.copy();
		list.sort((a, b) ->
		{
			var sizeA = cpuBytesOf(a.bitmap) + gpuBytesOf(a.bitmap);
			var sizeB = cpuBytesOf(b.bitmap) + gpuBytesOf(b.bitmap);
			return sizeA < sizeB ? 1 : (sizeA > sizeB ? -1 : 0);
		});
		if (list.length > amount) list.resize(amount);
		return list;
	}

	/**
		Estimated bytes per tag.
	**/
	public static function bytesByTag():Map<String, Float>
	{
		var result = new Map<String, Float>();
		for (entry in __entries)
		{
			var size = cpuBytesOf(entry.bitmap) + gpuBytesOf(entry.bitmap);
			result.set(entry.tag, (result.exists(entry.tag) ? result.get(entry.tag) : 0) + size);
		}
		return result;
	}

	/**
		Alive bitmaps made under another tag than `keepTag` that are older than `minAge` seconds.
		Called after a state switch with the new state's tag, these are often bitmaps the old state forgot to dispose.
	**/
	public static function leftovers(keepTag:String, minAge:Float = 1):Array<BitmapMemoryEntry>
	{
		var now = Timer.stamp();
		return [for (entry in __entries) if (entry.tag != keepTag && now - entry.created >= minAge) entry];
	}

	/**
		Forgets every recorded bitmap without disposing them.
	**/
	public static function clear():Void
	{
		__entries = [];
	}

	/**
		A short text with totals, sizes per tag and the biggest bitmaps.
	**/
	public static function report(top:Int = 8):String
	{
		var buffer = new StringBuf();
		buffer.add('Bitmaps: ${count}, memory ${__mb(cpuBytes)} MB, GPU ${__mb(gpuBytes)} MB\n');

		var tags = bytesByTag();
		var names = [for (name in tags.keys()) name];
		names.sort((a, b) -> tags.get(a) < tags.get(b) ? 1 : (tags.get(a) > tags.get(b) ? -1 : 0));
		for (name in names)
		{
			buffer.add('  [${name == "" ? "untagged" : name}] ${__mb(tags.get(name))} MB\n');
		}

		for (entry in largest(top))
		{
			var bitmap = entry.bitmap;
			buffer.add('  ${bitmap.width}x${bitmap.height} ${__mb(cpuBytesOf(bitmap) + gpuBytesOf(bitmap))} MB');
			if (entry.tag != "") buffer.add(' [${entry.tag}]');
			buffer.add('\n');
		}

		return buffer.toString();
	}

	@:noCompletion private static function __add(bitmap:BitmapData):Void
	{
		var stack = keepStacks ? haxe.CallStack.toString(haxe.CallStack.callStack()) : null;
		__entries.push(new BitmapMemoryEntry(bitmap, currentTag, Timer.stamp(), stack));
	}

	@:noCompletion private static function __remove(bitmap:BitmapData):Void
	{
		var i = __entries.length;
		while (--i >= 0)
		{
			if (__entries[i].bitmap == bitmap)
			{
				__entries[i] = __entries[__entries.length - 1];
				__entries.pop();
				return;
			}
		}
	}

	@:noCompletion private static function __mb(bytes:Float):Float
	{
		return Math.round(bytes / 1024 / 1024 * 100) / 100;
	}

	@:noCompletion private static function set_enabled(value:Bool):Bool
	{
		if (!value) __entries = [];
		return enabled = value;
	}

	@:noCompletion private static function get_count():Int
	{
		return __entries.length;
	}

	@:noCompletion private static function get_cpuBytes():Float
	{
		var total = 0.0;
		for (entry in __entries)
			total += cpuBytesOf(entry.bitmap);
		return total;
	}

	@:noCompletion private static function get_gpuBytes():Float
	{
		var total = 0.0;
		for (entry in __entries)
			total += gpuBytesOf(entry.bitmap);
		return total;
	}
}

class BitmapMemoryEntry
{
	public var bitmap(default, null):BitmapData;
	public var tag:String;
	public var created(default, null):Float;
	public var stack(default, null):Null<String>;

	public function new(bitmap:BitmapData, tag:String, created:Float, stack:Null<String>)
	{
		this.bitmap = bitmap;
		this.tag = tag;
		this.created = created;
		this.stack = stack;
	}
}
