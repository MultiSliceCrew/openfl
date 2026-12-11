package openfl.utils;

typedef PackedRect =
{
	var id:String;
	var x:Int;
	var y:Int;
	var width:Int;
	var height:Int;
	var page:Int;
}

class RectPacker
{
	public var maxWidth(default, null):Int;
	public var maxHeight(default, null):Int;
	public var padding:Int;
	public var powerOfTwo:Bool;

	var items:Array<{id:String, width:Int, height:Int}> = [];

	public function new(maxWidth:Int = 2048, maxHeight:Int = 2048, padding:Int = 2, powerOfTwo:Bool = false)
	{
		this.maxWidth = maxWidth;
		this.maxHeight = maxHeight;
		this.padding = padding;
		this.powerOfTwo = powerOfTwo;
	}

	public function add(id:String, width:Int, height:Int):Bool
	{
		if (width + padding * 2 > maxWidth || height + padding * 2 > maxHeight) return false;
		items.push({id: id, width: width, height: height});
		return true;
	}

	public function clear():Void
	{
		items = [];
	}

	public function pack():{rects:Array<PackedRect>, pages:Array<{width:Int, height:Int}>}
	{
		final sorted = items.copy();
		sorted.sort((a, b) -> b.height != a.height ? b.height - a.height : b.width - a.width);
		final rects:Array<PackedRect> = [];
		final pages:Array<{width:Int, height:Int}> = [];
		var remaining = sorted;
		var page = 0;
		while (remaining.length > 0)
		{
			final skyline:Array<{x:Int, y:Int, width:Int}> = [{x: 0, y: 0, width: maxWidth}];
			final left:Array<{id:String, width:Int, height:Int}> = [];
			var usedW = 0, usedH = 0;
			for (item in remaining)
			{
				final w = item.width + padding * 2;
				final h = item.height + padding * 2;
				final spot = findSpot(skyline, w, h);
				if (spot == null)
				{
					left.push(item);
					continue;
				}
				place(skyline, spot.index, spot.x, spot.y, w, h);
				rects.push({id: item.id, x: spot.x + padding, y: spot.y + padding, width: item.width, height: item.height, page: page});
				if (spot.x + w > usedW) usedW = spot.x + w;
				if (spot.y + h > usedH) usedH = spot.y + h;
			}
			if (left.length == remaining.length) break;
			pages.push({width: powerOfTwo ? nextPow2(usedW) : usedW, height: powerOfTwo ? nextPow2(usedH) : usedH});
			remaining = left;
			page++;
		}
		return {rects: rects, pages: pages};
	}

	function findSpot(skyline:Array<{x:Int, y:Int, width:Int}>, w:Int, h:Int):Null<{index:Int, x:Int, y:Int}>
	{
		var best:Null<{index:Int, x:Int, y:Int}> = null;
		var bestY = maxHeight + 1;
		var bestWaste = 0x7FFFFFFF;
		for (i in 0...skyline.length)
		{
			final x = skyline[i].x;
			if (x + w > maxWidth) break;
			var y = 0;
			var widthLeft = w;
			var j = i;
			while (widthLeft > 0)
			{
				if (j >= skyline.length)
				{
					y = maxHeight + 1;
					break;
				}
				if (skyline[j].y > y) y = skyline[j].y;
				widthLeft -= skyline[j].width;
				j++;
			}
			if (y + h > maxHeight) continue;
			var waste = 0;
			var covered = 0;
			var k = i;
			while (covered < w && k < skyline.length)
			{
				final seg = Std.int(Math.min(skyline[k].width, w - covered));
				waste += (y - skyline[k].y) * seg;
				covered += seg;
				k++;
			}
			if (y < bestY || (y == bestY && waste < bestWaste))
			{
				bestY = y;
				bestWaste = waste;
				best = {index: i, x: x, y: y};
			}
		}
		return best;
	}

	function place(skyline:Array<{x:Int, y:Int, width:Int}>, index:Int, x:Int, y:Int, w:Int, h:Int):Void
	{
		skyline.insert(index, {x: x, y: y + h, width: w});
		var i = index + 1;
		while (i < skyline.length)
		{
			final seg = skyline[i];
			final prev = skyline[i - 1];
			if (seg.x < prev.x + prev.width)
			{
				final shrink = prev.x + prev.width - seg.x;
				seg.x += shrink;
				seg.width -= shrink;
				if (seg.width <= 0)
				{
					skyline.splice(i, 1);
					continue;
				}
			}
			break;
		}
		i = 0;
		while (i < skyline.length - 1)
		{
			if (skyline[i].y == skyline[i + 1].y)
			{
				skyline[i].width += skyline[i + 1].width;
				skyline.splice(i + 1, 1);
			}
			else
				i++;
		}
	}

	static function nextPow2(v:Int):Int
	{
		var p = 1;
		while (p < v) p <<= 1;
		return p;
	}
}
