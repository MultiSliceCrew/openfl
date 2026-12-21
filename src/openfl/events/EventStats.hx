package openfl.events;

/**
	Counts the events the game dispatches and how long their listeners take, to find what is slow
	or called far too often. Turn it on while looking, since it measures every dispatch.

	```haxe
	EventStats.enabled = true;
	// play for a while
	trace(EventStats.report());
	```

	Times include listeners of events dispatched from inside other listeners.
**/
class EventStats
{
	/**
		Whether dispatches are recorded.
	**/
	public static var enabled(default, set):Bool = false;

	/**
		Every recorded event type with its numbers.
	**/
	public static var types(default, null):Map<String, EventTypeStats> = new Map();

	/**
		Dispatches recorded in the last frame, when `frame()` is called every frame.
	**/
	public static var lastFrameDispatches(default, null):Int = 0;

	@:noCompletion private static var frameDispatches:Int = 0;

	/**
		Marks the end of a frame, for `lastFrameDispatches` and the per frame peaks.
	**/
	public static function frame():Void
	{
		lastFrameDispatches = frameDispatches;
		frameDispatches = 0;
		for (stats in types)
		{
			if (stats.thisFrame > stats.peakPerFrame) stats.peakPerFrame = stats.thisFrame;
			stats.thisFrame = 0;
		}
	}

	/**
		Forgets everything recorded.
	**/
	public static function reset():Void
	{
		types = new Map();
		frameDispatches = 0;
		lastFrameDispatches = 0;
	}

	/**
		The event types that took the most time, slowest first.
	**/
	public static function slowest(count:Int = 10):Array<EventTypeStats>
	{
		var list = [for (stats in types) stats];
		list.sort(function(a, b) return a.totalMs < b.totalMs ? 1 : (a.totalMs > b.totalMs ? -1 : 0));
		if (list.length > count) list.resize(count);
		return list;
	}

	/**
		The event types dispatched the most, busiest first.
	**/
	public static function busiest(count:Int = 10):Array<EventTypeStats>
	{
		var list = [for (stats in types) stats];
		list.sort(function(a, b) return b.dispatches - a.dispatches);
		if (list.length > count) list.resize(count);
		return list;
	}

	/**
		A short text with the slowest and busiest events.
	**/
	public static function report(count:Int = 8):String
	{
		var buffer = new StringBuf();
		buffer.add("Slowest events:\n");
		for (stats in slowest(count))
			buffer.add('  ${stats.type}: ${round(stats.totalMs)} ms over ${stats.dispatches} dispatches, worst ${round(stats.worstMs)} ms\n');
		buffer.add("Busiest events:\n");
		for (stats in busiest(count))
			buffer.add('  ${stats.type}: ${stats.dispatches} dispatches, ${stats.listenerCalls} listener calls, peak ${stats.peakPerFrame}/frame\n');
		return buffer.toString();
	}

	@:noCompletion private static function __record(type:String, listeners:Int, milliseconds:Float):Void
	{
		var stats = types.get(type);
		if (stats == null)
		{
			stats = new EventTypeStats(type);
			types.set(type, stats);
		}

		stats.dispatches++;
		stats.thisFrame++;
		stats.listenerCalls += listeners;
		stats.totalMs += milliseconds;
		if (milliseconds > stats.worstMs) stats.worstMs = milliseconds;
		frameDispatches++;
	}

	@:noCompletion private static function set_enabled(value:Bool):Bool
	{
		if (value && !enabled) reset();
		return enabled = value;
	}

	@:noCompletion private static function round(value:Float):Float
	{
		return Math.round(value * 100) / 100;
	}
}

/**
	Numbers recorded by `EventStats` for one event type.
**/
class EventTypeStats
{
	public var type(default, null):String;
	public var dispatches:Int = 0;
	public var listenerCalls:Int = 0;
	public var totalMs:Float = 0;
	public var worstMs:Float = 0;
	public var peakPerFrame:Int = 0;

	@:noCompletion public var thisFrame:Int = 0;

	public function new(type:String)
	{
		this.type = type;
	}
}
