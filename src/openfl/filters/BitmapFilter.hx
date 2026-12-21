package openfl.filters;

import openfl.display.BitmapData;
import openfl.display.BlendMode;
import openfl.display.DisplayObjectRenderer;
import openfl.display.Shader;
import openfl.geom.Point;
import openfl.geom.Rectangle;

/**
	The BitmapFilter class is the base class for all image filter effects.

	The BevelFilter, BlurFilter, ColorMatrixFilter, ConvolutionFilter,
	DisplacementMapFilter, DropShadowFilter, GlowFilter, GradientBevelFilter,
	and GradientGlowFilter classes all extend the BitmapFilter class. You can
	apply these filter effects to any display object.

	You can neither directly instantiate nor extend BitmapFilter.
**/
class BitmapFilter
{
	/**
		Blur, glow and drop shadow filters halve their radius every two passes. When this is on,
		passes whose radius would be under half a pixel are skipped, since they no longer change
		the picture. Large blurs get much cheaper and look the same.
	**/
	public static var skipTinyBlurPasses:Bool = true;

	/**
		How many shader passes the filters of the last frame needed in total.
	**/
	public static var lastFramePasses(default, null):Int = 0;

	@:noCompletion private static var __framePasses:Int = 0;
	@:noCompletion private static var __passFrame:Int = -1;

	@:noCompletion private var __bottomExtension:Int;
	@:noCompletion private var __leftExtension:Int;
	@:noCompletion private var __needSecondBitmapData:Bool;
	@:noCompletion private var __numShaderPasses:Int;
	@:noCompletion private var __preserveObject:Bool;
	@:noCompletion private var __renderDirty:Bool;
	@:noCompletion private var __rightExtension:Int;
	@:noCompletion private var __shaderBlendMode:BlendMode;
	@:noCompletion private var __smooth:Bool;
	@:noCompletion private var __topExtension:Int;

	public function new()
	{
		__bottomExtension = 0;
		__leftExtension = 0;
		__needSecondBitmapData = true;
		__numShaderPasses = 0;
		__preserveObject = false;
		__rightExtension = 0;
		__shaderBlendMode = NORMAL;
		__topExtension = 0;
		__smooth = true;
	}

	/**
		Returns a BitmapFilter object that is an exact copy of the original
		BitmapFilter object.

		@return A BitmapFilter object.
	**/
	public function clone():BitmapFilter
	{
		return new BitmapFilter();
	}

	@:noCompletion private static function __blurPassCount(blur:Float, quality:Int, baseScale:Float = 1):Int
	{
		if (blur <= 0) return 0;

		var passes = Math.round(blur * (quality / 4)) + 1;

		if (skipTinyBlurPasses)
		{
			var radius = blur * baseScale;
			var useful = radius < 0.5 ? 1 : 2 * Math.floor(Math.log(radius * 2) / Math.log(2)) + 2;
			if (useful < 1) useful = 1;
			if (passes > useful) passes = useful;
		}

		return passes;
	}

	@:noCompletion private static function __countPasses(frame:Int, passes:Int):Void
	{
		if (frame != __passFrame)
		{
			if (__passFrame >= 0) lastFramePasses = __framePasses;
			__framePasses = 0;
			__passFrame = frame;
		}

		__framePasses += passes;
	}

	@:noCompletion private function __applyFilter(bitmapData:BitmapData, sourceBitmapData:BitmapData, sourceRect:Rectangle, destPoint:Point):BitmapData
	{
		return sourceBitmapData;
	}

	@:noCompletion private function __initShader(renderer:DisplayObjectRenderer, pass:Int, sourceBitmapData:BitmapData):Shader
	{
		// return renderer.__defaultShader;
		return null;
	}
}
