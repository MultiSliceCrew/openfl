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
	public static var gpuMemory(default, null):Float = 0;
	public static var peakGpuMemory(default, null):Float = 0;
	public static var peakRenderTime(default, null):Float = 0;
	public static var averageRenderTime(default, null):Float = 0;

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
		peakGpuMemory = gpuMemory;
		peakRenderTime = 0;
		averageRenderTime = 0;
		__drawCalls = 0;
		__triangles = 0;
	}

	public static function summary():String
	{
		return 'draws: $drawCalls, triangles: $triangles, render: ${Math.round(renderTime * 100) / 100}ms, gpu: ${formatBytes(gpuMemory)}';
	}

	public static function report():String
	{
		final lines:Array<String> = [
			'draw calls: $drawCalls (peak $peakDrawCalls, average ${Math.round(averageDrawCalls * 10) / 10})',
			'triangles: $triangles',
			'render time: ${Math.round(renderTime * 100) / 100}ms (peak ${Math.round(peakRenderTime * 100) / 100}ms, average ${Math.round(averageRenderTime * 100) / 100}ms)',
			'gpu memory: ${formatBytes(gpuMemory)} (peak ${formatBytes(peakGpuMemory)})',
			'frames: $frames'
		];
		return lines.join('\n');
	}

	public static function formatBytes(bytes:Float):String
	{
		final units:Array<String> = ['B', 'KB', 'MB', 'GB'];
		var value:Float = bytes;
		var unit:Int = 0;
		while (value >= 1024 && unit < units.length - 1)
		{
			value /= 1024;
			unit++;
		}
		return '${Math.round(value * 100) / 100} ${units[unit]}';
	}

	@:noCompletion private static function __changeMemory(delta:Float):Void
	{
		gpuMemory += delta;
		if (gpuMemory < 0) gpuMemory = 0;
		if (gpuMemory > peakGpuMemory) peakGpuMemory = gpuMemory;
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
		if (renderTime > peakRenderTime) peakRenderTime = renderTime;
		frames++;
		averageDrawCalls += (drawCalls - averageDrawCalls) / Math.min(frames, 60);
		averageRenderTime += (renderTime - averageRenderTime) / Math.min(frames, 60);
	}
}
#end
