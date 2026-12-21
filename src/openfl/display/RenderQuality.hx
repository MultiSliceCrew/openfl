package openfl.display;

import openfl.display3D.Context3DMipFilter;

/**
	Settings that trade a little GPU memory and time for a sharper picture.

	With `mipmaps` on, smoothed bitmaps get smaller copies made by the GPU and use them when they are drawn
	smaller than their real size. Big sprites shown at half size or less then stop shimmering and look as
	sharp as a resized picture. It uses about a third more memory per texture and only works with the
	OpenGL renderer. On OpenGL ES 2 it is used only for textures whose sides are powers of two, because
	those GPUs cannot make smaller copies of other sizes.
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
		Whether the GPU can make mipmaps for textures of any size.
	**/
	public static var anySizeMipmaps(get, never):Bool;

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
