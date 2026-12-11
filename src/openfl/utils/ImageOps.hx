package openfl.utils;

import haxe.ds.Vector as HxVector;
import openfl.Vector;
import openfl.display.BitmapData;
import openfl.geom.Point;
import openfl.geom.Rectangle;

class ImageOps
{
	public static function toPixels(bitmap:BitmapData, ?rect:Rectangle):HxVector<Int>
	{
		final area = rect ?? bitmap.rect;
		final src:Vector<UInt> = bitmap.getVector(area);
		final out = new HxVector<Int>(src.length);
		for (i in 0...src.length) out[i] = cast src[i];
		return out;
	}

	public static function fromPixels(pixels:HxVector<Int>, width:Int, height:Int):BitmapData
	{
		final bitmap = new BitmapData(width < 1 ? 1 : width, height < 1 ? 1 : height, true, 0);
		if (width < 1 || height < 1) return bitmap;
		final data = new Vector<UInt>(pixels.length, true);
		for (i in 0...pixels.length) data[i] = cast pixels[i];
		bitmap.setVector(bitmap.rect, data);
		return bitmap;
	}

	public static function trimBounds(bitmap:BitmapData, threshold:Int = 0):Rectangle
	{
		final b = PixelOps.trimBounds(toPixels(bitmap), bitmap.width, bitmap.height, threshold);
		return new Rectangle(b.x, b.y, b.width, b.height);
	}

	public static function trim(bitmap:BitmapData, threshold:Int = 0, ?offset:Point):BitmapData
	{
		final bounds = trimBounds(bitmap, threshold);
		if (offset != null) offset.setTo(bounds.x, bounds.y);
		if (bounds.width <= 0 || bounds.height <= 0) return new BitmapData(1, 1, true, 0);
		final out = new BitmapData(Std.int(bounds.width), Std.int(bounds.height), true, 0);
		out.copyPixels(bitmap, bounds, new Point());
		return out;
	}

	public static function blur(bitmap:BitmapData, radius:Int, passes:Int = 2):BitmapData
	{
		return fromPixels(PixelOps.boxBlur(toPixels(bitmap), bitmap.width, bitmap.height, radius, passes), bitmap.width, bitmap.height);
	}

	public static function outline(bitmap:BitmapData, thickness:Int, color:UInt = 0xFF000000, expand:Bool = true):BitmapData
	{
		final source = expand ? pad(bitmap, thickness) : bitmap;
		final result = fromPixels(PixelOps.outline(toPixels(source), source.width, source.height, thickness, cast color), source.width, source.height);
		if (source != bitmap) source.dispose();
		return result;
	}

	public static function dropShadow(bitmap:BitmapData, dx:Int = 4, dy:Int = 4, blur:Int = 4, color:UInt = 0xFF000000, alpha:Float = 0.5, ?offset:Point):BitmapData
	{
		final result = PixelOps.shadow(toPixels(bitmap), bitmap.width, bitmap.height, dx, dy, blur, cast color, alpha);
		if (offset != null) offset.setTo(result.offsetX, result.offsetY);
		return fromPixels(result.pixels, result.width, result.height);
	}

	public static function grayscale(bitmap:BitmapData, amount:Float = 1):BitmapData
	{
		return fromPixels(PixelOps.grayscale(toPixels(bitmap), amount), bitmap.width, bitmap.height);
	}

	public static function tint(bitmap:BitmapData, color:UInt, amount:Float = 1):BitmapData
	{
		return fromPixels(PixelOps.tint(toPixels(bitmap), cast color, amount), bitmap.width, bitmap.height);
	}

	public static function invert(bitmap:BitmapData):BitmapData
	{
		return fromPixels(PixelOps.invert(toPixels(bitmap)), bitmap.width, bitmap.height);
	}

	public static function adjust(bitmap:BitmapData, brightness:Float = 0, contrast:Float = 0, saturation:Float = 0):BitmapData
	{
		return fromPixels(PixelOps.adjust(toPixels(bitmap), brightness, contrast, saturation), bitmap.width, bitmap.height);
	}

	public static function resize(bitmap:BitmapData, width:Int, height:Int):BitmapData
	{
		return fromPixels(PixelOps.resize(toPixels(bitmap), bitmap.width, bitmap.height, width, height), width, height);
	}

	public static function nineSlice(bitmap:BitmapData, grid:Rectangle, width:Int, height:Int):BitmapData
	{
		final left = Std.int(grid.x);
		final top = Std.int(grid.y);
		final right = Std.int(bitmap.width - grid.right);
		final bottom = Std.int(bitmap.height - grid.bottom);
		return fromPixels(PixelOps.nineSlice(toPixels(bitmap), bitmap.width, bitmap.height, left, top, right, bottom, width, height), width, height);
	}

	public static function pad(bitmap:BitmapData, amount:Int):BitmapData
	{
		final out = new BitmapData(bitmap.width + amount * 2, bitmap.height + amount * 2, true, 0);
		out.copyPixels(bitmap, bitmap.rect, new Point(amount, amount));
		return out;
	}
}
