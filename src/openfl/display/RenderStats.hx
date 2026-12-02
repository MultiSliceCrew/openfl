package openfl.display;

#if !flash
@:access(openfl.display3D.Context3D)
class RenderStats
{
	public static var enabled:Bool = true;

	public static var drawCalls(default, null):Int = 0;
	public static var triangles(default, null):Int = 0;
	public static var renderTime(default, null):Float = 0;
	public static var peakDrawCalls(default, null):Int = 0;
	public static var averageDrawCalls(default, null):Float = 0;
	public static var frames(default, null):Int = 0;

	@:noCompletion private static var __drawCalls:Int = 0;
	@:noCompletion private static var __triangles:Int = 0;
	@:noCompletion private static var __start:Float = 0;

	public static function reset():Void
	{
		drawCalls = 0;
		triangles = 0;
		renderTime = 0;
		peakDrawCalls = 0;
		averageDrawCalls = 0;
		frames = 0;
		__drawCalls = 0;
		__triangles = 0;
	}

	public static function summary():String
	{
		return 'draws: $drawCalls, triangles: $triangles, render: ${Math.round(renderTime * 100) / 100}ms';
	}

	@:noCompletion private static inline function __countDraw(vertexCount:Int):Void
	{
		if (enabled)
		{
			__drawCalls++;
			__triangles += Std.int(vertexCount / 3);
		}
	}

	@:noCompletion private static function __beginFrame():Void
	{
		if (!enabled) return;
		__drawCalls = 0;
		__triangles = 0;
		__start = haxe.Timer.stamp();
	}

	@:noCompletion private static function __endFrame():Void
	{
		if (!enabled) return;
		drawCalls = __drawCalls;
		triangles = __triangles;
		renderTime = (haxe.Timer.stamp() - __start) * 1000;
		if (drawCalls > peakDrawCalls) peakDrawCalls = drawCalls;
		frames++;
		averageDrawCalls += (drawCalls - averageDrawCalls) / Math.min(frames, 60);
	}
}
#end
