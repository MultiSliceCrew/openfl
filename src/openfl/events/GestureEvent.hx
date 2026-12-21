package openfl.events;

#if !flash
/**
	A gesture with a position but no transform: a two finger tap or a long press.
	Dispatched by the Stage while `Multitouch.inputMode` is `GESTURE`.
**/
class GestureEvent extends Event
{
	/**
		Two fingers touched and lifted again without moving.
	**/
	public static inline var GESTURE_TWO_FINGER_TAP:EventType<GestureEvent> = "gestureTwoFingerTap";

	/**
		One finger was held still for `GestureRecognizer.longPressTime` seconds.
	**/
	public static inline var GESTURE_LONG_PRESS:EventType<GestureEvent> = "gestureLongPress";

	public var phase:GesturePhase;
	public var localX:Float;
	public var localY:Float;
	public var stageX:Float;
	public var stageY:Float;
	public var ctrlKey:Bool;
	public var altKey:Bool;
	public var shiftKey:Bool;

	public function new(type:String, bubbles:Bool = true, cancelable:Bool = false, phase:GesturePhase = null, localX:Float = 0, localY:Float = 0,
			ctrlKey:Bool = false, altKey:Bool = false, shiftKey:Bool = false)
	{
		super(type, bubbles, cancelable);
		this.phase = phase == null ? GesturePhase.ALL : phase;
		this.localX = localX;
		this.localY = localY;
		this.stageX = localX;
		this.stageY = localY;
		this.ctrlKey = ctrlKey;
		this.altKey = altKey;
		this.shiftKey = shiftKey;
	}

	public override function clone():GestureEvent
	{
		var event = new GestureEvent(type, bubbles, cancelable, phase, localX, localY, ctrlKey, altKey, shiftKey);
		event.stageX = stageX;
		event.stageY = stageY;
		event.target = target;
		event.currentTarget = currentTarget;
		event.eventPhase = eventPhase;
		return event;
	}

	public override function toString():String
	{
		return __formatToString("GestureEvent", ["type", "bubbles", "cancelable", "phase", "localX", "localY", "stageX", "stageY"]);
	}
}
#else
typedef GestureEvent = flash.events.GestureEvent;
#end
