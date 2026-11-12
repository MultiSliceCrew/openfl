package openfl.display._internal;

import lime.graphics.cairo.CairoFilter;
import lime.graphics.cairo.CairoPattern;

@:access(openfl.display.BitmapData)
class CairoBitmapData
{
	public static inline function renderDrawable(bitmapData:BitmapData, renderer:CairoRenderer):Void
	{
		#if lime_cairo
		// a bitmap that is not readable may still give a surface to draw it from
		if (!bitmapData.readable && bitmapData.getSurface() == null) return;

		var cairo = renderer.cairo;

		renderer.__setBlendMode(NORMAL);

		renderer.applyMatrix(bitmapData.__renderTransform, cairo);

		var surface = bitmapData.getSurface();

		if (surface != null)
		{
			var pattern = CairoPattern.createForSurface(surface);

			if (!renderer.__allowSmoothing || cairo.antialias == NONE)
			{
				pattern.filter = CairoFilter.NEAREST;
			}
			else
			{
				pattern.filter = CairoFilter.GOOD;
			}

			cairo.source = pattern;
			cairo.paint();
		}
		#end
	}

	public static inline function renderDrawableMask(tilemap:Tilemap, renderer:CairoRenderer):Void {}
}
