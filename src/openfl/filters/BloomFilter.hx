package openfl.filters;

#if !flash
import openfl.display.BitmapData;
import openfl.display.DisplayObjectRenderer;
import openfl.display.Shader;
import openfl.geom.Point;
import openfl.geom.Rectangle;

/**
	Makes the bright parts of a picture shine onto what is around them, like lights and neon.
	The light is a wide smooth blur made in a few passes, so big sizes stay cheap.
**/
@:access(openfl.filters.BitmapFilter)
@:final class BloomFilter extends BitmapFilter
{
	@:noCompletion private static var __brightShader:BloomBrightShader = new BloomBrightShader();
	@:noCompletion private static var __blurShader:BloomBlurShader = new BloomBlurShader();
	@:noCompletion private static var __combineShader:BloomCombineShader = new BloomCombineShader();

	/**
		How bright a pixel must be to shine, from `0` (everything) to `1` (only white).
	**/
	public var threshold(get, set):Float;

	/**
		How strong the light is. `1` adds the blurred light as it is.
	**/
	public var intensity(get, set):Float;

	/**
		How far the light spreads, in pixels.
	**/
	public var size(get, set):Float;

	@:noCompletion private var __threshold:Float;
	@:noCompletion private var __intensity:Float;
	@:noCompletion private var __size:Float;
	@:noCompletion private var __radii:Array<Float>;

	public function new(threshold:Float = 0.6, intensity:Float = 1, size:Float = 24)
	{
		super();

		__threshold = threshold;
		__intensity = intensity;
		__needSecondBitmapData = true;
		__preserveObject = true;
		__renderDirty = true;
		__size = -1;
		this.size = size;
	}

	public override function clone():BitmapFilter
	{
		return new BloomFilter(__threshold, __intensity, __size);
	}

	@:noCompletion private override function __applyFilter(bitmapData:BitmapData, sourceBitmapData:BitmapData, sourceRect:Rectangle, destPoint:Point):BitmapData
	{
		return sourceBitmapData;
	}

	@:noCompletion private override function __initShader(renderer:DisplayObjectRenderer, pass:Int, sourceBitmapData:BitmapData):Shader
	{
		#if !macro
		if (pass == 0)
		{
			__brightShader.uThreshold.value[0] = __threshold;
			return __brightShader;
		}

		var blurPass = pass - 1;
		if (blurPass < __radii.length * 2)
		{
			var horizontal = blurPass < __radii.length;
			var radius = __radii[blurPass % __radii.length];
			__blurShader.uRadius.value[0] = horizontal ? radius : 0;
			__blurShader.uRadius.value[1] = horizontal ? 0 : radius;
			return __blurShader;
		}

		__combineShader.sourceBitmap.input = sourceBitmapData;
		__combineShader.uIntensity.value[0] = __intensity;
		#end

		return __combineShader;
	}

	@:noCompletion private function get_threshold():Float
	{
		return __threshold;
	}

	@:noCompletion private function set_threshold(value:Float):Float
	{
		if (value != __threshold) __renderDirty = true;
		return __threshold = value;
	}

	@:noCompletion private function get_intensity():Float
	{
		return __intensity;
	}

	@:noCompletion private function set_intensity(value:Float):Float
	{
		if (value != __intensity) __renderDirty = true;
		return __intensity = value;
	}

	@:noCompletion private function get_size():Float
	{
		return __size;
	}

	@:noCompletion private function set_size(value:Float):Float
	{
		if (!(value > 0)) value = 0;
		if (value == __size) return value;

		__size = value;
		__renderDirty = true;
		__radii = BitmapFilter.__spreadRadii(value / 2.5);
		__numShaderPasses = 2 + __radii.length * 2;

		var reach = Math.ceil(value) + 1;
		__leftExtension = reach;
		__rightExtension = reach;
		__topExtension = reach;
		__bottomExtension = reach;
		return value;
	}
}

private class BloomBrightShader extends BitmapFilterShader
{
	@:glFragmentSource("#pragma header

		uniform float uThreshold;

		void main(void)
		{
			vec4 color = texture2D(openfl_Texture, openfl_TextureCoordv);
			float light = max(color.r, max(color.g, color.b));
			float keep = smoothstep(uThreshold - 0.1, uThreshold + 0.1, light);
			gl_FragColor = color * keep;
		}
	")
	public function new()
	{
		super();
		#if !macro
		uThreshold.value = [0];
		#end
	}
}

private class BloomBlurShader extends BitmapFilterShader
{
	@:glFragmentSource("#pragma header

		uniform vec2 uRadius;

		void main(void)
		{
			vec2 reach = uRadius / openfl_TextureSize;
			vec2 uv = openfl_TextureCoordv;
			vec4 sum = texture2D(openfl_Texture, uv) * 0.39906;
			sum += (texture2D(openfl_Texture, uv - reach / 3.0) + texture2D(openfl_Texture, uv + reach / 3.0)) * 0.24204;
			sum += (texture2D(openfl_Texture, uv - reach * 2.0 / 3.0) + texture2D(openfl_Texture, uv + reach * 2.0 / 3.0)) * 0.054;
			sum += (texture2D(openfl_Texture, uv - reach) + texture2D(openfl_Texture, uv + reach)) * 0.00443;
			gl_FragColor = sum;
		}
	")
	public function new()
	{
		super();
		#if !macro
		uRadius.value = [0, 0];
		#end
	}
}

private class BloomCombineShader extends BitmapFilterShader
{
	@:glFragmentSource("#pragma header

		uniform sampler2D sourceBitmap;
		uniform float uIntensity;

		void main(void)
		{
			vec4 color = texture2D(sourceBitmap, openfl_TextureCoordv);
			vec4 light = clamp(texture2D(openfl_Texture, openfl_TextureCoordv) * uIntensity, 0.0, 1.0);
			gl_FragColor = clamp(vec4(color.rgb + light.rgb, color.a + light.a * (1.0 - color.a)), 0.0, 1.0);
		}
	")
	public function new()
	{
		super();
		#if !macro
		uIntensity.value = [1];
		#end
	}
}
#end
