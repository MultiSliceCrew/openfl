package openfl.display._internal;

import openfl.display.BitmapData;
import openfl.display.Context3DRenderer;
import openfl.display.RenderQuality;
import openfl.display.Shader;
import openfl.filters.BitmapFilterShader;

/**
	Draws the finished picture again with the sharpening and antialiasing of `RenderQuality`.
**/
@:access(openfl.display.BitmapData)
@:access(openfl.display.Context3DRenderer)
@:access(openfl.display.Shader)
@:access(openfl.display3D.Context3D)
@:noCompletion
class Context3DScreenPass
{
	private static var shader:ScreenPassShader;
	private static var copy:BitmapData;
	private static var copyContext:Dynamic;
	private static var matrix:Array<Float> = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, -1, -1, 0, 1];

	public static function render(renderer:Context3DRenderer):Void
	{
		#if !macro
		var context = renderer.__context3D;
		if (!context.isOpenGL || context.__state.renderToTexture != null) return;

		var scale = (renderer.__stage != null && !context.__backBufferWantsBestResolution) ? renderer.__stage.window.scale : 1.0;
		var width = Std.int(context.backBufferWidth * scale);
		var height = Std.int(context.backBufferHeight * scale);
		if (width <= 0 || height <= 0) return;

		if (copyContext != context)
		{
			copy = null;
			shader = null;
			copyContext = context;
		}

		copy = renderer.__resizeBlendBitmap(copy, width, height);
		context.__flush();
		if (!context.__copyBackBuffer(copy.getTexture(context), width, height)) return;

		if (shader == null) shader = new ScreenPassShader();
		shader.uTexel.value[0] = 1 / width;
		shader.uTexel.value[1] = 1 / height;
		shader.uAmount.value[0] = RenderQuality.sharpness;
		shader.uAmount.value[1] = RenderQuality.antialiasing ? 1 : 0;

		// The copy starts at the bottom, like the back buffer, so this matrix does not turn it over.
		matrix[0] = 2 / width;
		matrix[5] = 2 / height;

		context.setScissorRectangle(null);
		context.setStencilActions();
		context.setDepthTest(false, ALWAYS);
		context.setCulling(NONE);
		context.setBlendFactors(ONE, ZERO);
		renderer.__blendMode = null;
		renderer.__shaderBlendMode = null;

		renderer.setShader(renderer.__initShader(shader));
		renderer.applyBitmapData(copy, true);
		renderer.applyMatrix(matrix);
		renderer.updateShader();

		var vertexBuffer = copy.getVertexBuffer(context);
		if (shader.__position != null) context.setVertexBufferAt(shader.__position.index, vertexBuffer, 0, FLOAT_3);
		if (shader.__textureCoord != null) context.setVertexBufferAt(shader.__textureCoord.index, vertexBuffer, 3, FLOAT_2);
		context.drawTriangles(copy.getIndexBuffer(context));

		renderer.__clearShader();
		#end
	}
}

private class ScreenPassShader extends BitmapFilterShader
{
	@:glFragmentSource("#pragma header

		uniform vec2 uTexel;
		uniform vec2 uAmount;

		float lumaOf(vec3 color)
		{
			return dot(color, vec3(0.299, 0.587, 0.114));
		}

		void main(void)
		{
			vec2 uv = openfl_TextureCoordv;
			vec3 center = texture2D(openfl_Texture, uv).rgb;
			vec3 up = texture2D(openfl_Texture, uv + vec2(0.0, uTexel.y)).rgb;
			vec3 down = texture2D(openfl_Texture, uv - vec2(0.0, uTexel.y)).rgb;
			vec3 left = texture2D(openfl_Texture, uv - vec2(uTexel.x, 0.0)).rgb;
			vec3 right = texture2D(openfl_Texture, uv + vec2(uTexel.x, 0.0)).rgb;

			vec3 low = min(center, min(min(up, down), min(left, right)));
			vec3 high = max(center, max(max(up, down), max(left, right)));
			vec3 color = center;

			if (uAmount.x > 0.0)
			{
				vec3 room = clamp(min(low, 1.0 - high) / max(high, vec3(0.0001)), 0.0, 1.0);
				vec3 weight = -sqrt(room) * mix(0.0625, 0.2, uAmount.x);
				color = clamp((center + (up + down + left + right) * weight) / (1.0 + 4.0 * weight), 0.0, 1.0);
			}

			if (uAmount.y > 0.0)
			{
				float lumaLow = lumaOf(low);
				float lumaHigh = lumaOf(high);

				if (lumaHigh - lumaLow > max(0.0625, lumaHigh * 0.125))
				{
					float northWest = lumaOf(texture2D(openfl_Texture, uv + vec2(-uTexel.x, uTexel.y)).rgb);
					float northEast = lumaOf(texture2D(openfl_Texture, uv + uTexel).rgb);
					float southWest = lumaOf(texture2D(openfl_Texture, uv - uTexel).rgb);
					float southEast = lumaOf(texture2D(openfl_Texture, uv + vec2(uTexel.x, -uTexel.y)).rgb);

					vec2 along = vec2((northWest + northEast) - (southWest + southEast), (northWest + southWest) - (northEast + southEast));
					float reduce = max((northWest + northEast + southWest + southEast) * 0.03125, 0.0078125);
					along = clamp(along / (min(abs(along.x), abs(along.y)) + reduce), -8.0, 8.0) * uTexel;

					vec3 closeMix = 0.5 * (texture2D(openfl_Texture, uv - along / 6.0).rgb + texture2D(openfl_Texture, uv + along / 6.0).rgb);
					vec3 wideMix = closeMix * 0.5
						+ 0.25 * (texture2D(openfl_Texture, uv - along * 0.5).rgb + texture2D(openfl_Texture, uv + along * 0.5).rgb);
					float lumaWide = lumaOf(wideMix);

					lumaLow = min(lumaLow, min(min(northWest, northEast), min(southWest, southEast)));
					lumaHigh = max(lumaHigh, max(max(northWest, northEast), max(southWest, southEast)));
					color = (lumaWide < lumaLow || lumaWide > lumaHigh) ? closeMix : wideMix;
				}
			}

			gl_FragColor = vec4(color, 1.0);
		}
	")
	public function new()
	{
		super();
		#if !macro
		uTexel.value = [0, 0];
		uAmount.value = [0, 0];
		#end
	}
}
