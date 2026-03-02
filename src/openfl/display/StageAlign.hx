package openfl.display;

/**
	The StageAlign class provides constant values to use for the
	`Stage.align` property.
**/
enum abstract StageAlign(Null<Int>)
{
	/**
		Specifies that the Stage is aligned at the bottom.
	**/
	public var BOTTOM = 0;

	/**
		Specifies that the Stage is aligned on the left.
	**/
	public var BOTTOM_LEFT = 1;

	/**
		Specifies that the Stage is aligned to the right.
	**/
	public var BOTTOM_RIGHT = 2;

	/**
		Specifies that the Stage is aligned on the left.
	**/
	public var LEFT = 3;

	/**
		Specifies that the Stage is aligned to the right.
	**/
	public var RIGHT = 4;

	/**
		Specifies that the Stage is aligned at the top.
	**/
	public var TOP = 5;

	/**
		Specifies that the Stage is aligned on the left.
	**/
	public var TOP_LEFT = 6;

	/**
		Specifies that the Stage is aligned to the right.
	**/
	public var TOP_RIGHT = 7;

	@:from private static function fromString(value:String):StageAlign
	{
		return switch (value)
		{
			case "bottom", "B", "b": BOTTOM;
			case "bottomLeft", "BL", "bl": BOTTOM_LEFT;
			case "bottomRight", "BR", "br": BOTTOM_RIGHT;
			case "left", "L", "l": LEFT;
			case "right", "R", "r": RIGHT;
			case "top", "T", "t": TOP;
			case "topLeft", "TL", "tl": TOP_LEFT;
			case "topRight", "TR", "tr": TOP_RIGHT;
			default: null;
		}
	}

	@:to private function toString():String
	{
		return switch (cast this : StageAlign)
		{
			case StageAlign.BOTTOM: "bottom";
			case StageAlign.BOTTOM_LEFT: "bottomLeft";
			case StageAlign.BOTTOM_RIGHT: "bottomRight";
			case StageAlign.LEFT: "left";
			case StageAlign.RIGHT: "right";
			case StageAlign.TOP: "top";
			case StageAlign.TOP_LEFT: "topLeft";
			case StageAlign.TOP_RIGHT: "topRight";
			default: null;
		}
	}
}
