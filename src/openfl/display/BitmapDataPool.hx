package openfl.display;

import openfl.geom.Rectangle;

class BitmapDataPool
{
	public static var maxPerSize:Int = 4;
	public static var maxTotalBytes:Float = 64 * 1024 * 1024;
	public static var hits(default, null):Int = 0;
	public static var misses(default, null):Int = 0;
	public static var pooledBytes(default, null):Float = 0;

	static var pools:Map<String, Array<BitmapData>> = [];
	static var order:Array<String> = [];

	public static function get(width:Int, height:Int, transparent:Bool = true, fillColor:UInt = 0):BitmapData
	{
		final key = keyOf(width, height, transparent);
		final pool = pools.get(key);
		if (pool != null && pool.length > 0)
		{
			final bitmap = pool.pop();
			pooledBytes -= bytesOf(width, height);
			hits++;
			bitmap.fillRect(new Rectangle(0, 0, width, height), fillColor);
			return bitmap;
		}
		misses++;
		return new BitmapData(width, height, transparent, fillColor);
	}

	public static function put(bitmap:BitmapData):Void
	{
		if (bitmap == null || bitmap.width <= 0 || bitmap.height <= 0 || bitmap.image == null)
		{
			if (bitmap != null) bitmap.dispose();
			return;
		}
		final key = keyOf(bitmap.width, bitmap.height, bitmap.transparent);
		var pool = pools.get(key);
		if (pool == null)
		{
			pool = [];
			pools.set(key, pool);
		}
		if (pool.length >= maxPerSize || pool.contains(bitmap))
		{
			if (!pool.contains(bitmap)) bitmap.dispose();
			return;
		}
		pool.push(bitmap);
		pooledBytes += bytesOf(bitmap.width, bitmap.height);
		order.remove(key);
		order.push(key);
		trim();
	}

	public static function clear():Void
	{
		for (pool in pools)
			for (bitmap in pool)
				bitmap.dispose();
		pools.clear();
		order = [];
		pooledBytes = 0;
	}

	public static function count():Int
	{
		var total = 0;
		for (pool in pools) total += pool.length;
		return total;
	}

	static function trim():Void
	{
		while (pooledBytes > maxTotalBytes && order.length > 0)
		{
			final key = order[0];
			final pool = pools.get(key);
			if (pool == null || pool.length == 0)
			{
				order.shift();
				pools.remove(key);
				continue;
			}
			final bitmap = pool.shift();
			pooledBytes -= bytesOf(bitmap.width, bitmap.height);
			bitmap.dispose();
			if (pool.length == 0)
			{
				order.shift();
				pools.remove(key);
			}
		}
	}

	static inline function keyOf(width:Int, height:Int, transparent:Bool):String
	{
		return '${width}x${height}' + (transparent ? 'a' : '');
	}

	static inline function bytesOf(width:Int, height:Int):Float
	{
		return width * height * 4.0;
	}
}
