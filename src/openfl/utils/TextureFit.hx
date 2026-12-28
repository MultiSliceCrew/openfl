package openfl.utils;

import lime.graphics.Image;
import lime.graphics.ImageBuffer;
import lime.utils.UInt8Array;
import openfl.display.BitmapData;
import openfl.display.Graphics;

@:access(openfl.display.Graphics)
@:access(openfl.display.BitmapData)
#if cpp
@:cppFileCode('
#include <vector>
#include <math.h>

static void openfl_texture_fit(const unsigned char *src, int stride, int sw, int sh, unsigned char *dst, int dw, int dh, bool premultiplied)
{
	if (dw * 2 == sw && dh * 2 == sh)
	{
		for (int y = 0; y < dh; y++)
		{
			const unsigned char *a = src + (size_t)(y * 2) * stride;
			const unsigned char *b = a + stride;
			unsigned char *out = dst + (size_t)y * dw * 4;
			for (int x = 0; x < dw; x++, a += 8, b += 8, out += 4)
			{
				unsigned int sum = a[3] + a[7] + b[3] + b[7];
				if (premultiplied || sum == 0 || sum == 1020)
				{
					out[0] = (a[0] + a[4] + b[0] + b[4] + 2) >> 2;
					out[1] = (a[1] + a[5] + b[1] + b[5] + 2) >> 2;
					out[2] = (a[2] + a[6] + b[2] + b[6] + 2) >> 2;
				}
				else
				{
					unsigned int half = sum >> 1;
					out[0] = (a[0] * a[3] + a[4] * a[7] + b[0] * b[3] + b[4] * b[7] + half) / sum;
					out[1] = (a[1] * a[3] + a[5] * a[7] + b[1] * b[3] + b[5] * b[7] + half) / sum;
					out[2] = (a[2] * a[3] + a[6] * a[7] + b[2] * b[3] + b[6] * b[7] + half) / sum;
				}
				out[3] = (sum + 2) >> 2;
			}
		}
		return;
	}

	double stepX = (double)sw / dw, stepY = (double)sh / dh;
	std::vector<int> first(dw), count(dw);
	std::vector<float> weights;
	weights.reserve((size_t)sw + dw * 2);
	for (int x = 0; x < dw; x++)
	{
		double from = x * stepX, to = from + stepX;
		int start = (int)floor(from), end = (int)ceil(to - 1e-9);
		if (end > sw) end = sw;
		if (end <= start) end = start + 1;
		first[x] = start;
		count[x] = end - start;
		for (int i = start; i < end; i++)
		{
			double left = i > from ? i : from, right = i + 1 < to ? i + 1 : to;
			weights.push_back((float)((right - left) / stepX));
		}
	}

	std::vector<float> line((size_t)dw * 4), total((size_t)dw * 4);
	int cached = -1;
	for (int y = 0; y < dh; y++)
	{
		double from = y * stepY, to = from + stepY;
		int start = (int)floor(from), end = (int)ceil(to - 1e-9);
		if (end > sh) end = sh;
		if (end <= start) end = start + 1;
		for (size_t i = 0; i < total.size(); i++) total[i] = 0;
		for (int row = start; row < end; row++)
		{
			if (row != cached)
			{
				cached = row;
				const unsigned char *in = src + (size_t)row * stride;
				const float *weight = &weights[0];
				float *out = &line[0];
				for (int x = 0; x < dw; x++, out += 4)
				{
					const unsigned char *p = in + (size_t)first[x] * 4;
					float r = 0, g = 0, b = 0, a = 0;
					for (int i = 0; i < count[x]; i++, p += 4)
					{
						float w = *weight++;
						float alpha = p[3] * w;
						float k = premultiplied ? w : alpha;
						r += p[0] * k;
						g += p[1] * k;
						b += p[2] * k;
						a += alpha;
					}
					out[0] = r;
					out[1] = g;
					out[2] = b;
					out[3] = a;
				}
			}
			double top = row > from ? row : from, bottom = row + 1 < to ? row + 1 : to;
			float w = (float)((bottom - top) / stepY);
			for (size_t i = 0; i < total.size(); i++) total[i] += line[i] * w;
		}
		unsigned char *out = dst + (size_t)y * dw * 4;
		const float *in = &total[0];
		for (int x = 0; x < dw; x++, in += 4, out += 4)
		{
			float k = premultiplied ? 1.0f : (in[3] > 0 ? 1.0f / in[3] : 0.0f);
			for (int c = 0; c < 3; c++)
			{
				float v = in[c] * k + 0.5f;
				out[c] = v > 255 ? 255 : (unsigned char)v;
			}
			float v = in[3] + 0.5f;
			out[3] = v > 255 ? 255 : (unsigned char)v;
		}
	}
}
')
#end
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

	public static var detailOf:Null<(id:String, image:Image, width:Int, height:Int) -> Float> = null;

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

	public static function fitImage(image:Image, ?id:String, detail:Float = 1):Image
	{
		if (!enabled || image == null || image.buffer == null || image.buffer.data == null) return image;

		var sourceWidth:Int = image.width;
		var sourceHeight:Int = image.height;
		var max:Int = limitFor(sourceWidth, sourceHeight);
		var scale:Float = detail > 0 && detail < 1 ? detail : 1;
		if (max > 0) scale = Math.min(scale, Math.min(max / sourceWidth, max / sourceHeight));
		if (scale >= 1) return image;

		var width:Int = Std.int(Math.max(1, Math.round(sourceWidth * scale)));
		var height:Int = Std.int(Math.max(1, Math.round(sourceHeight * scale)));
		if (max > 0)
		{
			if (width > max) width = max;
			if (height > max) height = max;
		}
		if (width == sourceWidth && height == sourceHeight) return image;

		var result:Null<Image> = scaleImage(image, width, height);
		if (result == null) return image;

		#if cpp
		if (collectAfterFit && sourceWidth * sourceHeight * 4.0 >= 32 * 1024 * 1024) cpp.vm.Gc.run(true);
		#end

		fitted++;
		savedBytes += (sourceWidth * sourceHeight - width * height) * 4.0;
		lastFitted = (id != null ? id : "image") + ' ${sourceWidth}x${sourceHeight} -> ${width}x${height}';
		return result;
	}

	public static function scaleImage(image:Image, width:Int, height:Int):Null<Image>
	{
		if (image == null || image.buffer == null || width < 1 || height < 1 || width > image.width || height > image.height) return null;

		var buffer:ImageBuffer = image.buffer;
		var data:UInt8Array = image.data;
		if (data == null) return null;

		#if cpp
		if (buffer.bitsPerPixel == 32 && buffer.format != ARGB32)
		{
			var out:UInt8Array = new UInt8Array(width * height * 4);
			var from:haxe.io.BytesData = data.buffer.getData();
			var to:haxe.io.BytesData = out.buffer.getData();
			var start:Int = data.byteOffset + (image.offsetY * buffer.width + image.offsetX) * 4;
			var stride:Int = buffer.width * 4;
			var big:Bool = image.width * image.height >= 512 * 512;
			var input:cpp.ConstPointer<cpp.UInt8> = cast cpp.Pointer.arrayElem(from, start);
			var output:cpp.Pointer<cpp.UInt8> = cpp.Pointer.arrayElem(to, out.byteOffset);
			if (start + (image.height - 1) * stride + image.width * 4 > from.length) return null;
			if (big) cpp.vm.Gc.enterGCFreeZone();
			untyped __cpp__('openfl_texture_fit({0}, {1}, {2}, {3}, {4}, {5}, {6}, {7})', input.raw, stride, image.width, image.height, output.raw, width,
				height, buffer.premultiplied);
			if (big) cpp.vm.Gc.exitGCFreeZone();
			return withPixels(buffer, out, width, height);
		}
		#end

		var current:Image = image;
		while (current.width >= width * 2 && current.height >= height * 2)
		{
			var half:Null<Image> = halve(current);
			if (half == null) break;
			current = half;
		}
		if (current.width != width || current.height != height)
		{
			if (current == image) current = image.clone();
			current.resize(width, height);
		}
		return current;
	}

	static function withPixels(like:ImageBuffer, pixels:UInt8Array, width:Int, height:Int):Image
	{
		var buffer:ImageBuffer = new ImageBuffer(pixels, width, height, like.bitsPerPixel, like.format);
		buffer.premultiplied = like.premultiplied;
		buffer.transparent = like.transparent;
		return new Image(buffer, 0, 0, width, height);
	}

	public static function fromImage(image:Image, transparent:Bool = true, hardware:Bool = false, ?id:String, adaptive:Bool = false):BitmapData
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
		var detail:Float = 1;
		if (adaptive && detailOf != null && id != null)
		{
			detail = try detailOf(id, image, sourceWidth, sourceHeight) catch (_:Dynamic) 1;
			detail *= sourceWidth / image.width;
		}
		var result:Image = fitImage(image, id, detail);
		var bitmapData:BitmapData = BitmapData.fromImage(result, transparent, hardware);
		if (bitmapData != null && (result != image || declaredSize != null))
		{
			bitmapData.sourceWidth = sourceWidth;
			bitmapData.sourceHeight = sourceHeight;
		}
		if (bitmapData != null && transparent) bitmapData.opaqueArea = OpaqueArea.fromImage(result);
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

		return withPixels(buffer, out, newWidth, newHeight);
	}
}
