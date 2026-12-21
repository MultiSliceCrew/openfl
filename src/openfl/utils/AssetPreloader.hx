package openfl.utils;

import openfl.events.Event;
import openfl.events.EventDispatcher;
import openfl.events.IOErrorEvent;
import openfl.events.ProgressEvent;

/**
	Loads many assets in the background, a few at a time, so the game keeps running and a loading
	screen can show real progress. Loaded assets go into the `Assets` cache, so the usual
	`Assets.getBitmapData()` and friends find them right away.

	```haxe
	var preloader = new AssetPreloader();
	preloader.addAll(Assets.list(IMAGE));
	preloader.add("assets/music/menu.ogg", MUSIC, 10);
	preloader.addEventListener(ProgressEvent.PROGRESS, e -> bar.scaleX = preloader.progress);
	preloader.addEventListener(Event.COMPLETE, _ -> startGame());
	preloader.start();
	```
**/
class AssetPreloader extends EventDispatcher
{
	/**
		How many assets load at the same time.
	**/
	public var concurrency:Int = 4;

	/**
		Whether loaded assets are kept in the `Assets` cache.
	**/
	public var useCache:Bool = true;

	/**
		How far the whole load is, from `0` to `1`. Assets in the middle of loading count by their bytes.
	**/
	public var progress(get, never):Float;

	/**
		Assets finished, failed ones included.
	**/
	public var loaded(default, null):Int = 0;

	/**
		Assets that are queued, loading or finished.
	**/
	public var total(default, null):Int = 0;

	/**
		Ids of the assets that could not be loaded.
	**/
	public var failed(default, null):Array<String> = [];

	/**
		Whether every queued asset finished.
	**/
	public var complete(default, null):Bool = false;

	/**
		Whether `start()` was called and the load is not finished or cancelled.
	**/
	public var running(default, null):Bool = false;

	/**
		Milliseconds since `start()`.
	**/
	public var elapsed(get, never):Float;

	@:noCompletion private var __queue:Array<PreloadItem> = [];
	@:noCompletion private var __active:Array<PreloadItem> = [];
	@:noCompletion private var __startTime:Float = 0;
	@:noCompletion private var __endTime:Float = -1;
	@:noCompletion private var __added:Map<String, Bool> = new Map();

	public function new()
	{
		super();
	}

	/**
		Adds an asset to load. Assets with a higher priority load first. An id added twice is loaded once.
		@param type When `null`, the type is taken from the asset list.
	**/
	public function add(id:String, ?type:AssetType, priority:Int = 0):AssetPreloader
	{
		if (id == null || __added.exists(id)) return this;
		__added.set(id, true);

		var item = new PreloadItem(id, type != null ? type : guessType(id), priority);
		var index = 0;
		while (index < __queue.length && __queue[index].priority >= priority)
			index++;
		__queue.insert(index, item);
		total++;
		complete = false;

		if (running) __fill();
		return this;
	}

	/**
		Adds many assets of the same type and priority.
	**/
	public function addAll(ids:Array<String>, ?type:AssetType, priority:Int = 0):AssetPreloader
	{
		for (id in ids)
			add(id, type, priority);
		return this;
	}

	/**
		Starts loading. Dispatches `ProgressEvent.PROGRESS` as assets load, `IOErrorEvent.IO_ERROR` for each
		asset that fails, and `Event.COMPLETE` once everything finished.
	**/
	public function start():Void
	{
		if (running) return;
		running = true;
		__startTime = haxe.Timer.stamp();
		__endTime = -1;

		if (__queue.length == 0 && __active.length == 0)
		{
			__finish();
			return;
		}

		__fill();
	}

	/**
		Stops starting new loads. Assets already loading still finish.
	**/
	public function cancel():Void
	{
		running = false;
		total -= __queue.length;
		for (item in __queue)
			__added.remove(item.id);
		__queue = [];
	}

	@:noCompletion private function __fill():Void
	{
		while (running && __active.length < (concurrency < 1 ? 1 : concurrency) && __queue.length > 0)
		{
			var item = __queue.shift();
			__active.push(item);
			__load(item);
		}
	}

	@:noCompletion private function __load(item:PreloadItem):Void
	{
		var future:Future<Dynamic> = try switch (item.type)
		{
			case IMAGE: cast Assets.loadBitmapData(item.id, useCache);
			case SOUND: cast Assets.loadSound(item.id, useCache);
			case MUSIC: cast Assets.loadMusic(item.id, useCache);
			case FONT: cast Assets.loadFont(item.id, useCache);
			case TEXT: cast Assets.loadText(item.id);
			default: cast Assets.loadBytes(item.id);
		}
		catch (e:Dynamic) null;

		if (future == null)
		{
			__done(item, false);
			return;
		}

		future.onProgress(function(bytesLoaded:Int, bytesTotal:Int)
		{
			item.fraction = bytesTotal > 0 ? bytesLoaded / bytesTotal : 0;
			__dispatchProgress();
		});
		future.onComplete(function(_) __done(item, true));
		future.onError(function(_) __done(item, false));
	}

	@:noCompletion private function __done(item:PreloadItem, ok:Bool):Void
	{
		if (item.finished) return;
		item.finished = true;
		item.fraction = 1;
		__active.remove(item);
		loaded++;

		if (!ok)
		{
			failed.push(item.id);
			dispatchEvent(new IOErrorEvent(IOErrorEvent.IO_ERROR, false, false, 'Could not load ${item.id}'));
		}

		__dispatchProgress();
		__fill();

		if (__queue.length == 0 && __active.length == 0 && loaded >= total) __finish();
	}

	@:noCompletion private function __finish():Void
	{
		if (complete) return;
		complete = true;
		running = false;
		__endTime = haxe.Timer.stamp();
		dispatchEvent(new Event(Event.COMPLETE));
	}

	@:noCompletion private function __dispatchProgress():Void
	{
		dispatchEvent(new ProgressEvent(ProgressEvent.PROGRESS, false, false, Std.int(progress * 1000), 1000));
	}

	@:noCompletion private static function guessType(id:String):AssetType
	{
		for (type in [AssetType.IMAGE, AssetType.SOUND, AssetType.MUSIC, AssetType.FONT, AssetType.TEXT])
		{
			if (Assets.exists(id, type)) return type;
		}
		return BINARY;
	}

	@:noCompletion private function get_progress():Float
	{
		if (total <= 0) return complete ? 1 : 0;
		var sum:Float = loaded;
		for (item in __active)
			sum += item.fraction;
		return Math.min(1, sum / total);
	}

	@:noCompletion private function get_elapsed():Float
	{
		if (__startTime == 0) return 0;
		var end = __endTime >= 0 ? __endTime : haxe.Timer.stamp();
		return (end - __startTime) * 1000;
	}
}

@:noCompletion private class PreloadItem
{
	public var id:String;
	public var type:AssetType;
	public var priority:Int;
	public var fraction:Float = 0;
	public var finished:Bool = false;

	public function new(id:String, type:AssetType, priority:Int)
	{
		this.id = id;
		this.type = type;
		this.priority = priority;
	}
}
