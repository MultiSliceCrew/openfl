package openfl.display;

#if !flash
import openfl.Lib;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;
import openfl.utils.ByteArray;

/**
	Screenshots of the Stage (or any display object) and image encoding off the main thread.

	```haxe
	var shot = StageCapture.capture(null, null, 0.5);
	StageCapture.encode(shot, "png", 90, bytes -> sys.io.File.saveBytes("shot.png", bytes));
	```
**/
class StageCapture
{
	/**
		Draws `stage` (the main Stage when null) into a new BitmapData. `rect` picks a part of the stage in stage
		coordinates, and `scale` shrinks or grows the result, so a 0.5 capture costs a quarter of the memory.
	**/
	public static function capture(stage:Stage = null, rect:Rectangle = null, scale:Float = 1, transparent:Bool = false,
			background:UInt = 0xFF000000):Null<BitmapData>
	{
		if (stage == null) stage = Lib.current != null ? Lib.current.stage : null;
		if (stage == null) return null;
		var region = rect != null ? rect : new Rectangle(0, 0, stage.stageWidth, stage.stageHeight);
		return captureObject(stage, region, scale, transparent, background);
	}

	/**
		Draws a display object into a new BitmapData, using its bounds when `rect` is null.
	**/
	public static function captureObject(source:DisplayObject, rect:Rectangle = null, scale:Float = 1, transparent:Bool = true,
			background:UInt = 0):Null<BitmapData>
	{
		if (source == null || scale <= 0) return null;
		var region = rect != null ? rect : source.getBounds(source);
		var width = Math.ceil(region.width * scale);
		var height = Math.ceil(region.height * scale);
		if (width <= 0 || height <= 0) return null;
		var bitmap = new BitmapData(width, height, transparent, background);
		var matrix = new Matrix(scale, 0, 0, scale, -region.x * scale, -region.y * scale);
		bitmap.draw(source, matrix, null, null, null, true);
		return bitmap;
	}

	/**
		Encodes `bitmap` as "png" or "jpg" (quality 1 to 100) and calls `onDone` with the bytes on the main thread.
		The pixels are copied first and the encoding runs on a worker thread where threads are available,
		so the game keeps running while a big screenshot is compressed.
	**/
	public static function encode(bitmap:BitmapData, format:String = "png", quality:Int = 90, onDone:ByteArray->Void, ?onError:String->Void):Void
	{
		if (bitmap == null)
		{
			if (onError != null) onError("No image to encode");
			return;
		}
		var copy = bitmap.clone();
		var jpeg = format != null && (format.toLowerCase() == "jpg" || format.toLowerCase() == "jpeg");
		var compressor:Dynamic = jpeg ? new JPEGEncoderOptions(quality) : new PNGEncoderOptions(false);
		var future = new lime.app.Future(function()
		{
			return copy.encode(copy.rect, compressor);
		}, #if (target.threaded || html5) true #else false #end);
		future.onComplete(function(bytes:ByteArray)
		{
			copy.dispose();
			if (bytes == null)
			{
				if (onError != null) onError("The image could not be encoded");
			}
			else
				onDone(bytes);
		});
		future.onError(function(error:Dynamic)
		{
			copy.dispose();
			if (onError != null) onError(Std.string(error));
		});
	}

	#if sys
	/**
		Captures the stage and saves it to `path`, as JPEG when the path ends with .jpg or .jpeg and PNG otherwise.
	**/
	public static function saveScreenshot(path:String, scale:Float = 1, quality:Int = 90, ?onDone:String->Void, ?onError:String->Void):Void
	{
		var shot = capture(null, null, scale);
		if (shot == null)
		{
			if (onError != null) onError("There is no stage to capture");
			return;
		}
		var lower = path.toLowerCase();
		var format = StringTools.endsWith(lower, ".jpg") || StringTools.endsWith(lower, ".jpeg") ? "jpg" : "png";
		encode(shot, format, quality, function(bytes)
		{
			shot.dispose();
			try
			{
				var folder = haxe.io.Path.directory(path);
				if (folder.length > 0 && !sys.FileSystem.exists(folder)) sys.FileSystem.createDirectory(folder);
				sys.io.File.saveBytes(path, bytes);
				if (onDone != null) onDone(path);
			}
			catch (error:Dynamic)
			{
				if (onError != null) onError(Std.string(error));
			}
		}, function(error)
		{
			shot.dispose();
			if (onError != null) onError(error);
		});
	}
	#end

	/**
		A smaller copy of `source`, made by halving it step by step and then scaling the rest of the way,
		which keeps thin lines and text much cleaner than a single big downscale. Good for thumbnails.
	**/
	public static function resize(source:BitmapData, width:Int, height:Int, smooth:Bool = true):BitmapData
	{
		if (width <= 0 || height <= 0) throw "The size must be positive";
		var current = source;
		var owned = false;
		if (smooth)
		{
			while (current.width >= width * 2 && current.height >= height * 2)
			{
				var half = new BitmapData(Std.int(current.width / 2), Std.int(current.height / 2), current.transparent, 0);
				half.draw(current, new Matrix(half.width / current.width, 0, 0, half.height / current.height), null, null, null, true);
				if (owned) current.dispose();
				current = half;
				owned = true;
			}
		}
		var result = new BitmapData(width, height, source.transparent, 0);
		result.draw(current, new Matrix(width / current.width, 0, 0, height / current.height), null, null, null, smooth);
		if (owned) current.dispose();
		return result;
	}
}
#end
