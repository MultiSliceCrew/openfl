package openfl.utils;

import haxe.Timer;
import openfl.Lib;
import openfl.events.Event;

typedef FrameTask =
{
	var name:String;
	var priority:Int;
	var run:Void->Bool;
	var ?onDone:Void->Void;
}

class FrameTasks
{
	public static var budgetMs:Float = 4;
	public static var paused:Bool = false;
	public static var pending(get, never):Int;
	public static var completed(default, null):Int = 0;
	public static var lastFrameMs(default, null):Float = 0;
	public static var onIdle:Null<Void->Void> = null;

	static var tasks:Array<FrameTask> = [];
	static var hooked:Bool = false;
	static var dirty:Bool = false;

	public static function add(name:String, run:Void->Void, priority:Int = 0, ?onDone:Void->Void):Void
	{
		addStep(name, () ->
		{
			run();
			return true;
		}, priority, onDone);
	}

	public static function addStep(name:String, step:Void->Bool, priority:Int = 0, ?onDone:Void->Void):Void
	{
		tasks.push({name: name, priority: priority, run: step, onDone: onDone});
		dirty = true;
		hook();
	}

	public static function addEach<T>(name:String, items:Array<T>, process:T->Void, priority:Int = 0, ?onDone:Void->Void):Void
	{
		var index = 0;
		addStep(name, () ->
		{
			if (index < items.length) process(items[index++]);
			return index >= items.length;
		}, priority, onDone);
	}

	public static function cancel(name:String):Int
	{
		var removed = 0;
		var i = tasks.length;
		while (i-- > 0)
		{
			if (tasks[i].name == name)
			{
				tasks.splice(i, 1);
				removed++;
			}
		}
		return removed;
	}

	public static function has(name:String):Bool
	{
		for (task in tasks)
			if (task.name == name) return true;
		return false;
	}

	public static function clear():Void
	{
		tasks = [];
	}

	public static function flush(?maxMs:Float):Void
	{
		run(maxMs != null ? maxMs : Math.POSITIVE_INFINITY);
	}

	static function hook():Void
	{
		if (hooked) return;
		final stage = Lib.current != null ? Lib.current.stage : null;
		if (stage == null) return;
		hooked = true;
		stage.addEventListener(Event.ENTER_FRAME, onEnterFrame, false, -1000);
	}

	static function onEnterFrame(_:Event):Void
	{
		if (paused || tasks.length == 0) return;
		run(budgetMs);
		if (tasks.length == 0 && onIdle != null) onIdle();
	}

	static function run(limitMs:Float):Void
	{
		if (dirty)
		{
			haxe.ds.ArraySort.sort(tasks, (a, b) -> b.priority - a.priority);
			dirty = false;
		}
		final start = Timer.stamp();
		while (tasks.length > 0)
		{
			final task = tasks[0];
			var done = true;
			try
			{
				done = task.run();
			}
			catch (e:Dynamic)
			{
				lime.utils.Log.warn('FrameTasks: "${task.name}" failed: $e');
			}
			if (done)
			{
				tasks.remove(task);
				completed++;
				if (task.onDone != null) task.onDone();
			}
			if ((Timer.stamp() - start) * 1000 >= limitMs) break;
		}
		lastFrameMs = (Timer.stamp() - start) * 1000;
	}

	static function get_pending():Int
	{
		return tasks.length;
	}
}
