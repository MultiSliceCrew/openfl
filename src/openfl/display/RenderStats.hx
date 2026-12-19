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
	public static var shaderBlendDraws(default, null):Int = 0;
	public static var blendModes(default, null):Map<String, Int> = [];
	public static var glVersion(default, null):String = '';
	public static var glRenderer(default, null):String = '';
	public static var glVendor(default, null):String = '';
	public static var blendMinMax(default, null):Bool = false;
	public static var maxTextureSize(default, null):Int = 0;
	public static var checkUploads:Bool = true;
	public static var textureUploads(default, null):Int = 0;
	public static var textureUploadBytes(default, null):Float = 0;
	public static var peakTextureUploads(default, null):Int = 0;
	public static var totalTextureUploads(default, null):Int = 0;
	public static var uploadFrames(default, null):Int = 0;
	public static var onUploadFrame(default, null):lime.app.Event<(count:Int, bytes:Float) -> Void> = new lime.app.Event<(count:Int, bytes:Float) -> Void>();
	public static var failedUploads(default, null):Int = 0;
	public static var lastUploadError(default, null):String = '';
	public static var onUploadFailed(default, null):lime.app.Event<(width:Int, height:Int, error:String) -> Void> = new lime.app.Event<(width:Int, height:Int, error:String) -> Void>();

	public static var programSwitches(default, null):Int = 0;
	public static var targetSwitches(default, null):Int = 0;
	public static var liveTextures(default, null):Int = 0;
	public static var peakLiveTextures(default, null):Int = 0;
	public static var slowFrameThreshold:Float = 8;
	public static var slowFrames(default, null):Int = 0;
	public static var historySize:Int = 120;
	public static var renderTimeHistory(default, null):Array<Float> = [];
	public static var drawCallHistory(default, null):Array<Int> = [];
	public static var onSlowFrame(default, null):lime.app.Event<(renderTime:Float, drawCalls:Int) -> Void> = new lime.app.Event<(renderTime:Float, drawCalls:Int) -> Void>();

	@:noCompletion private static var __programSwitches:Int = 0;
	@:noCompletion private static var __targetSwitches:Int = 0;
	@:noCompletion private static var __drawCalls:Int = 0;
	@:noCompletion private static var __triangles:Int = 0;
	@:noCompletion private static var __start:Float = 0;
	@:noCompletion private static var __shaderBlendDraws:Int = 0;
	@:noCompletion private static var __textureUploads:Int = 0;
	@:noCompletion private static var __textureUploadBytes:Float = 0;
	@:noCompletion private static var __blendModes:Map<String, Int> = [];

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
		shaderBlendDraws = 0;
		__shaderBlendDraws = 0;
		blendModes = [];
		__blendModes = [];
		textureUploads = 0;
		textureUploadBytes = 0;
		peakTextureUploads = 0;
		totalTextureUploads = 0;
		uploadFrames = 0;
		__textureUploads = 0;
		__textureUploadBytes = 0;
		programSwitches = 0;
		targetSwitches = 0;
		__programSwitches = 0;
		__targetSwitches = 0;
		peakLiveTextures = liveTextures;
		slowFrames = 0;
		renderTimeHistory = [];
		drawCallHistory = [];
	}

	public static function percentile(values:Array<Float>, percent:Float):Float
	{
		if (values.length == 0) return 0;
		final sorted:Array<Float> = values.copy();
		sorted.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
		final index:Int = Std.int(Math.min(sorted.length - 1, Math.max(0, Math.ceil(percent / 100 * sorted.length) - 1)));
		return sorted[index];
	}

	public static function context():String
	{
		return 'gl: $glVersion | $glRenderer | $glVendor | min/max blend: ${blendMinMax ? 'yes' : 'no'} | max texture: $maxTextureSize';
	}

	public static function blendReport():String
	{
		final names:Array<String> = [for (name in blendModes.keys()) name];
		names.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
		final parts:Array<String> = [for (name in names) '$name ${blendModes.get(name)}'];
		return 'blend modes: ${parts.length == 0 ? 'normal only' : parts.join(', ')} | shader blend draws: $shaderBlendDraws';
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
			'frames: $frames (slow: $slowFrames over ${slowFrameThreshold}ms, p95 ${Math.round(percentile(renderTimeHistory, 95) * 100) / 100}ms)',
			'program switches: $programSwitches, render target switches: $targetSwitches',
			'live textures: $liveTextures (peak $peakLiveTextures)',
			blendReport(),
			context(),
			'texture uploads: $textureUploads this frame (peak $peakTextureUploads, total $totalTextureUploads in $uploadFrames frames)',
			'failed texture uploads: $failedUploads' + (lastUploadError.length > 0 ? ' (last: $lastUploadError)' : ''),
			openfl.utils.TextureFit.report()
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

	@:noCompletion private static function __countUpload(width:Int, height:Int):Void
	{
		if (!enabled) return;
		__textureUploads++;
		totalTextureUploads++;
		__textureUploadBytes += width * height * 4;
	}

	@:noCompletion private static function __countBlend(mode:BlendMode, shader:Bool):Void
	{
		if (!enabled || mode == null || mode == NORMAL) return;
		final name:String = Std.string(mode);
		__blendModes.set(name, (__blendModes.exists(name) ? __blendModes.get(name) : 0) + 1);
		if (shader) __shaderBlendDraws++;
	}

	public static function errorName(error:Int):String
	{
		return switch (error)
		{
			case 0x0500: 'INVALID_ENUM';
			case 0x0501: 'INVALID_VALUE';
			case 0x0502: 'INVALID_OPERATION';
			case 0x0505: 'OUT_OF_MEMORY';
			case 0x0506: 'INVALID_FRAMEBUFFER_OPERATION';
			default: '0x' + StringTools.hex(error);
		};
	}

	@:noCompletion private static function __uploadFailed(width:Int, height:Int, error:Int):Void
	{
		failedUploads++;
		lastUploadError = '${width}x${height} ${errorName(error)}';
		onUploadFailed.dispatch(width, height, errorName(error));
	}

	@:noCompletion private static function __setContext(version:String, renderer:String, vendor:String, minMax:Bool, textureSize:Int):Void
	{
		glVersion = version == null ? '' : version;
		glRenderer = renderer == null ? '' : renderer;
		glVendor = vendor == null ? '' : vendor;
		blendMinMax = minMax;
		maxTextureSize = textureSize;
	}

	@:noCompletion private static function __beginFrame():Void
	{
		if (!enabled) return;
		__drawCalls = 0;
		__triangles = 0;
		__shaderBlendDraws = 0;
		__blendModes = [];
		__textureUploads = 0;
		__textureUploadBytes = 0;
		__programSwitches = 0;
		__targetSwitches = 0;
		__start = haxe.Timer.stamp();
	}

	@:noCompletion private static function __endFrame():Void
	{
		if (!enabled) return;
		drawCalls = __drawCalls;
		triangles = __triangles;
		shaderBlendDraws = __shaderBlendDraws;
		blendModes = __blendModes;
		textureUploads = __textureUploads;
		textureUploadBytes = __textureUploadBytes;
		if (textureUploads > peakTextureUploads) peakTextureUploads = textureUploads;
		if (textureUploads > 0)
		{
			uploadFrames++;
			onUploadFrame.dispatch(textureUploads, textureUploadBytes);
		}
		renderTime = (haxe.Timer.stamp() - __start) * 1000;
		if (drawCalls > peakDrawCalls) peakDrawCalls = drawCalls;
		if (renderTime > peakRenderTime) peakRenderTime = renderTime;
		frames++;
		averageDrawCalls += (drawCalls - averageDrawCalls) / Math.min(frames, 60);
		averageRenderTime += (renderTime - averageRenderTime) / Math.min(frames, 60);
		programSwitches = __programSwitches;
		targetSwitches = __targetSwitches;
		renderTimeHistory.push(renderTime);
		drawCallHistory.push(drawCalls);
		while (renderTimeHistory.length > historySize)
			renderTimeHistory.shift();
		while (drawCallHistory.length > historySize)
			drawCallHistory.shift();
		if (slowFrameThreshold > 0 && renderTime > slowFrameThreshold)
		{
			slowFrames++;
			onSlowFrame.dispatch(renderTime, drawCalls);
		}
	}

	@:noCompletion private static inline function __countProgramSwitch():Void
	{
		__programSwitches++;
	}

	@:noCompletion private static inline function __countTargetSwitch():Void
	{
		__targetSwitches++;
	}

	@:noCompletion private static function __textureCreated():Void
	{
		liveTextures++;
		if (liveTextures > peakLiveTextures) peakLiveTextures = liveTextures;
	}

	@:noCompletion private static function __textureDisposed():Void
	{
		if (liveTextures > 0) liveTextures--;
	}
}
#end
