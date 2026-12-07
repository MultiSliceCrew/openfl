package openfl.display;

#if !flash
import haxe.io.Bytes;
import lime.app.Future;
import lime.graphics.Image;
import lime.graphics.ImageBuffer;
import lime.utils.UInt8Array;
import lime.graphics.ImageFileFormat;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;
#if sys
import sys.FileSystem;
import sys.io.File;
#end

/**
	Captures the stage or any display object to a `BitmapData` and saves it as an image file
	without stalling the game, since encoding and writing run on a background thread.

	```haxe
	Screenshot.captureToFile("screenshots").onComplete(path -> trace(path));
	```
**/
@:access(openfl.display.BitmapData)
@:access(openfl.display3D.Context3D)
@:access(openfl.display3D.textures.TextureBase)
class Screenshot
{
	/**
		Draws with the GPU so shaders, filters and GPU-only textures show up. Turn off to use the software path.
	**/
	public static var useGPU:Bool = true;

	/**
		Called with the saved path after every successful save.
	**/
	public static var onSaved:Null<String->Void>;

	public static var lastPath(default, null):Null<String>;

	/**
		Draws `source` into a new `BitmapData`, the whole stage when null.

		@param scale Size multiplier, below 1 for smaller thumbnails
		@param area Part of the source to capture, in its own coordinates
	**/
	public static function capture(?source:DisplayObject, scale:Float = 1, transparent:Bool = false, ?area:Rectangle):Null<BitmapData>
	{
		final target:DisplayObject = source != null ? source : Lib.current.stage;
		if (target == null) return null;
		if (scale <= 0) scale = 1;

		var x = 0.0;
		var y = 0.0;
		var width:Float;
		var height:Float;
		if (area != null)
		{
			x = area.x;
			y = area.y;
			width = area.width;
			height = area.height;
		}
		else if (Std.isOfType(target, Stage))
		{
			final stage:Stage = cast target;
			width = stage.stageWidth;
			height = stage.stageHeight;
		}
		else
		{
			final bounds = target.getBounds(target);
			x = bounds.x;
			y = bounds.y;
			width = bounds.width;
			height = bounds.height;
		}

		final w = Math.ceil(width * scale);
		final h = Math.ceil(height * scale);
		if (w <= 0 || h <= 0) return null;

		final matrix = new Matrix();
		matrix.translate(-x, -y);
		matrix.scale(scale, scale);

		if (useGPU)
		{
			final gpu = captureGPU(target, matrix, w, h, transparent, scale != 1);
			if (gpu != null) return gpu;
		}

		final bitmap = new BitmapData(w, h, transparent, transparent ? 0 : 0xFF000000);
		bitmap.draw(target, matrix, null, null, null, scale != 1);
		return bitmap;
	}

	static function captureGPU(target:DisplayObject, matrix:Matrix, w:Int, h:Int, transparent:Bool, smoothing:Bool):Null<BitmapData>
	{
		#if (lime_opengl || lime_opengles || webgl)
		final stage = Lib.current.stage;
		if (stage == null || stage.context3D == null) return null;
		final context = stage.context3D;
		final gl = context.gl;
		if (gl == null) return null;

		final surface = new BitmapData(w, h, transparent, transparent ? 0 : 0xFF000000);
		try
		{
			surface.readable = false;
			surface.draw(target, matrix, null, null, null, smoothing);

			final texture = surface.getTexture(context);
			if (texture == null)
			{
				surface.dispose();
				return null;
			}

			final cacheRTT = context.__state.renderToTexture;
			final cacheDepthStencil = context.__state.renderToTextureDepthStencil;
			final cacheAntiAlias = context.__state.renderToTextureAntiAlias;
			final cacheSurface = context.__state.renderToTextureSurfaceSelector;

			context.setRenderToTexture(texture, false);
			context.__flushGLFramebuffer();
			final data = new UInt8Array(w * h * 4);
			gl.pixelStorei(gl.PACK_ALIGNMENT, 4);
			gl.readPixels(0, 0, w, h, gl.RGBA, gl.UNSIGNED_BYTE, data);

			if (cacheRTT != null) context.setRenderToTexture(cacheRTT, cacheDepthStencil, cacheAntiAlias, cacheSurface);
			else context.setRenderToBackBuffer();

			surface.dispose();

			final buffer = new ImageBuffer(data, w, h, 32, RGBA32);
			buffer.premultiplied = true;
			buffer.transparent = transparent;
			final image = new Image(buffer);
			image.premultiplied = false;
			if (!transparent)
			{
				final pixels = image.data;
				var i = 3;
				while (i < pixels.length)
				{
					pixels[i] = 0xFF;
					i += 4;
				}
			}
			return BitmapData.fromImage(image, transparent);
		}
		catch (e:Dynamic)
		{
			surface.dispose();
			return null;
		}
		#else
		return null;
		#end
	}

	/**
		Encodes a bitmap to file bytes on a background thread.
	**/
	public static function encode(bitmap:BitmapData, ?format:ImageFileFormat, quality:Int = 90):Future<Bytes>
	{
		if (bitmap == null || bitmap.image == null) return cast Future.withError("No image to encode");
		final copy:Image = bitmap.image.clone();
		final fileFormat = format != null ? format : PNG;
		return new Future(function()
		{
			final bytes = copy.encode(fileFormat, quality);
			if (bytes == null) throw "Could not encode the image";
			return bytes;
		}, true);
	}

	/**
		Encodes and writes a bitmap. The format comes from the file extension, PNG when it has none.
	**/
	public static function save(bitmap:BitmapData, path:String, quality:Int = 90):Future<String>
	{
		#if sys
		if (bitmap == null || bitmap.image == null) return cast Future.withError("No image to save");
		final format = formatOf(path);
		if (extensionOf(path) == "") path += ".png";
		final copy:Image = bitmap.image.clone();
		final target = path;
		final future = new Future(function()
		{
			final bytes = copy.encode(format, quality);
			if (bytes == null) throw "Could not encode the image";
			makeDirectory(directoryOf(target));
			final temp = target + ".tmp";
			File.saveBytes(temp, bytes);
			if (FileSystem.exists(target)) FileSystem.deleteFile(target);
			FileSystem.rename(temp, target);
			return target;
		}, true);
		future.onComplete(function(saved)
		{
			lastPath = saved;
			if (onSaved != null) onSaved(saved);
		});
		return future;
		#else
		return cast Future.withError("Saving files is not supported on this target");
		#end
	}

	/**
		Captures and saves in one step. `directory` gets a timestamped file name.
	**/
	public static function captureToFile(directory:String = "screenshots", ?source:DisplayObject, scale:Float = 1, prefix:String = "screenshot",
			extension:String = "png", quality:Int = 90):Future<String>
	{
		final bitmap = capture(source, scale, extension.toLowerCase() == "png");
		if (bitmap == null) return cast Future.withError("Nothing to capture");
		final future = save(bitmap, nextName(directory, prefix, extension), quality);
		future.onComplete(_ -> bitmap.dispose());
		future.onError(_ -> bitmap.dispose());
		return future;
	}

	/**
		A free file name like `screenshots/screenshot-2026-12-07_16-20-05.png`.
	**/
	public static function nextName(directory:String, prefix:String = "screenshot", extension:String = "png"):String
	{
		final now = Date.now();
		inline function two(v:Int):String return v < 10 ? '0$v' : '$v';
		final stamp = '${now.getFullYear()}-${two(now.getMonth() + 1)}-${two(now.getDate())}_${two(now.getHours())}-${two(now.getMinutes())}-${two(now.getSeconds())}';
		final base = (directory == null || directory == "" ? "" : directory + "/") + prefix + "-" + stamp;
		var name = base + "." + extension;
		#if sys
		var index = 2;
		while (FileSystem.exists(name))
			name = base + "-" + (index++) + "." + extension;
		#end
		return name;
	}

	static function formatOf(path:String):ImageFileFormat
	{
		return switch (extensionOf(path))
		{
			case "jpg", "jpeg": JPEG;
			case "bmp": BMP;
			default: PNG;
		}
	}

	static function extensionOf(path:String):String
	{
		final slash = Std.int(Math.max(path.lastIndexOf("/"), path.lastIndexOf("\\")));
		final dot = path.lastIndexOf(".");
		return dot > slash ? path.substr(dot + 1).toLowerCase() : "";
	}

	static function directoryOf(path:String):String
	{
		final slash = Std.int(Math.max(path.lastIndexOf("/"), path.lastIndexOf("\\")));
		return slash > 0 ? path.substr(0, slash) : "";
	}

	#if sys
	static function makeDirectory(directory:String):Void
	{
		if (directory != "" && !FileSystem.exists(directory)) FileSystem.createDirectory(directory);
	}
	#end
}
#end
