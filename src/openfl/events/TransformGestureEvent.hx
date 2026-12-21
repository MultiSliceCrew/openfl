package openfl.events;

#if !flash
/**
	A gesture that moves, scales or turns something: pinch to zoom, two finger pan and rotate, or a swipe.
	Dispatched by the Stage while `Multitouch.inputMode` is `GESTURE`. Touch events keep coming as well.
**/
class TransformGestureEvent extends GestureEvent
{
	/**
		Two fingers moved together. `offsetX` and `offsetY` hold the movement since the last event.
	**/
	public static inline var GESTURE_PAN:EventType<TransformGestureEvent> = "gesturePan";

	/**
		Two fingers turned. `rotation` holds the change in degrees since the last event.
	**/
	public static inline var GESTURE_ROTATE:EventType<TransformGestureEvent> = "gestureRotate";

	/**
		One finger flicked across the screen. `offsetX` and `offsetY` are -1, 0 or 1 for the direction.
	**/
	public static inline var GESTURE_SWIPE:EventType<TransformGestureEvent> = "gestureSwipe";

	/**
		Two fingers pinched or spread. `scaleX` and `scaleY` hold the change since the last event.
	**/
	public static inline var GESTURE_ZOOM:EventType<TransformGestureEvent> = "gestureZoom";

	public var offsetX:Float;
	public var offsetY:Float;
	public var rotation:Float;
	public var scaleX:Float;
	public var scaleY:Float;

	/**
		Pixels per second of the gesture when it was made, for swipes and the end of a pan.
	**/
	public var velocity:Float;

	public function new(type:String, bubbles:Bool = true, cancelable:Bool = false, phase:GesturePhase = null, localX:Float = 0, localY:Float = 0,
			scaleX:Float = 1, scaleY:Float = 1, rotation:Float = 0, offsetX:Float = 0, offsetY:Float = 0, ctrlKey:Bool = false, altKey:Bool = false,
			shiftKey:Bool = false, velocity:Float = 0)
	{
		super(type, bubbles, cancelable, phase, localX, localY, ctrlKey, altKey, shiftKey);
		this.scaleX = scaleX;
		this.scaleY = scaleY;
		this.rotation = rotation;
		this.offsetX = offsetX;
		this.offsetY = offsetY;
		this.velocity = velocity;
	}

	public override function clone():TransformGestureEvent
	{
		var event = new TransformGestureEvent(type, bubbles, cancelable, phase, localX, localY, scaleX, scaleY, rotation, offsetX, offsetY, ctrlKey,
			altKey, shiftKey, velocity);
		event.stageX = stageX;
		event.stageY = stageY;
		event.target = target;
		event.currentTarget = currentTarget;
		event.eventPhase = eventPhase;
		return event;
	}

	public override function toString():String
	{
		return __formatToString("TransformGestureEvent", [
			"type", "bubbles", "cancelable", "phase", "localX", "localY", "scaleX", "scaleY", "rotation", "offsetX", "offsetY", "velocity"
		]);
	}
}
#else
typedef TransformGestureEvent = flash.events.TransformGestureEvent;
#end
