package openfl.display;

import openfl.geom.Point;
import openfl.geom.Rectangle;
import openfl.utils.ImageOps;
import openfl.utils.RectPacker;

typedef AtlasFrame =
{
	var name:String;
	var page:Int;
	var rect:Rectangle;
	var trimOffset:Point;
	var sourceWidth:Int;
	var sourceHeight:Int;
}

class AtlasBuilder
{
	public var maxSize:Int;
	public var padding:Int;
	public var extrude:Int;
	public var trim:Bool;
	public var powerOfTwo:Bool;
	public var pages(default, null):Array<BitmapData> = [];
	public var frames(default, null):Map<String, AtlasFrame> = [];

	var sources:Array<{name:String, bitmap:BitmapData, offset:Point, sourceWidth:Int, sourceHeight:Int, owned:Bool}> = [];

	public function new(maxSize:Int = 2048, padding:Int = 2, extrude:Int = 1, trim:Bool = true, powerOfTwo:Bool = false)
	{
		this.maxSize = maxSize;
		this.padding = padding;
		this.extrude = extrude;
		this.trim = trim;
		this.powerOfTwo = powerOfTwo;
	}

	public function add(name:String, bitmap:BitmapData):Bool
	{
		if (bitmap == null) return false;
		var source = bitmap;
		final offset = new Point();
		var owned = false;
		if (trim)
		{
			source = ImageOps.trim(bitmap, 0, offset);
			owned = true;
		}
		if (source.width + (padding + extrude) * 2 > maxSize || source.height + (padding + extrude) * 2 > maxSize)
		{
			if (owned) source.dispose();
			return false;
		}
		sources.push({name: name, bitmap: source, offset: offset, sourceWidth: bitmap.width, sourceHeight: bitmap.height, owned: owned});
		return true;
	}

	public function build():Array<BitmapData>
	{
		for (page in pages) page.dispose();
		pages = [];
		frames.clear();

		final packer = new RectPacker(maxSize, maxSize, padding + extrude, powerOfTwo);
		final byName:Map<String, Int> = [];
		for (i in 0...sources.length)
		{
			packer.add(sources[i].name, sources[i].bitmap.width, sources[i].bitmap.height);
			byName.set(sources[i].name, i);
		}
		final result = packer.pack();
		for (size in result.pages)
			pages.push(new BitmapData(size.width < 1 ? 1 : size.width, size.height < 1 ? 1 : size.height, true, 0));

		for (packed in result.rects)
		{
			final source = sources[byName.get(packed.id)];
			final page = pages[packed.page];
			page.copyPixels(source.bitmap, source.bitmap.rect, new Point(packed.x, packed.y));
			if (extrude > 0) extrudeEdges(page, packed.x, packed.y, packed.width, packed.height);
			frames.set(packed.id, {
				name: packed.id,
				page: packed.page,
				rect: new Rectangle(packed.x, packed.y, packed.width, packed.height),
				trimOffset: source.offset.clone(),
				sourceWidth: source.sourceWidth,
				sourceHeight: source.sourceHeight
			});
		}
		return pages;
	}

	public function toSparrowXML(page:Int = 0, imagePath:String = "atlas.png"):String
	{
		final buf = new StringBuf();
		buf.add('<?xml version="1.0" encoding="utf-8"?>\n<TextureAtlas imagePath="$imagePath">\n');
		final names = [for (name => frame in frames) if (frame.page == page) name];
		names.sort(Reflect.compare);
		for (name in names)
		{
			final f = frames.get(name);
			final escaped = StringTools.htmlEscape(name, true);
			buf.add('\t<SubTexture name="$escaped" x="${Std.int(f.rect.x)}" y="${Std.int(f.rect.y)}" width="${Std.int(f.rect.width)}" height="${Std.int(f.rect.height)}"');
			if (trim)
				buf.add(' frameX="${-Std.int(f.trimOffset.x)}" frameY="${-Std.int(f.trimOffset.y)}" frameWidth="${f.sourceWidth}" frameHeight="${f.sourceHeight}"');
			buf.add('/>\n');
		}
		buf.add('</TextureAtlas>\n');
		return buf.toString();
	}

	public function clear():Void
	{
		for (source in sources)
			if (source.owned) source.bitmap.dispose();
		sources = [];
	}

	public function dispose():Void
	{
		clear();
		for (page in pages) page.dispose();
		pages = [];
		frames.clear();
	}

	function extrudeEdges(page:BitmapData, x:Int, y:Int, w:Int, h:Int):Void
	{
		for (i in 1...extrude + 1)
		{
			page.copyPixels(page, new Rectangle(x, y, w, 1), new Point(x, y - i));
			page.copyPixels(page, new Rectangle(x, y + h - 1, w, 1), new Point(x, y + h - 1 + i));
			page.copyPixels(page, new Rectangle(x, y - extrude, 1, h + extrude * 2), new Point(x - i, y - extrude));
			page.copyPixels(page, new Rectangle(x + w - 1, y - extrude, 1, h + extrude * 2), new Point(x + w - 1 + i, y - extrude));
		}
	}
}
