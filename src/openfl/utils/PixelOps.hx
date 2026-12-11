package openfl.utils;

import haxe.ds.Vector;

class PixelOps
{
	public static inline function a(c:Int):Int return (c >>> 24) & 0xFF;

	public static inline function r(c:Int):Int return (c >> 16) & 0xFF;

	public static inline function g(c:Int):Int return (c >> 8) & 0xFF;

	public static inline function b(c:Int):Int return c & 0xFF;

	public static inline function argb(a:Int, r:Int, g:Int, b:Int):Int
	{
		return (clamp(a) << 24) | (clamp(r) << 16) | (clamp(g) << 8) | clamp(b);
	}

	public static inline function clamp(v:Int):Int
	{
		return v < 0 ? 0 : (v > 255 ? 255 : v);
	}

	public static function trimBounds(pixels:Vector<Int>, width:Int, height:Int, threshold:Int = 0):{x:Int, y:Int, width:Int, height:Int}
	{
		var minX = width, minY = height, maxX = -1, maxY = -1;
		for (y in 0...height)
		{
			final row = y * width;
			for (x in 0...width)
			{
				if (a(pixels[row + x]) > threshold)
				{
					if (x < minX) minX = x;
					if (x > maxX) maxX = x;
					if (y < minY) minY = y;
					if (y > maxY) maxY = y;
				}
			}
		}
		if (maxX < 0) return {x: 0, y: 0, width: 0, height: 0};
		return {x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1};
	}

	public static function crop(pixels:Vector<Int>, width:Int, x:Int, y:Int, w:Int, h:Int):Vector<Int>
	{
		final out = new Vector<Int>(w * h);
		for (yy in 0...h)
			for (xx in 0...w)
				out[yy * w + xx] = pixels[(y + yy) * width + x + xx];
		return out;
	}

	public static function boxBlur(pixels:Vector<Int>, width:Int, height:Int, radius:Int, passes:Int = 2):Vector<Int>
	{
		if (radius < 1 || width <= 0 || height <= 0) return copy(pixels);
		var src = premultiply(pixels);
		var tmp = new Vector<Int>(pixels.length);
		for (_ in 0...passes)
		{
			blurLine(src, tmp, width, height, radius, true);
			blurLine(tmp, src, width, height, radius, false);
		}
		return unpremultiply(src);
	}

	static function blurLine(src:Vector<Int>, dst:Vector<Int>, width:Int, height:Int, radius:Int, horizontal:Bool):Void
	{
		final lines = horizontal ? height : width;
		final count = horizontal ? width : height;
		final stride = horizontal ? 1 : width;
		final size = radius * 2 + 1;
		for (line in 0...lines)
		{
			final start = horizontal ? line * width : line;
			var sa = 0, sr = 0, sg = 0, sb = 0;
			for (i in -radius...radius + 1)
			{
				final c = src[start + clampIndex(i, count) * stride];
				sa += a(c); sr += r(c); sg += g(c); sb += b(c);
			}
			for (i in 0...count)
			{
				dst[start + i * stride] = argb(Std.int(sa / size), Std.int(sr / size), Std.int(sg / size), Std.int(sb / size));
				final out = src[start + clampIndex(i - radius, count) * stride];
				final inn = src[start + clampIndex(i + radius + 1, count) * stride];
				sa += a(inn) - a(out);
				sr += r(inn) - r(out);
				sg += g(inn) - g(out);
				sb += b(inn) - b(out);
			}
		}
	}

	static inline function clampIndex(i:Int, count:Int):Int
	{
		return i < 0 ? 0 : (i >= count ? count - 1 : i);
	}

	public static function premultiply(pixels:Vector<Int>):Vector<Int>
	{
		final out = new Vector<Int>(pixels.length);
		for (i in 0...pixels.length)
		{
			final c = pixels[i];
			final al = a(c);
			out[i] = al == 255 ? c : argb(al, Std.int(r(c) * al / 255), Std.int(g(c) * al / 255), Std.int(b(c) * al / 255));
		}
		return out;
	}

	public static function unpremultiply(pixels:Vector<Int>):Vector<Int>
	{
		final out = new Vector<Int>(pixels.length);
		for (i in 0...pixels.length)
		{
			final c = pixels[i];
			final al = a(c);
			out[i] = al == 255 || al == 0 ? (al == 0 ? 0 : c) : argb(al, Math.round(r(c) * 255 / al), Math.round(g(c) * 255 / al), Math.round(b(c) * 255 / al));
		}
		return out;
	}

	public static function dilateAlpha(pixels:Vector<Int>, width:Int, height:Int, radius:Int):Vector<Int>
	{
		final out = new Vector<Int>(pixels.length);
		final row = new Vector<Int>(pixels.length);
		for (y in 0...height)
			for (x in 0...width)
			{
				var m = 0;
				for (dx in -radius...radius + 1)
				{
					final xx = x + dx;
					if (xx < 0 || xx >= width) continue;
					final v = a(pixels[y * width + xx]);
					if (v > m) m = v;
				}
				row[y * width + x] = m;
			}
		for (y in 0...height)
			for (x in 0...width)
			{
				var m = 0;
				for (dy in -radius...radius + 1)
				{
					final yy = y + dy;
					if (yy < 0 || yy >= height) continue;
					final v = row[yy * width + x];
					if (v > m) m = v;
				}
				out[y * width + x] = m;
			}
		return out;
	}

	public static function outline(pixels:Vector<Int>, width:Int, height:Int, thickness:Int, color:Int):Vector<Int>
	{
		final mask = dilateAlpha(pixels, width, height, thickness);
		final out = new Vector<Int>(pixels.length);
		final ca = a(color) / 255;
		for (i in 0...pixels.length)
		{
			final edge = Std.int(mask[i] * ca);
			out[i] = over(pixels[i], argb(edge, r(color), g(color), b(color)));
		}
		return out;
	}

	public static function over(top:Int, bottom:Int):Int
	{
		final ta = a(top) / 255;
		final ba = a(bottom) / 255;
		final oa = ta + ba * (1 - ta);
		if (oa <= 0) return 0;
		inline function mix(t:Int, bb:Int):Int return Math.round((t * ta + bb * ba * (1 - ta)) / oa);
		return argb(Math.round(oa * 255), mix(r(top), r(bottom)), mix(g(top), g(bottom)), mix(b(top), b(bottom)));
	}

	public static function shadow(pixels:Vector<Int>, width:Int, height:Int, dx:Int, dy:Int, blur:Int, color:Int, alpha:Float):{pixels:Vector<Int>, width:Int, height:Int, offsetX:Int, offsetY:Int}
	{
		final pad = blur * 2;
		final left = pad + (dx < 0 ? -dx : 0);
		final top = pad + (dy < 0 ? -dy : 0);
		final w = width + pad * 2 + Std.int(Math.abs(dx));
		final h = height + pad * 2 + Std.int(Math.abs(dy));
		var sh = new Vector<Int>(w * h);
		for (i in 0...sh.length) sh[i] = 0;
		for (y in 0...height)
			for (x in 0...width)
			{
				final al = Std.int(a(pixels[y * width + x]) * alpha * a(color) / 255);
				sh[(y + top + dy) * w + x + left + dx] = argb(al, r(color), g(color), b(color));
			}
		if (blur > 0) sh = boxBlur(sh, w, h, blur, 3);
		for (y in 0...height)
			for (x in 0...width)
			{
				final i = (y + top) * w + x + left;
				sh[i] = over(pixels[y * width + x], sh[i]);
			}
		return {pixels: sh, width: w, height: h, offsetX: left, offsetY: top};
	}

	public static function grayscale(pixels:Vector<Int>, amount:Float = 1):Vector<Int>
	{
		final out = new Vector<Int>(pixels.length);
		for (i in 0...pixels.length)
		{
			final c = pixels[i];
			final l = r(c) * 0.2126 + g(c) * 0.7152 + b(c) * 0.0722;
			out[i] = argb(a(c), Math.round(r(c) + (l - r(c)) * amount), Math.round(g(c) + (l - g(c)) * amount), Math.round(b(c) + (l - b(c)) * amount));
		}
		return out;
	}

	public static function tint(pixels:Vector<Int>, color:Int, amount:Float = 1):Vector<Int>
	{
		final out = new Vector<Int>(pixels.length);
		for (i in 0...pixels.length)
		{
			final c = pixels[i];
			out[i] = argb(a(c), Math.round(r(c) + (r(c) * r(color) / 255 - r(c)) * amount), Math.round(g(c) + (g(c) * g(color) / 255 - g(c)) * amount),
				Math.round(b(c) + (b(c) * b(color) / 255 - b(c)) * amount));
		}
		return out;
	}

	public static function invert(pixels:Vector<Int>):Vector<Int>
	{
		final out = new Vector<Int>(pixels.length);
		for (i in 0...pixels.length)
		{
			final c = pixels[i];
			out[i] = argb(a(c), 255 - r(c), 255 - g(c), 255 - b(c));
		}
		return out;
	}

	public static function adjust(pixels:Vector<Int>, brightness:Float = 0, contrast:Float = 0, saturation:Float = 0):Vector<Int>
	{
		final out = new Vector<Int>(pixels.length);
		final cf = (1 + contrast);
		final sf = (1 + saturation);
		final add = brightness * 255;
		for (i in 0...pixels.length)
		{
			final c = pixels[i];
			var rr = (r(c) - 127.5) * cf + 127.5 + add;
			var gg = (g(c) - 127.5) * cf + 127.5 + add;
			var bb = (b(c) - 127.5) * cf + 127.5 + add;
			final l = rr * 0.2126 + gg * 0.7152 + bb * 0.0722;
			rr = l + (rr - l) * sf;
			gg = l + (gg - l) * sf;
			bb = l + (bb - l) * sf;
			out[i] = argb(a(c), Math.round(rr), Math.round(gg), Math.round(bb));
		}
		return out;
	}

	public static function resize(pixels:Vector<Int>, width:Int, height:Int, newWidth:Int, newHeight:Int):Vector<Int>
	{
		final out = new Vector<Int>(newWidth * newHeight);
		final src = premultiply(pixels);
		final sx = width / newWidth;
		final sy = height / newHeight;
		for (y in 0...newHeight)
		{
			final fy = Math.max(0, (y + 0.5) * sy - 0.5);
			final y0 = Std.int(fy);
			final y1 = y0 + 1 < height ? y0 + 1 : y0;
			final ty = fy - y0;
			for (x in 0...newWidth)
			{
				final fx = Math.max(0, (x + 0.5) * sx - 0.5);
				final x0 = Std.int(fx);
				final x1 = x0 + 1 < width ? x0 + 1 : x0;
				final tx = fx - x0;
				final c00 = src[y0 * width + x0], c10 = src[y0 * width + x1];
				final c01 = src[y1 * width + x0], c11 = src[y1 * width + x1];
				inline function lerp(f:Int->Int):Int
				{
					final top = f(c00) + (f(c10) - f(c00)) * tx;
					final bottom = f(c01) + (f(c11) - f(c01)) * tx;
					return Math.round(top + (bottom - top) * ty);
				}
				out[y * newWidth + x] = argb(lerp(a), lerp(r), lerp(g), lerp(b));
			}
		}
		return unpremultiply(out);
	}

	public static function nineSlice(pixels:Vector<Int>, width:Int, height:Int, left:Int, top:Int, right:Int, bottom:Int, newWidth:Int, newHeight:Int):Vector<Int>
	{
		final out = new Vector<Int>(newWidth * newHeight);
		final midSrcW = width - left - right;
		final midSrcH = height - top - bottom;
		final midDstW = newWidth - left - right;
		final midDstH = newHeight - top - bottom;
		inline function mapAxis(d:Int, start:Int, end:Int, srcMid:Int, dstMid:Int, srcSize:Int, dstSize:Int):Int
		{
			if (d < start) return d;
			if (d >= dstSize - end) return srcSize - (dstSize - d);
			return dstMid <= 0 ? start : start + Std.int((d - start) * srcMid / dstMid);
		}
		for (y in 0...newHeight)
		{
			final sy = mapAxis(y, top, bottom, midSrcH, midDstH, height, newHeight);
			for (x in 0...newWidth)
			{
				final sx = mapAxis(x, left, right, midSrcW, midDstW, width, newWidth);
				out[y * newWidth + x] = pixels[clampIndex(sy, height) * width + clampIndex(sx, width)];
			}
		}
		return out;
	}

	public static function copy(pixels:Vector<Int>):Vector<Int>
	{
		final out = new Vector<Int>(pixels.length);
		for (i in 0...pixels.length) out[i] = pixels[i];
		return out;
	}
}
