package openfl.utils;

import lime.graphics.Image;
import lime.graphics.ImageBuffer;
import lime.utils.UInt8Array;
import openfl.display.BitmapData;
import openfl.display.Graphics;

@:access(openfl.display.Graphics)
@:access(openfl.display.BitmapData)
class TextureFit
{
	public static var enabled:Bool = true;
	public static var maxSize:Int = 0;
	public static var memoryBudget:Float = 0;
	public static var minBudgetSize:Int = 1024;
	public static var usage:Void->Float = defaultUsage;
	public static var pack16:Bool = false;
	public static var pack16MinPixels:Int = 2048 * 2048;
	public static var dither:Bool = true;
	public static var packed(default, null):Int = 0;
	public static var packedSavedBytes(default, null):Float = 0;
	public static var collectAfterFit:Bool = true;
	public static var fitted(default, null):Int = 0;
	public static var savedBytes(default, null):Float = 0;
	public static var lastFitted(default, null):String = "";
	public static var sourceSizeOf:Null<(id:String, width:Int, height:Int) -> Null<{width:Int, height:Int}>> = null;
	public static var declared(default, null):Int = 0;

	public static function limit():Int
	{
		var gpu:Int = Graphics.maxTextureWidth != null ? Graphics.maxTextureWidth : 0;
		if (maxSize > 0 && (gpu <= 0 || maxSize < gpu)) return maxSize;
		return gpu;
	}

	public static function limitFor(width:Int, height:Int):Int
	{
		var max:Int = limit();
		if (memoryBudget <= 0) return max;
		var used:Float = usage != null ? usage() : defaultUsage();
		var size:Int = max > 0 ? Std.int(Math.min(max, Math.max(width, height))) : Std.int(Math.max(width, height));
		while (size > minBudgetSize && used + bytesAt(width, height, size) > memoryBudget)
			size = Std.int(size / 2);
		return size >= Math.max(width, height) ? max : size;
	}

	public static function needsFit(width:Int, height:Int):Bool
	{
		var max:Int = limitFor(width, height);
		return enabled && max > 0 && (width > max || height > max);
	}

	static function bytesAt(width:Int, height:Int, size:Int):Float
	{
		var scale:Float = Math.min(1, size / Math.max(width, height));
		return Math.ceil(width * scale) * Math.ceil(height * scale) * 4.0;
	}

	public static function fitImage(image:Image, ?id:String):Image
	{
		if (image == null || image.buffer == null || image.buffer.data == null || !needsFit(image.width, image.height)) return image;

		var max:Int = limitFor(image.width, image.height);
		var sourceWidth:Int = image.width;
		var sourceHeight:Int = image.height;
		var current:Image = image;

		while (current.width > max * 2 || current.height > max * 2 || ((current.width > max || current.height > max) && canHalve(current, max)))
		{
			var half:Null<Image> = halve(current);
			if (half == null) break;
			current = half;
		}

		if (current.width > max || current.height > max)
		{
			var scale:Float = Math.min(max / current.width, max / current.height);
			var copy:Image = current == image ? image.clone() : current;
			copy.resize(Std.int(Math.max(1, Math.min(max, Math.floor(current.width * scale)))),
				Std.int(Math.max(1, Math.min(max, Math.floor(current.height * scale)))));
			current = copy;
		}

		if (current == image) return image;

		#if cpp
		if (collectAfterFit && sourceWidth * sourceHeight * 4.0 >= 32 * 1024 * 1024) cpp.vm.Gc.run(true);
		#end

		fitted++;
		savedBytes += (sourceWidth * sourceHeight - current.width * current.height) * 4.0;
		lastFitted = (id != null ? id : "image") + ' ${sourceWidth}x${sourceHeight} -> ${current.width}x${current.height}';
		return current;
	}

	public static function fromImage(image:Image, transparent:Bool = true, hardware:Bool = false, ?id:String):BitmapData
	{
		if (image == null) return null;
		var sourceWidth:Int = image.width;
		var sourceHeight:Int = image.height;
		var declaredSize:Null<{width:Int, height:Int}> = null;
		if (sourceSizeOf != null && id != null)
		{
			declaredSize = try sourceSizeOf(id, image.width, image.height) catch (_:Dynamic) null;
			if (declaredSize != null && (declaredSize.width < image.width || declaredSize.height < image.height)) declaredSize = null;
		}
		if (declaredSize != null)
		{
			sourceWidth = declaredSize.width;
			sourceHeight = declaredSize.height;
			declared++;
		}
		var result:Image = fitImage(image, id);
		var bitmapData:BitmapData = BitmapData.fromImage(result, transparent, hardware);
		if (bitmapData != null && (result != image || declaredSize != null))
		{
			bitmapData.sourceWidth = sourceWidth;
			bitmapData.sourceHeight = sourceHeight;
		}
		return bitmapData;
	}

	public static function shouldPack(width:Int, height:Int, transparent:Bool):Bool
	{
		return pack16 && width * height >= pack16MinPixels;
	}

	static final BAYER:Array<Int> = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];

	public static function pack(data:lime.utils.UInt8Array, width:Int, height:Int, bgra:Bool, transparent:Bool):lime.utils.UInt16Array
	{
		var out = new lime.utils.UInt16Array(width * height);
		var red:Int = bgra ? 2 : 0;
		var blue:Int = bgra ? 0 : 2;
		var index:Int = 0;
		var source:Int = 0;

		for (y in 0...height)
		{
			var row:Int = (y & 3) << 2;
			for (x in 0...width)
			{
				var noise:Int = dither ? BAYER[row | (x & 3)] : 8;
				var r:Int = data[source + red];
				var g:Int = data[source + 1];
				var b:Int = data[source + blue];

				if (transparent)
				{
					var a:Int = data[source + 3];
					var step:Int = noise * 16 + 8;
					out[index] = (quantize(r, 15, step) << 12) | (quantize(g, 15, step) << 8) | (quantize(b, 15, step) << 4) | quantize(a, 15, step);
				}
				else
				{
					var step:Int = noise * 16 + 8;
					out[index] = (quantize(r, 31, step) << 11) | (quantize(g, 63, step) << 5) | quantize(b, 31, step);
				}

				index++;
				source += 4;
			}
		}

		packed++;
		packedSavedBytes += width * height * 2.0;
		return out;
	}

	static inline function quantize(value:Int, levels:Int, step:Int):Int
	{
		var result:Int = Std.int((value * levels + step) / 255);
		return result > levels ? levels : result;
	}

	static function defaultUsage():Float
	{
		return openfl.display.RenderStats.gpuMemory;
	}

	public static function report():String
	{
		return 'texture limit: ${limit()}${maxSize > 0 ? ' (cap $maxSize)' : ''}${memoryBudget > 0 ? ' | budget ' + openfl.display.RenderStats.formatBytes(memoryBudget) : ''} | fitted: $fitted${declared > 0 ? ' | pre-shrunk: $declared' : ''} | saved: ${openfl.display.RenderStats.formatBytes(savedBytes)}'
			+ (lastFitted.length > 0 ? ' | last: $lastFitted' : '')
			+ (pack16 ? ' | 16-bit textures: $packed (saved ${openfl.display.RenderStats.formatBytes(packedSavedBytes)})' : '');
	}

	static function canHalve(image:Image, max:Int):Bool
	{
		return Math.ceil(image.width / 2) <= max && Math.ceil(image.height / 2) <= max && (image.width > max || image.height > max)
			&& Math.max(image.width / max, image.height / max) > 1.6;
	}

	static function halve(image:Image):Null<Image>
	{
		var width:Int = image.width;
		var height:Int = image.height;
		if (width < 2 && height < 2) return null;

		var buffer:ImageBuffer = image.buffer;
		var data:UInt8Array = image.data;
		if (data == null) return null;

		var stride:Int = buffer.width * 4;
		var originX:Int = image.offsetX;
		var originY:Int = image.offsetY;
		var newWidth:Int = Std.int(Math.max(1, Math.ceil(width / 2)));
		var newHeight:Int = Std.int(Math.max(1, Math.ceil(height / 2)));
		var out:UInt8Array = new UInt8Array(newWidth * newHeight * 4);
		var premultiplied:Bool = buffer.premultiplied;

		for (y in 0...newHeight)
		{
			var y0:Int = y * 2;
			var y1:Int = y0 + 1 < height ? y0 + 1 : y0;
			for (x in 0...newWidth)
			{
				var x0:Int = x * 2;
				var x1:Int = x0 + 1 < width ? x0 + 1 : x0;
				var a:Int = ((originY + y0) * stride) + (originX + x0) * 4;
				var b:Int = ((originY + y0) * stride) + (originX + x1) * 4;
				var c:Int = ((originY + y1) * stride) + (originX + x0) * 4;
				var d:Int = ((originY + y1) * stride) + (originX + x1) * 4;
				var index:Int = (y * newWidth + x) * 4;

				var alphaA:Int = data[a + 3];
				var alphaB:Int = data[b + 3];
				var alphaC:Int = data[c + 3];
				var alphaD:Int = data[d + 3];
				var alphaSum:Int = alphaA + alphaB + alphaC + alphaD;
				out[index + 3] = (alphaSum + 2) >> 2;

				if (premultiplied || alphaSum == 0)
				{
					for (channel in 0...3)
						out[index + channel] = (data[a + channel] + data[b + channel] + data[c + channel] + data[d + channel] + 2) >> 2;
				}
				else
				{
					for (channel in 0...3)
					{
						var weighted:Int = data[a + channel] * alphaA + data[b + channel] * alphaB + data[c + channel] * alphaC + data[d + channel] * alphaD;
						out[index + channel] = Std.int(Math.min(255, (weighted + (alphaSum >> 1)) / alphaSum));
					}
				}
			}
		}

		var newBuffer:ImageBuffer = new ImageBuffer(out, newWidth, newHeight, buffer.bitsPerPixel, buffer.format);
		newBuffer.premultiplied = premultiplied;
		newBuffer.transparent = buffer.transparent;
		return new Image(newBuffer, 0, 0, newWidth, newHeight);
	}
}
