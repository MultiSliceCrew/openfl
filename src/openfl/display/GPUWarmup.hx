package openfl.display;

#if !flash
import haxe.Timer;
import haxe.ds.ObjectMap;
import openfl.display3D.Context3D;
import openfl.events.Event;

@:access(openfl.display.BitmapData)
@:access(openfl.display.Shader)
@:access(openfl.display3D.Context3D)
class GPUWarmup
{
	public static var enabled:Bool = true;
	public static var budgetMs:Float = 4;
	public static var disposeImages:Bool = false;

	public static var pending(get, never):Int;
	public static var running(default, null):Bool = false;
	public static var uploaded(default, null):Int = 0;
	public static var uploadedBytes(default, null):Float = 0;
	public static var compiled(default, null):Int = 0;
	public static var failed(default, null):Int = 0;
	public static var lastFrameMs(default, null):Float = 0;
	public static var totalMs(default, null):Float = 0;

	public static var onProgress(default, null):lime.app.Event<(done:Int, total:Int) -> Void> = new lime.app.Event<(done:Int, total:Int) -> Void>();
	public static var onComplete(default, null):lime.app.Event<Void->Void> = new lime.app.Event<Void->Void>();

	@:noCompletion private static var __bitmaps:Array<BitmapData> = [];
	@:noCompletion private static var __shaders:Array<Shader> = [];
	@:noCompletion private static var __queued:ObjectMap<Dynamic, Bool> = new ObjectMap();
	@:noCompletion private static var __done:Int = 0;
	@:noCompletion private static var __total:Int = 0;
	@:noCompletion private static var __listening:Bool = false;

	public static function queueBitmap(bitmap:BitmapData):Bool
	{
		if (!enabled || bitmap == null || __queued.exists(bitmap)) return false;
		var context:Context3D = __context();
		if (context != null && !needsUpload(bitmap, context)) return false;
		__queued.set(bitmap, true);
		__bitmaps.push(bitmap);
		__total++;
		__start();
		return true;
	}

	public static function queueShader(shader:Shader):Bool
	{
		if (!enabled || shader == null || __queued.exists(shader)) return false;
		if (shader.program != null && !shader.__glSourceDirty) return false;
		__queued.set(shader, true);
		__shaders.push(shader);
		__total++;
		__start();
		return true;
	}

	public static function queueAll(bitmaps:Iterable<BitmapData>, ?shaders:Iterable<Shader>):Int
	{
		var added:Int = 0;
		if (bitmaps != null) for (bitmap in bitmaps)
			if (queueBitmap(bitmap)) added++;
		if (shaders != null) for (shader in shaders)
			if (queueShader(shader)) added++;
		return added;
	}

	public static function queueDisplayObject(object:DisplayObject):Int
	{
		var added:Int = 0;
		if (object == null) return added;
		if ((object is Bitmap))
		{
			var bitmap:Bitmap = cast object;
			if (queueBitmap(bitmap.bitmapData)) added++;
		}
		if (object.shader != null && queueShader(object.shader)) added++;
		if ((object is DisplayObjectContainer))
		{
			var container:DisplayObjectContainer = cast object;
			for (i in 0...container.numChildren)
				added += queueDisplayObject(container.getChildAt(i));
		}
		return added;
	}

	public static function needsUpload(bitmap:BitmapData, ?context:Context3D):Bool
	{
		if (bitmap == null || !bitmap.__isValid || bitmap.image == null) return false;
		if (context == null) context = __context();
		if (context == null) return false;
		return bitmap.__texture == null || bitmap.__textureContext != context.__context || bitmap.image.version > bitmap.__textureVersion;
	}

	public static function process(maxMs:Float = -1):Int
	{
		var limit:Float = maxMs >= 0 ? maxMs : budgetMs;
		var context:Context3D = __context();
		if (context == null)
		{
			if (pending > 0 && __stageMissing()) clear();
			return 0;
		}
		var started:Float = Timer.stamp();
		var work:Int = 0;
		while (pending > 0)
		{
			if (__shaders.length > 0) __compile(__shaders.shift(), context);
			else
				__upload(__bitmaps.shift(), context);
			work++;
			__done++;
			if ((Timer.stamp() - started) * 1000 >= limit) break;
		}
		lastFrameMs = (Timer.stamp() - started) * 1000;
		totalMs += lastFrameMs;
		if (work > 0) onProgress.dispatch(__done, __total);
		if (pending == 0) __finish();
		return work;
	}

	public static function flush():Int
	{
		var work:Int = 0;
		while (pending > 0)
		{
			var step:Int = process(1000);
			if (step == 0) break;
			work += step;
		}
		return work;
	}

	public static function clear():Void
	{
		__bitmaps = [];
		__shaders = [];
		__queued = new ObjectMap();
		__finish();
	}

	public static function resetStats():Void
	{
		uploaded = 0;
		uploadedBytes = 0;
		compiled = 0;
		failed = 0;
		totalMs = 0;
		lastFrameMs = 0;
	}

	public static function progress():Float
	{
		return __total == 0 ? 1 : __done / __total;
	}

	public static function report():String
	{
		return 'gpu warmup: $uploaded textures (${Math.round(uploadedBytes / 10485.76) / 100}MB), $compiled shaders, $failed failed, ${Math.round(totalMs)}ms total, $pending pending';
	}

	@:noCompletion private static function __upload(bitmap:BitmapData, context:Context3D):Void
	{
		if (bitmap == null) return;
		__queued.remove(bitmap);
		if (!needsUpload(bitmap, context)) return;
		try
		{
			var texture = bitmap.getTexture(context);
			if (texture == null)
			{
				failed++;
				return;
			}
			uploaded++;
			uploadedBytes += bitmap.width * bitmap.height * 4;
			if (disposeImages && bitmap.readable) bitmap.disposeImage();
		}
		catch (e:Dynamic)
		{
			failed++;
		}
	}

	@:noCompletion private static function __compile(shader:Shader, context:Context3D):Void
	{
		if (shader == null) return;
		__queued.remove(shader);
		if (shader.program != null && !shader.__glSourceDirty) return;
		try
		{
			if (shader.__context == null) shader.__context = context;
			shader.__init();
			if (shader.program != null) compiled++;
			else
				failed++;
		}
		catch (e:Dynamic)
		{
			failed++;
		}
	}

	@:noCompletion private static function __context():Context3D
	{
		var stage:Stage = Lib.current != null ? Lib.current.stage : null;
		return stage != null ? stage.context3D : null;
	}

	@:noCompletion private static function __stageMissing():Bool
	{
		var stage:Stage = Lib.current != null ? Lib.current.stage : null;
		return stage != null && stage.context3D == null && stage.window != null;
	}

	@:noCompletion private static function __start():Void
	{
		running = true;
		if (__listening) return;
		var stage:Stage = Lib.current != null ? Lib.current.stage : null;
		if (stage == null) return;
		stage.addEventListener(Event.ENTER_FRAME, __onFrame, false, -1000);
		__listening = true;
	}

	@:noCompletion private static function __onFrame(_:Event):Void
	{
		if (pending > 0) process();
	}

	@:noCompletion private static function __finish():Void
	{
		var wasRunning:Bool = running;
		running = false;
		__done = 0;
		__total = 0;
		if (__listening)
		{
			var stage:Stage = Lib.current != null ? Lib.current.stage : null;
			if (stage != null) stage.removeEventListener(Event.ENTER_FRAME, __onFrame);
			__listening = false;
		}
		if (wasRunning) onComplete.dispatch();
	}

	@:noCompletion private static function get_pending():Int
	{
		return __bitmaps.length + __shaders.length;
	}
}
#end
