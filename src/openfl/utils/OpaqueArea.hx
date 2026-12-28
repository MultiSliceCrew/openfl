package openfl.utils;

import haxe.io.Bytes;
import lime.graphics.Image;
import openfl.display3D._internal.ASTCReader;

private typedef Band =
{
	var top:Int;
	var bottom:Int;
	var left:Int;
	var right:Int;
}

/**
	The parts of an image that have something to draw. Images of a stage are often a big canvas with a lot of nothing around
	what they show, and a renderer that skips the nothing has far fewer pixels to blend.

	The parts are rows of the image from top to bottom, each with its own left and right end. They leave some room around
	what is visible, so smoothing keeps its soft edge.
**/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
#if cpp
@:cppFileCode('
#include <string.h>

static void openfl_opaque_rows(const unsigned char *data, int width, int height, int stride, int *left, int *right)
{
	const unsigned int mask = 0xff000000u;
	for (int y = 0; y < height; y++)
	{
		const unsigned char *row = data + (size_t)stride * y;
		int x = 0;
		unsigned long long pair;
		while (x + 2 <= width)
		{
			memcpy(&pair, row + x * 4, 8);
			if (pair & 0xff000000ff000000ull) break;
			x += 2;
		}
		unsigned int one;
		while (x < width)
		{
			memcpy(&one, row + x * 4, 4);
			if (one & mask) break;
			x++;
		}
		if (x >= width)
		{
			left[y] = width;
			right[y] = 0;
			continue;
		}
		left[y] = x;
		int end = width;
		while (end - 2 > x)
		{
			memcpy(&pair, row + (end - 2) * 4, 8);
			if (pair & 0xff000000ff000000ull) break;
			end -= 2;
		}
		while (end - 1 > x)
		{
			memcpy(&one, row + (end - 1) * 4, 4);
			if (one & mask) break;
			end--;
		}
		right[y] = end;
	}
}

static void openfl_opaque_blocks(const unsigned char *data, int columns, int rows, int blockWidth, int blockHeight, int width, int height, int *left, int *right)
{
	for (int row = 0; row < rows; row++)
	{
		int first = columns;
		int last = -1;
		const unsigned char *block = data + (size_t)row * columns * 16;
		for (int column = 0; column < columns; column++, block += 16)
		{
			const bool empty = block[0] == 0xfc && (block[1] & 3) == 1 && block[14] == 0 && block[15] == 0;
			if (empty) continue;
			if (column < first) first = column;
			last = column;
		}
		int start = last < 0 ? width : first * blockWidth;
		int end = last < 0 ? 0 : (last + 1) * blockWidth;
		if (end > width) end = width;
		for (int y = row * blockHeight; y < (row + 1) * blockHeight && y < height; y++)
		{
			left[y] = start;
			right[y] = end;
		}
	}
}
')
#end
class OpaqueArea
{
	/**
		Whether images are looked at when they load.
	**/
	public static var enabled:Bool = true;

	/**
		How many pixels of the image are kept around what is visible.
	**/
	public static inline var MARGIN:Int = 8;

	private static inline var MAX_PARTS:Int = 8;
	private static inline var MIN_PIXELS:Int = 40000;
	private static inline var WORTH_IT:Float = 0.94;

	/**
		The left, top, width and height of every part, as shares of the size of the image.
	**/
	public var parts(default, null):Array<Float>;

	/**
		How much of the image the parts cover, from 0 to 1.
	**/
	public var share(default, null):Float;

	@:noCompletion private function new(parts:Array<Float>, share:Float)
	{
		this.parts = parts;
		this.share = share;
	}

	/**
		Finds the parts of an image that have something to draw.
		@return `null` when almost all of it does, or when its pixels can't be read.
	**/
	public static function fromImage(image:Image):Null<OpaqueArea>
	{
		#if cpp
		if (!enabled || image == null || image.buffer == null || image.buffer.data == null) return null;
		if (!image.buffer.transparent || image.buffer.bitsPerPixel != 32 || image.width * image.height < MIN_PIXELS) return null;
		if (image.format == ARGB32) return null;

		var stride = image.buffer.stride;
		var data = image.buffer.data.buffer;
		var start = image.buffer.data.byteOffset + image.offsetY * stride + image.offsetX * 4;
		if (data == null || start < 0 || start + stride * (image.height - 1) + image.width * 4 > data.length) return null;

		var left = new Array<Int>();
		var right = new Array<Int>();
		left.resize(image.height);
		right.resize(image.height);
		untyped __cpp__("openfl_opaque_rows((const unsigned char *)&{0}->b[{1}], {2}, {3}, {4}, &{5}[0], &{6}[0])", data, start, image.width, image.height,
			stride, left, right);
		return fromRows(left, right, image.width, image.height);
		#else
		return null;
		#end
	}

	/**
		Finds the parts of an ASTC file that have something to draw. The file isn't decompressed: the blocks with nothing in
		them are all written in the same way.
	**/
	public static function fromASTC(bytes:Bytes):Null<OpaqueArea>
	{
		#if cpp
		if (!enabled || bytes == null || bytes.length <= ASTCReader.HEADER_SIZE) return null;
		if (bytes.get(0) != 0x13 || bytes.get(1) != 0xAB || bytes.get(2) != 0xA1 || bytes.get(3) != 0x5C) return null;
		var blockWidth = bytes.get(4);
		var blockHeight = bytes.get(5);
		var width = bytes.get(7) | (bytes.get(8) << 8) | (bytes.get(9) << 16);
		var height = bytes.get(10) | (bytes.get(11) << 8) | (bytes.get(12) << 16);
		if (blockWidth < 4 || blockHeight < 4 || bytes.get(6) > 1 || width * height < MIN_PIXELS) return null;
		var columns = Math.ceil(width / blockWidth);
		var rows = Math.ceil(height / blockHeight);
		if (bytes.length < ASTCReader.HEADER_SIZE + columns * rows * 16) return null;

		var left = new Array<Int>();
		var right = new Array<Int>();
		left.resize(height);
		right.resize(height);
		untyped __cpp__("openfl_opaque_blocks((const unsigned char *)&{0}->b[{1}], {2}, {3}, {4}, {5}, {6}, {7}, &{8}[0], &{9}[0])", bytes, ASTCReader.HEADER_SIZE,
			columns, rows, blockWidth, blockHeight, width, height, left, right);
		return fromRows(left, right, width, height);
		#else
		return null;
		#end
	}

	/**
		Joins the rows of an image into a few parts.
		@param left Where each row starts to be visible, or the width of the image when nothing in it is.
		@param right Where each row stops being visible.
	**/
	public static function fromRows(left:Array<Int>, right:Array<Int>, width:Int, height:Int):Null<OpaqueArea>
	{
		var tall = Std.int(Math.max(8, Math.ceil(height / 48)));
		var bands = new Array<Band>();
		var top = 0;
		while (top < height)
		{
			var bottom = Std.int(Math.min(height, top + tall));
			var start = width;
			var end = 0;
			var first = height;
			var last = -1;
			var from = Std.int(Math.max(0, top - MARGIN));
			var to = Std.int(Math.min(height, bottom + MARGIN));
			for (y in from...to)
			{
				if (right[y] <= left[y]) continue;
				if (left[y] < start) start = left[y];
				if (right[y] > end) end = right[y];
				if (y < first) first = y;
				last = y;
			}
			if (last >= 0) bands.push({
				top: Std.int(Math.max(top, first - MARGIN)),
				bottom: Std.int(Math.min(bottom, last + 1 + MARGIN)),
				left: Std.int(Math.max(0, start - MARGIN)),
				right: Std.int(Math.min(width, end + MARGIN))
			});
			top = bottom;
		}

		var whole:Float = 1.0 * width * height;
		while (bands.length > 1)
		{
			var best = -1;
			var bestCost = Math.POSITIVE_INFINITY;
			for (index in 0...bands.length - 1)
			{
				var a = bands[index];
				var b = bands[index + 1];
				var joined = (Math.max(a.right, b.right) - Math.min(a.left, b.left)) * (b.bottom - a.top);
				var cost = joined - area(a) - area(b);
				if (cost < bestCost)
				{
					bestCost = cost;
					best = index;
				}
			}
			if (bands.length <= MAX_PARTS && bestCost > whole * 0.012) break;
			var kept = bands[best];
			var other = bands[best + 1];
			kept.bottom = other.bottom;
			if (other.left < kept.left) kept.left = other.left;
			if (other.right > kept.right) kept.right = other.right;
			bands.splice(best + 1, 1);
		}

		var covered:Float = 0;
		for (band in bands) covered += area(band);
		if (covered > whole * WORTH_IT) return null;
		var parts = new Array<Float>();
		for (band in bands)
		{
			parts.push(band.left / width);
			parts.push(band.top / height);
			parts.push((band.right - band.left) / width);
			parts.push((band.bottom - band.top) / height);
		}
		return new OpaqueArea(parts, covered / whole);
	}

	private static inline function area(band:Band):Float
	{
		return 1.0 * (band.right - band.left) * (band.bottom - band.top);
	}
}
