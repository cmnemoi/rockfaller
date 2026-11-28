package progress;

import haxe.io.Bytes;

/**
 * Reads the progress the Flash version saved under Ruffle: Ruffle keeps a SharedObject in localStorage as the
 * base64 of its save file (LSO), whose values are in AMF3. The game writes one string there, "progress", so only
 * strings are read: anything else makes the save unreadable.
 * @spec pwa::ruffle-save-migrated
 */
class RuffleSave {
	static inline var PROGRESS = "progress";
	/** 0x00BF, the file's length, "TCSO" and its 6 fixed bytes. */
	static inline var HEADER_LENGTH = 16;
	/** The AMF version after the SharedObject's name. */
	static inline var AMF_VERSION_LENGTH = 4;
	static inline var AMF3_STRING = 0x06;

	var bytes:Bytes;
	var position:Int;

	/** The progress JSON in a Ruffle save, or an exception if the save is unreadable or has none. */
	public static function progressJson(base64:String):String {
		return new RuffleSave(haxe.crypto.Base64.decode(base64)).readProgress();
	}

	function new(bytes:Bytes) {
		this.bytes = bytes;
		position = HEADER_LENGTH;
	}

	function readProgress():String {
		var nameLength = (readByte() << 8) | readByte();
		position += nameLength + AMF_VERSION_LENGTH;
		while (position < bytes.length) {
			var key = readString();
			if (readByte() != AMF3_STRING)
				throw 'Ruffle save: "$key" is not a string';
			var value = readString();
			if (key == PROGRESS)
				return value;
			position++; // the 0 after each value
		}
		throw "Ruffle save: no progress";
	}

	/** An inline AMF3 string: its length in a U29 whose low bit is 1, then its UTF-8 bytes. */
	function readString():String {
		var header = readU29();
		if (header & 1 == 0)
			throw "Ruffle save: string references are not read";
		var length = header >> 1;
		if (position + length > bytes.length)
			throw "Ruffle save: truncated";
		var text = bytes.getString(position, length);
		position += length;
		return text;
	}

	/** AMF3's variable-length integer: up to 3 bytes of 7 bits, then one of 8. */
	function readU29():Int {
		var value = 0;
		for (_ in 0...3) {
			var byte = readByte();
			if (byte & 0x80 == 0)
				return (value << 7) | byte;
			value = (value << 7) | (byte & 0x7F);
		}
		return (value << 8) | readByte();
	}

	function readByte():Int {
		if (position >= bytes.length)
			throw "Ruffle save: truncated";
		return bytes.get(position++);
	}
}
