package progress;

/**
 * Saves the progress in the browser's localStorage, as the JSON ProgressJson writes: the same string the Flash
 * build keeps in its SharedObject. Storage can be blocked or full: like the Flash store, the game then goes on without saving.
 * Without a save of its own, it takes the one the Flash version left under Ruffle, on the same site.
 * @spec html5.boot::progress-in-local-storage
 * @spec pwa::ruffle-save-migrated
 */
class LocalStorageProgressStore implements ProgressStore {
	static inline var KEY = "rockfaller.progress";

	/** Ruffle's key for the Flash version's SharedObject "rockfaller", path "/", after the site's host. */
	static inline var RUFFLE_KEY_AFTER_HOST = "//rockfaller";

	/** Anything with localStorage's getItem and setItem. */
	var storage:Dynamic;
	var host:String;

	public function new(?storage:Dynamic, ?host:String) {
		this.storage = storage;
		this.host = host;
	}

	public function load():Progress {
		try {
			var saved = localStorage().getItem(KEY);
			return ProgressJson.decode(saved != null ? saved : flashVersionSave());
		} catch (storageUnavailable:Dynamic) {
			trace("progress not loaded: " + storageUnavailable);
			return Progress.newGame();
		}
	}

	/** The progress the Flash version saved, or null: an unreadable save is left as it is. */
	function flashVersionSave():Null<String> {
		var ruffleSave:String = localStorage().getItem(siteHost() + RUFFLE_KEY_AFTER_HOST);
		if (ruffleSave == null)
			return null;
		try {
			return RuffleSave.progressJson(ruffleSave);
		} catch (unreadable:Dynamic) {
			js.Browser.console.warn("the Flash version's save is unreadable, a new game starts: " + unreadable);
			return null;
		}
	}

	public function save(progress:Progress):Void {
		try {
			localStorage().setItem(KEY, ProgressJson.encode(progress));
		} catch (storageUnavailable:Dynamic) {
			trace("progress not saved: " + storageUnavailable);
		}
	}

	function siteHost():String {
		#if js
		if (host == null)
			host = js.Browser.location.hostname;
		#end
		return host;
	}

	function localStorage():Dynamic {
		#if js
		if (storage == null)
			storage = js.Browser.window.localStorage;
		#end
		return storage;
	}
}
