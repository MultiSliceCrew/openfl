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
		Blur, glow and drop shadow filters use evenly spaced samples and passes that grow from small to large.
		Wide blurs come out smooth instead of showing faint copies of the picture, the strength stays the same,
		and big blurs need fewer passes. Turn it off to get the old look. It changes filters whose blur or
		quality is set afterwards.
	**/
	public static var smoothBlur:Bool = true;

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

	/**
		The radius of each blur pass, in order. Each pass samples up to its radius on both sides.
	**/
	@:noCompletion private static function __blurRadii(blur:Float, quality:Int, baseScale:Float = 1):Array<Float>
	{
		var passes = __blurPassCount(blur, quality, baseScale);
		var radii:Array<Float> = [for (i in 0...passes) blur * baseScale * Math.pow(0.5, i >> 1)];
		if (!smoothBlur || passes == 0) return radii;

		// 0.4366 is the spread of one old pass of radius 1, and 0.9978 the spread of one new pass of spacing 1.
		var variance = 0.0;
		for (radius in radii)
		{
			variance += radius * radius;
		}
		return __spreadRadii(Math.sqrt(variance) * 0.4366);
	}

	/**
		Pass radii that together blur with a standard deviation of `deviation` pixels, using evenly spaced samples.
	**/
	@:noCompletion private static function __spreadRadii(deviation:Float):Array<Float>
	{
		if (!(deviation > 0)) return [];
		var spread = deviation / 0.9978;
		var count = 1;
		while (count < 12 && __lastBlurSpacing(spread, count) / Math.pow(BLUR_GROWTH, count - 1) > 1.3)
		{
			count++;
		}

		var spacing = __lastBlurSpacing(spread, count);
		return [for (i in 0...count) 3 * spacing / Math.pow(BLUR_GROWTH, count - 1 - i)];
	}

	@:noCompletion private static inline var BLUR_GROWTH:Float = 2;

	@:noCompletion private static function __lastBlurSpacing(spread:Float, count:Int):Float
	{
		var total = 0.0;
		for (i in 0...count)
		{
			total += Math.pow(BLUR_GROWTH, -2 * i);
		}
		return spread / Math.sqrt(total);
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
