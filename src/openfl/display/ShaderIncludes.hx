package openfl.display;

/**
	Shared pieces of GLSL that any shader can pull in with `#pragma include "name"`.
	The line is replaced by the registered code when the shader source is set, so it works
	for shaders written in Haxe metadata and for shaders loaded from files at runtime.

	```haxe
	ShaderIncludes.register("myGame/wave", "float wave(float x) { return sin(x * 6.2831); }");
	```
	```glsl
	#pragma header
	#pragma include "openfl/color"
	void main() {
		vec4 color = flixel_texture2D(bitmap, openfl_TextureCoordv);
		gl_FragColor = vec4(hsv2rgb(rgb2hsv(color.rgb) + vec3(0.1, 0.0, 0.0)), color.a);
	}
	```

	Built in: `openfl/color` (luminance, rgb2hsv, hsv2rgb, saturate3),
	`openfl/noise` (hash12, valueNoise, fbm), `openfl/blend` (blendOverlay, blendScreen,
	blendSoftLight, blendMultiply, blendAdd), `openfl/sdf` (sdCircle, sdBox, sdRoundBox, sdfFill).
	Each piece is only added once per shader, even when included twice.
**/
class ShaderIncludes
{
	/**
		Sources whose includes could not be found, one line each, newest last.
	**/
	public static var missing(default, null):Array<String> = [];

	@:noCompletion private static var __snippets:Map<String, String> = null;

	/**
		Adds or replaces a named piece of GLSL. It may include other pieces.
	**/
	public static function register(name:String, code:String):Void
	{
		__init();
		__snippets.set(name, code);
	}

	public static function unregister(name:String):Void
	{
		__init();
		__snippets.remove(name);
	}

	public static function exists(name:String):Bool
	{
		__init();
		return __snippets.exists(name);
	}

	public static function get(name:String):Null<String>
	{
		__init();
		return __snippets.get(name);
	}

	/**
		Every registered name.
	**/
	public static function names():Array<String>
	{
		__init();
		var result = [for (name in __snippets.keys()) name];
		result.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
		return result;
	}

	/**
		Replaces every `#pragma include` line in `source`. Unknown names are left as a comment
		and recorded in `missing`.
	**/
	public static function expand(source:String):String
	{
		if (source == null || source.indexOf("include") < 0) return source;
		__init();
		return __expand(source, [], 0);
	}

	@:noCompletion private static function __expand(source:String, done:Array<String>, depth:Int):String
	{
		if (depth > 16) return source;

		var pattern = ~/^[ \t]*#pragma[ \t]+include[ \t]*[("<]?[ \t]*"?([A-Za-z0-9_\/\.\-]+)"?[ \t]*[)">]?[ \t]*$/m;
		var result = new StringBuf();
		var rest = source;

		while (pattern.match(rest))
		{
			var name = pattern.matched(1);
			result.add(pattern.matchedLeft());

			if (done.indexOf(name) >= 0)
			{
				result.add("// included " + name);
			}
			else if (__snippets.exists(name))
			{
				done.push(name);
				result.add(__expand(__snippets.get(name), done, depth + 1));
			}
			else
			{
				var line = "Shader include not found: " + name;
				if (missing.indexOf(line) < 0)
				{
					missing.push(line);
					if (missing.length > 50) missing.shift();
				}
				result.add("// missing include " + name);
			}

			rest = pattern.matchedRight();
		}

		result.add(rest);
		return result.toString();
	}

	@:noCompletion private static function __init():Void
	{
		if (__snippets != null) return;
		__snippets = new Map();

		__snippets.set("openfl/color", "
float luminance(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }
vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}
vec3 hsv2rgb(vec3 c) {
	vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
	vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
	return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}
vec3 saturate3(vec3 c, float amount) { return mix(vec3(luminance(c)), c, amount); }
");

		__snippets.set("openfl/noise", "
float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float valueNoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) {
	float sum = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 5; i++) {
		sum += amp * valueNoise(p);
		p *= 2.0;
		amp *= 0.5;
	}
	return sum;
}
");

		__snippets.set("openfl/blend", "
vec3 blendMultiply(vec3 base, vec3 top) { return base * top; }
vec3 blendScreen(vec3 base, vec3 top) { return 1.0 - (1.0 - base) * (1.0 - top); }
vec3 blendAdd(vec3 base, vec3 top) { return min(base + top, vec3(1.0)); }
vec3 blendOverlay(vec3 base, vec3 top) {
	return mix(2.0 * base * top, 1.0 - 2.0 * (1.0 - base) * (1.0 - top), step(0.5, base));
}
vec3 blendSoftLight(vec3 base, vec3 top) {
	return mix(2.0 * base * top + base * base * (1.0 - 2.0 * top), sqrt(base) * (2.0 * top - 1.0) + 2.0 * base * (1.0 - top), step(0.5, top));
}
");

		__snippets.set("openfl/sdf", "
float sdCircle(vec2 p, float r) { return length(p) - r; }
float sdBox(vec2 p, vec2 b) {
	vec2 d = abs(p) - b;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}
float sdRoundBox(vec2 p, vec2 b, float r) { return sdBox(p, b - vec2(r)) - r; }
float sdfFill(float d, float softness) { return 1.0 - smoothstep(-softness, softness, d); }
");
	}
}
