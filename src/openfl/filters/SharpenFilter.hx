package openfl.filters;

#if !flash
import openfl.display.BitmapData;
import openfl.display.DisplayObjectRenderer;
import openfl.display.Shader;
import openfl.geom.Point;
import openfl.geom.Rectangle;

/**
	Brings back the edges of a soft or enlarged picture. It follows the contrast around each pixel, so edges that are
	already hard do not get bright or dark lines next to them. To sharpen the whole screen, use
	`RenderQuality.sharpness` instead, which is cheaper.
**/
@:final class SharpenFilter extends BitmapFilter
{
	@:noCompletion private static var __sharpenShader:SharpenShader = new SharpenShader();

	/**
		How much to sharpen, from `0` to `1`.
	**/
	public var amount(get, set):Float;

	@:noCompletion private var __amount:Float;

	public function new(amount:Float = 0.5)
	{
		super();

		__amount = amount;
		__needSecondBitmapData = true;
		__preserveObject = false;
		__renderDirty = true;
		__numShaderPasses = 1;
	}

	public override function clone():BitmapFilter
	{
		return new SharpenFilter(__amount);
	}

	@:noCompletion private override function __applyFilter(bitmapData:BitmapData, sourceBitmapData:BitmapData, sourceRect:Rectangle, destPoint:Point):BitmapData
	{
		return sourceBitmapData;
	}

	@:noCompletion private override function __initShader(renderer:DisplayObjectRenderer, pass:Int, sourceBitmapData:BitmapData):Shader
	{
		#if !macro
		__sharpenShader.uAmount.value[0] = __amount;
		#end

		return __sharpenShader;
	}

	@:noCompletion private function get_amount():Float
	{
		return __amount;
	}

	@:noCompletion private function set_amount(value:Float):Float
	{
		if (!(value > 0)) value = 0;
		if (value > 1) value = 1;
		if (value != __amount) __renderDirty = true;
		return __amount = value;
	}
}

private class SharpenShader extends BitmapFilterShader
{
	@:glFragmentSource("#pragma header

		uniform float uAmount;

		void main(void)
		{
			vec2 texel = 1.0 / openfl_TextureSize;
			vec2 uv = openfl_TextureCoordv;
			vec4 center = texture2D(openfl_Texture, uv);
			vec4 up = texture2D(openfl_Texture, uv - vec2(0.0, texel.y));
			vec4 down = texture2D(openfl_Texture, uv + vec2(0.0, texel.y));
			vec4 left = texture2D(openfl_Texture, uv - vec2(texel.x, 0.0));
			vec4 right = texture2D(openfl_Texture, uv + vec2(texel.x, 0.0));

			vec4 low = min(center, min(min(up, down), min(left, right)));
			vec4 high = max(center, max(max(up, down), max(left, right)));
			vec4 room = clamp(min(low, 1.0 - high) / max(high, vec4(0.0001)), 0.0, 1.0);
			vec4 weight = -sqrt(room) * 0.2 * uAmount;
			vec4 color = clamp((center + (up + down + left + right) * weight) / (1.0 + 4.0 * weight), 0.0, 1.0);

			gl_FragColor = vec4(min(color.rgb, vec3(color.a)), color.a);
		}
	")
	public function new()
	{
		super();
		#if !macro
		uAmount.value = [0];
		#end
	}
}
#end
