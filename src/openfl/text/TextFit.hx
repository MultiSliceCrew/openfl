package openfl.text;

class TextFit
{
	static var measurer:Null<TextField> = null;

	/**
		How many measurements are remembered. Measuring is slow, and fitting or wrapping
		text measures the same strings many times. `0` turns the cache off.
	**/
	public static var cacheSize:Int = 512;

	public static var cacheHits(default, null):Int = 0;
	public static var cacheMisses(default, null):Int = 0;

	static var cache:Map<String, {width:Float, height:Float, lines:Int}> = [];
	static var cacheOrder:Array<String> = [];

	public static function measure(text:String, format:TextFormat, ?wrapWidth:Float):{width:Float, height:Float, lines:Int}
	{
		if (cacheSize <= 0)
			return measureNow(text, format, wrapWidth);
		final key = cacheKey(text, format, wrapWidth);
		final cached = cache.get(key);
		if (cached != null)
		{
			cacheHits++;
			return {width: cached.width, height: cached.height, lines: cached.lines};
		}
		cacheMisses++;
		final result = measureNow(text, format, wrapWidth);
		cache.set(key, result);
		cacheOrder.push(key);
		while (cacheOrder.length > cacheSize)
			cache.remove(cacheOrder.shift());
		return {width: result.width, height: result.height, lines: result.lines};
	}

	/**
		Forgets every remembered measurement. Call it after loading or replacing a font.
	**/
	public static function clearCache():Void
	{
		cache = [];
		cacheOrder = [];
	}

	static function measureNow(text:String, format:TextFormat, ?wrapWidth:Float):{width:Float, height:Float, lines:Int}
	{
		final field = prepare(format, wrapWidth);
		field.text = text;
		return {width: field.textWidth, height: field.textHeight, lines: field.numLines};
	}

	static function cacheKey(text:String, format:TextFormat, wrapWidth:Null<Float>):String
	{
		return '${format.font}|${format.size}|${format.bold}|${format.italic}|${format.letterSpacing}|${format.kerning}|${format.leading}|${format.leftMargin}|${format.rightMargin}|${format.indent}|${wrapWidth}|$text';
	}

	public static function fitSize(text:String, format:TextFormat, maxWidth:Float, maxHeight:Float = 0, minSize:Int = 6, wrap:Bool = false):Int
	{
		final start:Int = format.size != null ? Std.int(format.size) : 12;
		var low = minSize;
		var high = start;
		var best = minSize;
		final copy = cloneFormat(format);
		while (low <= high)
		{
			final mid = (low + high) >> 1;
			copy.size = mid;
			final m = measure(text, copy, wrap ? maxWidth : null);
			final fits = (wrap || m.width <= maxWidth) && (maxHeight <= 0 || m.height <= maxHeight);
			if (fits)
			{
				best = mid;
				low = mid + 1;
			}
			else
				high = mid - 1;
		}
		return best;
	}

	public static function fitField(field:TextField, maxWidth:Float, maxHeight:Float = 0, minSize:Int = 6):Int
	{
		final format = field.defaultTextFormat;
		final size = fitSize(field.text, format, maxWidth, maxHeight, minSize, field.wordWrap);
		format.size = size;
		field.defaultTextFormat = format;
		field.setTextFormat(format);
		return size;
	}

	public static function ellipsize(text:String, format:TextFormat, maxWidth:Float, ellipsis:String = "..."):String
	{
		if (measure(text, format).width <= maxWidth) return text;
		var low = 0;
		var high = text.length;
		var best = "";
		while (low <= high)
		{
			final mid = (low + high) >> 1;
			final candidate = StringTools.rtrim(text.substr(0, mid)) + ellipsis;
			if (measure(candidate, format).width <= maxWidth)
			{
				best = candidate;
				low = mid + 1;
			}
			else
				high = mid - 1;
		}
		return best.length > 0 ? best : ellipsis;
	}

	public static function wrapLines(text:String, format:TextFormat, maxWidth:Float):Array<String>
	{
		final lines:Array<String> = [];
		for (paragraph in text.split("\n"))
		{
			var current = "";
			for (word in paragraph.split(" "))
			{
				final candidate = current.length == 0 ? word : current + " " + word;
				if (current.length > 0 && measure(candidate, format).width > maxWidth)
				{
					lines.push(current);
					current = word;
				}
				else
					current = candidate;
			}
			lines.push(current);
		}
		return lines;
	}

	static function prepare(format:TextFormat, ?wrapWidth:Float):TextField
	{
		if (measurer == null)
		{
			measurer = new TextField();
			measurer.autoSize = TextFieldAutoSize.LEFT;
		}
		final field = measurer;
		field.wordWrap = wrapWidth != null;
		field.multiline = true;
		if (wrapWidth != null) field.width = wrapWidth;
		field.defaultTextFormat = format;
		return field;
	}

	static function cloneFormat(format:TextFormat):TextFormat
	{
		final copy = new TextFormat(format.font, format.size, format.color, format.bold, format.italic, format.underline, format.url, format.target,
			format.align, format.leftMargin, format.rightMargin, format.indent, format.leading);
		copy.letterSpacing = format.letterSpacing;
		copy.kerning = format.kerning;
		return copy;
	}
}
