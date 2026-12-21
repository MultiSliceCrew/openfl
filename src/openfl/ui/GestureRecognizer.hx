package openfl.ui;

#if !flash
import openfl.display.Stage;
import openfl.events.GestureEvent;
import openfl.events.GesturePhase;
import openfl.events.TransformGestureEvent;

/**
	Turns touches on the Stage into gesture events while `Multitouch.inputMode` is `GESTURE`:
	`TransformGestureEvent` zoom, rotate and pan with two fingers, swipes with one finger, and
	`GestureEvent` long presses and two finger taps. The thresholds below are in stage pixels and seconds.
**/
@:access(openfl.display.Stage)
class GestureRecognizer
{
	/**
		How far a finger may drift and still count as holding still.
	**/
	public static var tapSlop:Float = 12;

	/**
		Seconds a finger must stay down and still for a long press.
	**/
	public static var longPressTime:Float = 0.5;

	/**
		Longest touch that can still be a swipe or a two finger tap.
	**/
	public static var quickTime:Float = 0.35;

	/**
		Shortest distance for a swipe.
	**/
	public static var swipeMinDistance:Float = 60;

	/**
		Slowest speed for a swipe, in pixels per second.
	**/
	public static var swipeMinVelocity:Float = 400;

	/**
		Smallest change that starts a zoom (as a ratio), a rotation (in degrees) or a pan (in pixels).
	**/
	public static var zoomThreshold:Float = 0.03;

	public static var rotateThreshold:Float = 4;
	public static var panThreshold:Float = 8;

	var stage:Stage;
	var touches:Map<Int, GestureTouch> = [];
	var order:Array<Int> = [];
	var longPressSent:Bool = false;
	var pair:Null<PairState> = null;

	public function new(stage:Stage)
	{
		this.stage = stage;
	}

	public function touchBegin(id:Int, x:Float, y:Float):Void
	{
		var time = haxe.Timer.stamp();
		touches.set(id, {
			startX: x,
			startY: y,
			x: x,
			y: y,
			startTime: time,
			time: time,
			moved: false
		});
		order.push(id);
		longPressSent = false;
		if (order.length == 2) startPair(time);
		else if (order.length > 2) endPair(false);
	}

	public function touchMove(id:Int, x:Float, y:Float):Void
	{
		var touch = touches.get(id);
		if (touch == null) return;
		touch.x = x;
		touch.y = y;
		touch.time = haxe.Timer.stamp();
		if (!touch.moved && distance(touch.startX, touch.startY, x, y) > tapSlop) touch.moved = true;
		if (pair != null && order.length == 2) updatePair();
	}

	public function touchEnd(id:Int, x:Float, y:Float, cancelled:Bool = false):Void
	{
		var touch = touches.get(id);
		if (touch == null) return;
		touch.x = x;
		touch.y = y;
		var time = haxe.Timer.stamp();

		if (pair != null)
		{
			endPair(!cancelled);
		}
		else if (!cancelled && order.length == 1 && !longPressSent)
		{
			checkSwipe(touch, time);
		}

		touches.remove(id);
		order.remove(id);
		if (order.length == 0) longPressSent = false;
	}

	public function update():Void
	{
		if (order.length != 1 || longPressSent || pair != null) return;
		var touch = touches.get(order[0]);
		if (touch == null || touch.moved) return;
		if (haxe.Timer.stamp() - touch.startTime < longPressTime) return;
		longPressSent = true;
		dispatch(new GestureEvent(GestureEvent.GESTURE_LONG_PRESS, true, false, GesturePhase.ALL, touch.x, touch.y));
	}

	public function reset():Void
	{
		if (pair != null) endPair(false);
		touches.clear();
		order = [];
		longPressSent = false;
	}

	function checkSwipe(touch:GestureTouch, time:Float):Void
	{
		var duration = time - touch.startTime;
		if (duration <= 0 || duration > quickTime) return;
		var dx = touch.x - touch.startX;
		var dy = touch.y - touch.startY;
		var length = Math.sqrt(dx * dx + dy * dy);
		if (length < swipeMinDistance) return;
		var velocity = length / duration;
		if (velocity < swipeMinVelocity) return;
		var horizontal = Math.abs(dx) >= Math.abs(dy);
		var offsetX = horizontal ? (dx > 0 ? 1 : -1) : 0;
		var offsetY = horizontal ? 0 : (dy > 0 ? 1 : -1);
		dispatch(new TransformGestureEvent(TransformGestureEvent.GESTURE_SWIPE, true, false, GesturePhase.ALL, touch.x, touch.y, 1, 1, 0, offsetX,
			offsetY, false, false, false, velocity));
	}

	function startPair(time:Float):Void
	{
		var a = touches.get(order[0]);
		var b = touches.get(order[1]);
		var centerX = (a.x + b.x) / 2;
		var centerY = (a.y + b.y) / 2;
		pair = {
			startTime: time,
			distance: Math.max(1, distance(a.x, a.y, b.x, b.y)),
			angle: angle(a, b),
			centerX: centerX,
			centerY: centerY,
			startCenterX: centerX,
			startCenterY: centerY,
			startDistance: Math.max(1, distance(a.x, a.y, b.x, b.y)),
			startAngle: angle(a, b),
			zooming: false,
			rotating: false,
			panning: false,
			lastTime: time,
			speed: 0
		};
	}

	function updatePair():Void
	{
		var a = touches.get(order[0]);
		var b = touches.get(order[1]);
		if (a == null || b == null) return;
		var p = pair;
		var time = haxe.Timer.stamp();
		var dist = Math.max(1, distance(a.x, a.y, b.x, b.y));
		var ang = angle(a, b);
		var centerX = (a.x + b.x) / 2;
		var centerY = (a.y + b.y) / 2;

		if (!p.zooming && Math.abs(dist / p.startDistance - 1) >= zoomThreshold) p.zooming = true;
		if (!p.rotating && Math.abs(wrap(ang - p.startAngle)) >= rotateThreshold) p.rotating = true;
		if (!p.panning && distance(centerX, centerY, p.startCenterX, p.startCenterY) >= panThreshold) p.panning = true;

		if (p.zooming)
		{
			var scale = dist / p.distance;
			dispatch(new TransformGestureEvent(TransformGestureEvent.GESTURE_ZOOM, true, false, phaseFor(p, 0), centerX, centerY, scale, scale));
			p.distance = dist;
		}
		if (p.rotating)
		{
			dispatch(new TransformGestureEvent(TransformGestureEvent.GESTURE_ROTATE, true, false, phaseFor(p, 1), centerX, centerY, 1, 1,
				wrap(ang - p.angle)));
			p.angle = ang;
		}
		if (p.panning)
		{
			var dx = centerX - p.centerX;
			var dy = centerY - p.centerY;
			var elapsed = time - p.lastTime;
			if (elapsed > 0) p.speed = Math.sqrt(dx * dx + dy * dy) / elapsed;
			dispatch(new TransformGestureEvent(TransformGestureEvent.GESTURE_PAN, true, false, phaseFor(p, 2), centerX, centerY, 1, 1, 0, dx, dy,
				false, false, false, p.speed));
			p.centerX = centerX;
			p.centerY = centerY;
		}
		p.lastTime = time;
	}

	var begun:Array<Bool> = [false, false, false];

	function phaseFor(p:PairState, kind:Int):GesturePhase
	{
		if (begun[kind]) return GesturePhase.UPDATE;
		begun[kind] = true;
		return GesturePhase.BEGIN;
	}

	function endPair(allowTap:Bool):Void
	{
		var p = pair;
		if (p == null) return;
		pair = null;
		var a = touches.get(order[0]);
		var b = order.length > 1 ? touches.get(order[1]) : null;
		var x = p.centerX;
		var y = p.centerY;
		if (begun[0]) dispatch(new TransformGestureEvent(TransformGestureEvent.GESTURE_ZOOM, true, false, GesturePhase.END, x, y));
		if (begun[1]) dispatch(new TransformGestureEvent(TransformGestureEvent.GESTURE_ROTATE, true, false, GesturePhase.END, x, y));
		if (begun[2])
			dispatch(new TransformGestureEvent(TransformGestureEvent.GESTURE_PAN, true, false, GesturePhase.END, x, y, 1, 1, 0, 0, 0, false, false,
				false, p.speed));
		var still = !p.zooming && !p.rotating && !p.panning && (a == null || !a.moved) && (b == null || !b.moved);
		if (allowTap && still && haxe.Timer.stamp() - p.startTime <= quickTime)
		{
			dispatch(new GestureEvent(GestureEvent.GESTURE_TWO_FINGER_TAP, true, false, GesturePhase.ALL, x, y));
		}
		begun = [false, false, false];
		longPressSent = true;
	}

	function dispatch(event:GestureEvent):Void
	{
		event.stageX = event.localX;
		event.stageY = event.localY;
		stage.dispatchEvent(event);
	}

	static inline function distance(x1:Float, y1:Float, x2:Float, y2:Float):Float
	{
		var dx = x2 - x1;
		var dy = y2 - y1;
		return Math.sqrt(dx * dx + dy * dy);
	}

	static inline function angle(a:GestureTouch, b:GestureTouch):Float
	{
		return Math.atan2(b.y - a.y, b.x - a.x) * 180 / Math.PI;
	}

	static function wrap(degrees:Float):Float
	{
		while (degrees > 180)
			degrees -= 360;
		while (degrees < -180)
			degrees += 360;
		return degrees;
	}
}

private typedef GestureTouch =
{
	var startX:Float;
	var startY:Float;
	var x:Float;
	var y:Float;
	var startTime:Float;
	var time:Float;
	var moved:Bool;
}

private typedef PairState =
{
	var startTime:Float;
	var distance:Float;
	var angle:Float;
	var centerX:Float;
	var centerY:Float;
	var startCenterX:Float;
	var startCenterY:Float;
	var startDistance:Float;
	var startAngle:Float;
	var zooming:Bool;
	var rotating:Bool;
	var panning:Bool;
	var lastTime:Float;
	var speed:Float;
}
#end
