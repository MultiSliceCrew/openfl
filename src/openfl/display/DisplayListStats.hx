package openfl.display;

import openfl.geom.Rectangle;

/**
	A snapshot of the display list: how many objects there are of each kind, how deep it goes, and
	objects that cost time while showing nothing, like invisible-by-alpha or off-screen ones.

	```haxe
	var stats = DisplayListStats.collect(stage);
	trace(stats.report());
	```
**/
@:access(openfl.display.DisplayObject)
@:access(openfl.display.DisplayObjectContainer)
class DisplayListStats
{
	/**
		Every object counted, the root included.
	**/
	public var objects(default, null):Int = 0;

	/**
		Objects that would be drawn: visible, with all parents visible.
	**/
	public var visibleObjects(default, null):Int = 0;

	/**
		Deepest nesting level, the root being `0`.
	**/
	public var maxDepth(default, null):Int = 0;

	/**
		Count per class name.
	**/
	public var byClass(default, null):Map<String, Int> = new Map();

	/**
		Visible objects with an alpha of `0`. They are still processed every frame; hide them with `visible = false`.
	**/
	public var transparent(default, null):Array<DisplayObject> = [];

	/**
		Visible objects completely outside the stage.
	**/
	public var offStage(default, null):Array<DisplayObject> = [];

	/**
		Objects with filters, which are drawn to an extra texture.
	**/
	public var filtered(default, null):Int = 0;

	/**
		Objects with `cacheAsBitmap` on.
	**/
	public var cached(default, null):Int = 0;

	/**
		Objects with a mask.
	**/
	public var masked(default, null):Int = 0;

	/**
		Objects with a shader.
	**/
	public var shaded(default, null):Int = 0;

	/**
		Event listeners on all objects together.
	**/
	public var listeners(default, null):Int = 0;

	/**
		Objects with the most event listeners, most first.
	**/
	public var mostListeners(default, null):Array<{object:DisplayObject, count:Int}> = [];

	@:noCompletion private function new() {}

	/**
		Walks the display list under `root`.
		@param checkOffStage Also finds visible objects outside the stage, which needs their bounds and is slower.
	**/
	public static function collect(root:DisplayObject, checkOffStage:Bool = true):DisplayListStats
	{
		var stats = new DisplayListStats();
		if (root == null) return stats;

		var stageRect:Rectangle = null;
		if (checkOffStage && root.stage != null)
		{
			stageRect = new Rectangle(0, 0, root.stage.stageWidth, root.stage.stageHeight);
		}

		stats.__walk(root, 0, root.visible, stageRect);

		stats.mostListeners.sort(function(a, b) return b.count - a.count);
		if (stats.mostListeners.length > 10) stats.mostListeners.resize(10);

		return stats;
	}

	@:noCompletion private function __walk(object:DisplayObject, depth:Int, shown:Bool, stageRect:Rectangle):Void
	{
		objects++;
		if (depth > maxDepth) maxDepth = depth;

		var name = Type.getClassName(Type.getClass(object));
		if (name == null) name = "?";
		byClass.set(name, (byClass.exists(name) ? byClass.get(name) : 0) + 1);

		if (object.__filters != null && object.__filters.length > 0) filtered++;
		if (object.cacheAsBitmap) cached++;
		if (object.mask != null) masked++;
		if (object.shader != null) shaded++;

		var count = object.listenerCount();
		if (count > 0)
		{
			listeners += count;
			mostListeners.push({object: object, count: count});
		}

		if (shown)
		{
			visibleObjects++;

			if (object.alpha <= 0) transparent.push(object);
			else if (stageRect != null && object.stage != null && !Std.isOfType(object, Stage))
			{
				var bounds = object.getBounds(object.stage);
				if (bounds.width > 0 && bounds.height > 0 && !bounds.intersects(stageRect)) offStage.push(object);
			}
		}

		if (Std.isOfType(object, DisplayObjectContainer))
		{
			var container:DisplayObjectContainer = cast object;
			for (child in container.__children)
			{
				__walk(child, depth + 1, shown && child.visible, stageRect);
			}
		}
	}

	/**
		A short text with the counts and the objects worth looking at.
	**/
	public function report(top:Int = 8):String
	{
		var buffer = new StringBuf();
		buffer.add('Display list: $objects objects, $visibleObjects shown, depth $maxDepth\n');
		buffer.add('  filters: $filtered, cacheAsBitmap: $cached, masks: $masked, shaders: $shaded, listeners: $listeners\n');

		var names = [for (name in byClass.keys()) name];
		names.sort(function(a, b) return byClass.get(b) - byClass.get(a));
		if (names.length > top) names.resize(top);
		for (name in names)
			buffer.add('  $name: ${byClass.get(name)}\n');

		if (transparent.length > 0) buffer.add('  ${transparent.length} shown objects have alpha 0\n');
		if (offStage.length > 0) buffer.add('  ${offStage.length} shown objects are outside the stage\n');

		return buffer.toString();
	}
}
