package openfl.text;

import lime.text.Font as LimeFont;
import openfl.text._internal.TextEngine;
import openfl.utils.Assets;
import openfl.utils.ByteArray;
import openfl.utils.Future;

/**
	The Font class is used to manage embedded fonts in SWF files. Embedded
	fonts are represented as a subclass of the Font class. The Font class is
	currently useful only to find out information about embedded fonts; you
	cannot alter a font by using this class. You cannot use the Font class to
	load external fonts, or to create an instance of a Font object by itself.
	Use the Font class as an abstract base class.
**/
@:access(openfl.text._internal.TextEngine)
class Font extends LimeFont
{
	/**
		The name of an embedded font.
	**/
	public var fontName(get, set):String;

	/**
		The style of the font. This value can be any of the values defined in the
		FontStyle class.
	**/
	public var fontStyle:FontStyle;

	/**
		The type of the font. This value can be any of the constants defined in
		the FontType class.
	**/
	public var fontType:FontType;

	/**
		Other names for fonts. When a text asks for a font by one of these names, the font on the
		right is used, like `Font.aliases.set("vcr", "assets/fonts/vcr.ttf")`. Native targets only.
	**/
	public static var aliases:Map<String, String> = new Map();

	/**
		Fonts tried, in order, when the font a text asks for cannot be found, before the default
		font is used. Names, file paths and aliases all work. Native targets only.
	**/
	public static var fallbackFonts:Array<String> = [];

	/**
		Font names that were asked for and could not be found, with how many times.
	**/
	public static var missingFonts(default, null):Map<String, Int> = new Map();

	@:noCompletion private static var __fontByName:Map<String, Font> = new Map();
	@:noCompletion private static var __registeredFonts:Array<Font> = new Array();

	@:noCompletion private var __initialized:Bool;

	public function new(name:String = null)
	{
		super(name);
	}

	/**
		Specifies whether to provide a list of the currently available embedded
		fonts.

		@param enumerateDeviceFonts Indicates whether you want to limit the list
									to only the currently available embedded
									fonts. If this is set to `true`
									then a list of all fonts, both device fonts
									and embedded fonts, is returned. If this is
									set to `false` then only a list of
									embedded fonts is returned.
		@return A list of available fonts as an array of Font objects.
	**/
	public static function enumerateFonts(enumerateDeviceFonts:Bool = false):Array<Font>
	{
		#if native
		if (enumerateDeviceFonts)
		{
			TextEngine.initializeDefaultFonts();
			var _allFonts = __registeredFonts.copy();
			var paths:Map<String, Bool> = new Map();
			for (font in _allFonts)
			{
				if (font.__fontPath != null) paths[font.__fontPath] = true;
			}

			__enumerateDeviceFonts(lime.system.System.fontsDirectory, _allFonts, paths);

			#if windows
			__enumerateDeviceFonts(Sys.getEnv("LocalAppData") + "\\Microsoft\\Windows\\Fonts", _allFonts, paths);
			#elseif mac
			__enumerateDeviceFonts(lime.system.System.userDirectory + "/Library/Fonts", _allFonts, paths);
			#elseif linux
			__enumerateDeviceFonts(lime.system.System.userDirectory + "/.local/share/fonts", _allFonts, paths);
			#end

			return _allFonts;
		}
		#end
		return __registeredFonts;
	}

	#if native
	@:noCompletion private static function __enumerateDeviceFonts(directory:String, fonts:Array<Font>, paths:Map<String, Bool>, depth:Int = 0):Void
	{
		if (directory == null || depth > 8 || !sys.FileSystem.exists(directory) || !sys.FileSystem.isDirectory(directory)) return;

		directory = haxe.io.Path.addTrailingSlash(directory);

		for (file in sys.FileSystem.readDirectory(directory))
		{
			var path = directory + file;

			switch (haxe.io.Path.extension(file).toLowerCase())
			{
				case "ttf", "otf", "ttc", "otc":
					if (paths.exists(path)) continue;
					paths[path] = true;

					var font = fromFile(path);
					if (font != null) fonts.push(font);

				default:
					if (sys.FileSystem.exists(path) && sys.FileSystem.isDirectory(path)) __enumerateDeviceFonts(path, fonts, paths, depth + 1);
			}
		}
	}
	#end

	/**
		Creates a new Font from bytes (a haxe.io.Bytes or openfl.utils.ByteArray)
		synchronously. This means that the Font will be returned immediately (if
		supported).

		@param	bytes	A haxe.io.Bytes or openfl.utils.ByteArray instance
		@returns	A new Font if successful, or `null` if unsuccessful
	**/
	public static function fromBytes(bytes:ByteArray):Font
	{
		var font = new Font();

		font.__fromBytes(bytes);

		return #if lime_cffi (font.src != null) ? font : null #else font #end;
	}

	/**
		Creates a new Font from a file path synchronously. This means that the
		Font will be returned immediately (if supported).

		@param	path	A local file path containing a font
		@returns	A new Font if successful, or `null` if unsuccessful
	**/
	public static function fromFile(path:String):Font
	{
		if (path == null) return null;

		var font = new Font();

		font.__fromFile(path);

		return #if lime_cffi (font.src != null) ? font : null #else font #end;
	}

	/**
		Creates a new Font from haxe.io.Bytes or openfl.utils.ByteArray data
		asynchronously. The font decoding will occur in the background.
		Progress, completion and error callbacks will be dispatched in the current
		thread using callbacks attached to a returned Future object.

		@param	bytes	A haxe.io.Bytes or openfl.utils.ByteArray instance
		@returns	A Future Font
	**/
	public static function loadFromBytes(bytes:ByteArray):Future<Font>
	{
		#if (js && html5)
		return LimeFont.loadFromBytes(bytes).then(function(limeFont)
		{
			var font = new Font();
			font.__fromLimeFont(limeFont);

			return Future.withValue(font);
		});
		#else
		return Future.ofWork(fromBytes.bind(bytes));
		#end
	}

	/**
		Creates a new Font from a file path asynchronously. The file
		load and font decoding will occur in the background.
		Progress, completion and error callbacks will be dispatched in the current
		thread using callbacks attached to a returned Future object.

		@param	path	A local file path
		@returns	A Future Font
	**/
	public static function loadFromFile(path:String):Future<Font>
	{
		#if (js && html5)
		return LimeFont.loadFromFile(path).then(function(limeFont)
		{
			var font = new Font();
			font.__fromLimeFont(limeFont);

			return Future.withValue(font);
		});
		#else
		return Future.ofWork(fromFile.bind(path));
		#end
	}

	/**
		Creates a new Font from a font name asynchronously. This feature should work
		for embedded CSS fonts on the HTML5 target, but is not implemented for
		registered OS fonts on native targets currently. The file
		load and font decoding will occur in the background.
		Progress, completion and error callbacks will be dispatched in the current
		thread using callbacks attached to a returned Future object.

		@param	path	A font name
		@returns	A Future Font
	**/
	public static function loadFromName(path:String):Future<Font>
	{
		return LimeFont.loadFromName(path).then(function(limeFont)
		{
			var font = new Font();
			font.__fromLimeFont(limeFont);

			return Future.withValue(font);
		});
	}

	/**
		Registers a font in the global font list.

	**/
	public static function registerFont(font:Dynamic):Void
	{
		var instance:Font = null;

		if (Type.getClass(font) == null)
		{
			instance = cast(Type.createInstance(font, []), Font);
		}
		else
		{
			instance = cast(font, Font);
		}

		if (instance != null)
		{
			/*if (Reflect.hasField (font, "resourceName")) {

				instance.fontName = __ofResource (Reflect.field (font, "resourceName"));

			}*/

			__registeredFonts.push(instance);
			__fontByName[instance.fontName] = instance;
		}
	}

	@:noCompletion private function __fromLimeFont(font:LimeFont):Void
	{
		__copyFrom(font);
	}

	@:noCompletion private function __initialize():Bool
	{
		#if native
		if (!__initialized)
		{
			if (src != null)
			{
				// TODO: How does src get defined without being initialized in Lime?
				if (unitsPerEM == 0) __initializeSource();
				__initialized = true;
			}
			else if (src == null && __fontID != null && Assets.isLocal(__fontID))
			{
				__fromBytes(Assets.getBytes(__fontID));
				__initialized = true;
			}
		}
		#end

		return __initialized;
	}

	// Get & Set Methods
	@:noCompletion private inline function get_fontName():String
	{
		return name;
	}

	@:noCompletion private inline function set_fontName(value:String):String
	{
		return name = value;
	}
}
