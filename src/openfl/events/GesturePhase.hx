package openfl.events;

#if !flash
/**
	The phase of a gesture event: when it starts, while it changes, when it ends,
	or `ALL` for gestures that happen at once, such as a swipe.
**/
#if (haxe_ver >= 4.0) enum #else @:enum #end abstract GesturePhase(Null<Int>)
{
	public var ALL = 0;
	public var BEGIN = 1;
	public var END = 2;
	public var UPDATE = 3;

	@:from private static function fromString(value:String):GesturePhase
	{
		return switch (value)
		{
			case "all": ALL;
			case "begin": BEGIN;
			case "end": END;
			case "update": UPDATE;
			default: null;
		}
	}

	@:to private function toString():String
	{
		return switch (cast this : GesturePhase)
		{
			case GesturePhase.ALL: "all";
			case GesturePhase.BEGIN: "begin";
			case GesturePhase.END: "end";
			case GesturePhase.UPDATE: "update";
			default: null;
		}
	}
}
#else
typedef GesturePhase = flash.events.GesturePhase;
#end
