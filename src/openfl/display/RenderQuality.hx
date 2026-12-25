package openfl.display;

import openfl.display3D.Context3DMipFilter;

/**
	Settings that trade a little GPU memory and time for a sharper picture.

	With `mipmaps` on, smoothed bitmaps get smaller copies made by the GPU and use them when they are drawn
	smaller than their real size. Big sprites shown at half size or less then stop shimmering and look as
	sharp as a resized picture. It uses about a third more memory per texture and only works with the
	OpenGL renderer. On OpenGL ES 2 it is used only for textures whose sides are powers of two, because
	those GPUs cannot make smaller copies of other sizes.

	`sharpness` and `antialiasing` work on the finished picture instead, after everything is drawn.
**/
@:access(openfl.display.BitmapData)
class RenderQuality
{
	/**
		Uses mipmaps for smoothed bitmaps. Off by default.
	**/
	public static var mipmaps:Bool = false;

	/**
		Also uses mipmaps for bitmaps that change after they are first drawn, like text or
		`BitmapData.draw` targets. Their smaller copies are made again after every change, which costs GPU
		time, so it is off by default.
	**/
	public static var mipmapsForDynamic:Bool = false;

	/**
		Redraws the detail of smoothed bitmaps that are drawn bigger than their real size, from `0` (off, the
		default) to `1`. The GPU normally blends the four nearest pixels, which looks blurry when art made for
		720p fills a 1080p or 1440p screen. This uses a Catmull-Rom curve over sixteen pixels instead, read with
		five samples and kept inside the range of those samples so outlines do not get halos. `0.75` is a good
		value.

		It only costs GPU time where a bitmap is really enlarged. Bitmaps without smoothing, such as pixel art,
		do not change. It works in every shader made from `GraphicsShader`, for the pixel a shader is drawing.
	**/
	public static var upscaling(default, set):Float = 0;

	/**
		Sharpens the finished picture, from `0` (off, the default) to `1`. Art drawn bigger than its real size,
		like a 720p game on a 1080p or 1440p screen, gets its edges back. It follows the contrast of each spot,
		so edges that are already hard do not get halos. Costs one full screen pass on the GPU.
	**/
	public static var sharpness(default, set):Float = 0;

	/**
		Smooths jagged edges in the finished picture (FXAA), such as the sides of rotated sprites. Off by
		default. Together with `sharpness` it still costs a single full screen pass.
	**/
	public static var antialiasing(default, set):Bool = false;

	/**
		Whether the finished picture goes through an extra pass with the settings above.
	**/
	public static var screenPass(get, never):Bool;

	/**
		Whether the GPU can make mipmaps for textures of any size.
	**/
	public static var anySizeMipmaps(get, never):Bool;

	@:noCompletion private static var __upscalingValue:Array<Float> = [0];
	@:noCompletion private static var __noUpscalingValue:Array<Float> = [0];
	@:noCompletion private static var __supportChecked:Bool = false;
	@:noCompletion private static var __anySize:Bool = false;
	@:noCompletion private static var __available:Bool = false;

	/**
		The mip filter to use for a bitmap drawn with or without smoothing, following the settings above.
	**/
	public static function mipFilterFor(bitmapData:BitmapData, smooth:Bool):Context3DMipFilter
	{
		if (!mipmaps || !smooth || bitmapData == null) return MIPNONE;
		__checkSupport();
		if (!__available) return MIPNONE;
		if (!mipmapsForDynamic && bitmapData.__mipmapDynamic) return MIPNONE;
		var width = bitmapData.__textureWidth;
		var height = bitmapData.__textureHeight;
		if (width <= 1 || height <= 1) return MIPNONE;
		if (!__anySize && (!__isPowerOfTwo(width) || !__isPowerOfTwo(height))) return MIPNONE;
		return MIPLINEAR;
	}

	@:noCompletion private static function set_sharpness(value:Float):Float
	{
		if (!(value > 0)) value = 0;
		if (value > 1) value = 1;
		if (value != sharpness)
		{
			sharpness = value;
			__invalidate();
		}
		return value;
	}

	@:noCompletion private static function set_upscaling(value:Float):Float
	{
		if (!(value > 0)) value = 0;
		if (value > 1) value = 1;
		if (value != upscaling)
		{
			upscaling = value;
			__upscalingValue[0] = value;
			__invalidate();
		}
		return value;
	}

	@:noCompletion private static function set_antialiasing(value:Bool):Bool
	{
		if (value != antialiasing)
		{
			antialiasing = value;
			__invalidate();
		}
		return value;
	}

	@:noCompletion private static function get_screenPass():Bool
	{
		return sharpness > 0 || antialiasing;
	}

	@:noCompletion private static function __invalidate():Void
	{
		var stage = Lib.current != null ? Lib.current.stage : null;
		if (stage != null) stage.invalidate();
	}

	@:noCompletion private static inline function __isPowerOfTwo(value:Int):Bool
	{
		return value > 0 && (value & (value - 1)) == 0;
	}

	@:noCompletion private static function get_anySizeMipmaps():Bool
	{
		__checkSupport();
		return __anySize;
	}

	@:noCompletion private static function __checkSupport():Void
	{
		if (__supportChecked) return;
		#if (lime && !flash)
		var stage = Lib.current != null ? Lib.current.stage : null;
		var context = stage != null ? stage.context3D : null;
		if (context == null) return;
		__supportChecked = true;
		if (!context.isOpenGL) return;
		__available = true;
		var version:String = "";
		try
		{
			var gl = context.gl;
			version = Std.string(gl.getParameter(gl.VERSION));
		}
		catch (e:Dynamic) {}
		var es = version.indexOf("OpenGL ES") >= 0 || version.indexOf("WebGL") >= 0;
		if (!es)
		{
			__anySize = true;
		}
		else
		{
			var match = ~/(OpenGL ES|WebGL) (\d+)/;
			__anySize = match.match(version) && Std.parseInt(match.matched(2)) >= (version.indexOf("WebGL") >= 0 ? 2 : 3);
		}
		#else
		__supportChecked = true;
		#end
	}
}
