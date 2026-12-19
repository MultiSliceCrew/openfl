package openfl.display;

import lime.graphics.opengl.ext.KHR_debug;
import openfl.display3D.Context3D;

@:access(lime.graphics.GLRenderContext)
@:access(openfl.display.Context3DRenderer)
@:access(openfl.display.DisplayObjectRenderer)
@:access(openfl.display3D.Context3D)
@:access(openfl.display.Graphics)
@:access(openfl.display.Shader)
@:access(openfl.display.ShaderParameter)
@:allow(openfl.display._internal)
@:allow(openfl.display3D.textures)
@:allow(openfl.display3D)
@:allow(openfl.display)
@:allow(openfl.text)
@:access(openfl.display.RenderStats)
class OpenGLRenderer implements IContext3DRenderer
{
	@:noCompletion private static inline function __requiresShaderBlend(value:BlendMode, blendTarget:openfl.display3D.Context3DBlendTarget = null):Bool
	{
		return Context3DRenderer.__requiresShaderBlend(value, blendTarget);
	}

	@:noCompletion private static var __bgraExtension:Null<Dynamic>;
	@:noCompletion private static var __bgraAsInternalFormat:Null<Bool>;
	@:noCompletion private static var __drawBuffersEXT:Null<Bool>;
	@:noCompletion private static var __drawBuffersARB:Null<Bool>;
	@:noCompletion private static var __drawBuffersWEBGL:Null<Bool>;

	@:noCompletion private var parent:Context3DRenderer;

	@:noCompletion public var originBottomLeft(get, never):Bool;

	@:noCompletion private function new(parent:Context3DRenderer)
	{
		this.parent = parent;

		#if (js && html5)
		parent.gl = parent.__context.webgl2;
		#elseif desktop
		parent.gl = parent.__context.gl;
		#elseif mobile
		parent.gl = parent.__context.gles3;
		#end

		parent.__gl = parent.gl;

		if (Graphics.maxTextureWidth == null)
		{
			Graphics.maxTextureWidth = Graphics.maxTextureHeight = parent.__gl.getParameter(parent.__gl.MAX_TEXTURE_SIZE);
		}

		#if gl_debug
		var ext:KHR_debug = parent.__gl.getExtension("KHR_debug");
		if (ext != null)
		{
			parent.gl.enable(ext.DEBUG_OUTPUT);
			parent.gl.enable(ext.DEBUG_OUTPUT_SYNCHRONOUS);
		}
		#end

		final exts = parent.__gl.getSupportedExtensions();

		if (parent.__context.type == OPENGLES)
		{
			if (Context3DRenderer.__sRGBWriteControlSupported == null)
			{
				Context3DRenderer.__sRGBWriteControlSupported = exts.contains("EXT_sRGB_write_control");
			}

			if (Context3DRenderer.__sRGBWriteControlSupported)
			{
				parent.gl.disable(0x8DB9); // GL_FRAMEBUFFER_SRGB_EXT
			}
		}

		if (Context3DRenderer.__blendMinMaxSupported == null)
		{
			final context = parent.__context;
			final contextVersion:Float = context.version == null ? 0 : Std.parseFloat(context.version);
			Context3DRenderer.__blendMinMaxSupported = exts.contains("EXT_blend_minmax")
				|| context.type == lime.graphics.RenderContextType.OPENGL
				|| ((context.type == lime.graphics.RenderContextType.OPENGLES || context.type == lime.graphics.RenderContextType.WEBGL) && !Math.isNaN(contextVersion) && contextVersion >= (context.type == lime.graphics.RenderContextType.WEBGL ? 2 : 3));
			#if !flash
			try
			{
				final gl = parent.gl;
				RenderStats.__setContext(Std.string(gl.getParameter(gl.VERSION)), Std.string(gl.getParameter(gl.RENDERER)), Std.string(gl.getParameter(gl.VENDOR)),
					Context3DRenderer.__blendMinMaxSupported, Std.int(gl.getParameter(gl.MAX_TEXTURE_SIZE)));
			}
			catch (_:Dynamic) {}
			#end
		}
		if (Context3DRenderer.__standardDerivativesSupported == null)
		{
			Context3DRenderer.__standardDerivativesSupported = exts.contains("OES_standard_derivatives");
		}
		if (__drawBuffersEXT == null)
		{
			__drawBuffersEXT = exts.contains("EXT_draw_buffers");
		}
		if (__drawBuffersARB == null)
		{
			__drawBuffersARB = exts.contains("ARB_draw_buffers");
		}
		if (__drawBuffersWEBGL == null)
		{
			__drawBuffersWEBGL = exts.contains("WEBGL_draw_buffers");
		}

		if (__bgraExtension == null)
		{
			__bgraExtension = parent.__gl.getExtension("EXT_bgra");

			if (__bgraExtension == null)
			{
				__bgraExtension = parent.__gl.getExtension("EXT_texture_format_BGRA8888");
			}

			if (__bgraExtension == null)
			{
				__bgraExtension = parent.__gl.getExtension("APPLE_texture_format_BGRA8888");
			}

			if (__bgraAsInternalFormat == null)
			{
				// Note: Get rid of this when `ANGLE` is added.
				__bgraAsInternalFormat = #if !ios parent.__context.type == OPENGLES #else false #end;
			}
		}

		parent.__type = OPENGL;
	}

	/**
		Updates the current active shader with cached alpha, color transform,
		bitmap data and other uniform or attribute values. This should be called in advance
		of rendering
	**/
	public function updateShader():Void
	{
		var __currentShader = parent.__currentShader;
		if (__currentShader != null)
		{
			if (__currentShader.__position != null) __currentShader.__position.__useArray = true;
			if (__currentShader.__textureCoord != null) __currentShader.__textureCoord.__useArray = true;
			parent.__context3D.setProgram(__currentShader.program);
			parent.__context3D.__flushProgram();
			parent.__context3D.__flushTextures();
			__currentShader.__update();
		}
	}

	@:noCompletion private function __clearBackBufferGutter():Void
	{
		parent.__gl.clearColor(0, 0, 0, 1);
		parent.__gl.clear(parent.__gl.COLOR_BUFFER_BIT);
	}

	public function __flushUseArray(shader:Shader):Void
	{
		return;
	}

	@:noCompletion private function get_originBottomLeft():Bool
	{
		return true;
	}
}
