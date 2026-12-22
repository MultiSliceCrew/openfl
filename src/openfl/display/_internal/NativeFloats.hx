package openfl.display._internal;

#if cpp
import lime.utils.Float32Array;

/**
	Native loops for the vertex and shader data built every frame. They need the `hx/FastFloat.h` header of the
	MultiSliceCrew hxcpp; with another hxcpp every function returns `false` and the Haxe loops are used.
**/
@:cppFileCode('
#if defined(__has_include)
#if __has_include(<hx/FastFloat.h>)
#include <hx/FastFloat.h>
#define OPENFL_FAST_FLOAT 1
#endif
#endif

static bool openfl_floats_copy(unsigned char *target, const double *source, int count)
{
#ifdef OPENFL_FAST_FLOAT
	hxf_to_f32((float *)target, source, (size_t)count);
	return true;
#else
	return false;
#endif
}

static bool openfl_floats_quads(unsigned char *target, const double *rects, int rectCount, const int *indices, const double *transforms, int stride, int count, double width, double height)
{
#ifdef OPENFL_FAST_FLOAT
	hxf_quads((float *)target, rects, rectCount, indices, transforms, stride, count, width, height);
	return true;
#else
	return false;
#endif
}
')
@:noCompletion
class NativeFloats
{
	/**
		Copies the first `count` numbers of `source` into `target` from the number at `position`.
	**/
	public static function copy(target:Float32Array, position:Int, source:Array<Float>, count:Int):Bool
	{
		if (count <= 0) return true;
		if (source == null || count > source.length || position < 0 || position + count > target.length) return false;
		var data = target.buffer.getData();
		var offset = target.byteOffset + position * 4;
		return untyped __cpp__('openfl_floats_copy((unsigned char *){0}->getBase() + {1}, (const double *){2}->getBase(), {3})', data, offset, source, count);
	}

	/**
		Writes `count` quads (x, y, u, v for four corners) into `target` from the number at `position`.
	**/
	public static function quads(target:Float32Array, position:Int, rects:Array<Float>, indices:Array<Int>, transforms:Array<Float>, stride:Int, count:Int,
			width:Int, height:Int):Bool
	{
		if (count <= 0) return true;
		if (position < 0 || position + count * 16 > target.length) return false;
		if (stride != 0 && (transforms == null || transforms.length < count * stride)) return false;
		if (indices != null && indices.length < count) return false;
		var data = target.buffer.getData();
		var offset = target.byteOffset + position * 4;
		var rectCount = rects.length >> 2;
		var useIndices = indices != null;
		var useTransforms = stride != 0;
		return
			untyped __cpp__('openfl_floats_quads((unsigned char *){0}->getBase() + {1}, (const double *){2}->getBase(), {3}, {4} ? (const int *){5}->getBase() : (const int *)0, {6} ? (const double *){7}->getBase() : (const double *)0, {8}, {9}, (double){10}, (double){11})',
				data, offset, rects, rectCount, useIndices, indices, useTransforms, transforms, stride, count, width, height);
	}
}
#end
