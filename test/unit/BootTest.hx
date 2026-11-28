import progress.LocalStorageProgressStore;
import progress.Progress;

/**
 * Checks what the JS build needs to start the game: the progress store and the list of assets to preload.
 * Run: mise run test:unit (test.hxml: utest, compiled to JS, run by Node)
 */
class BootTest extends utest.Test {
	static inline var LAST_LEVEL = 180;
	static inline var HOST = "rockfaller.cmnemoi.com";
	/** Where Ruffle keeps the Flash version's SharedObject "rockfaller", path "/". */
	static inline var RUFFLE_KEY = "rockfaller.cmnemoi.com//rockfaller";
	/** A save file (LSO, AMF3) as Ruffle writes it, in base64: level 1 won with 4800 points. */
	static inline var RUFFLE_SAVE_LEVEL_1_WON = "AL8AAACYVENTTwAEAAAAAAAKcm9ja2ZhbGxlcgAAAAMRcHJvZ3Jlc3MGgWN7ImludmVudG9yeSI6eyJwaWNrYXhlcyI6MSwibG9vdHMiOnt9fSwidHV0b3JpYWxzU2VlbiI6WzFdLCJ1bmxvY2tlZExldmVsIjoyLCJiZXN0U2NvcmVzIjp7IjEiOjQ4MDB9LCJ2ZXJzaW9uIjoxfQA=";

	/** @spec html5.boot::progress-in-local-storage */
	function testSavedProgressComesBackOnTheNextVisit() {
		var storage = new FakeStorage();
		new LocalStorageProgressStore(storage).save(Progress.newGame().recordVictory(1, 4800, LAST_LEVEL));

		var loaded = new LocalStorageProgressStore(storage).load();

		check(loaded.unlockedLevel == 2 && loaded.bestScore(1) == 4800, "a won level 1 comes back: level 2 unlocked, best score 4800");
	}

	/** @spec html5.boot::progress-in-local-storage */
	function testWithNothingSavedANewGameStarts() {
		var loaded = new LocalStorageProgressStore(new FakeStorage()).load();

		check(loaded.unlockedLevel == 1, "with nothing saved, a new game starts at level 1");
	}

	/** @spec html5.boot::progress-in-local-storage: like the Flash store, the game goes on without saving */
	function testUnavailableStorageStartsANewGameAndSavesNothing() {
		var store = new LocalStorageProgressStore(new FakeStorage(true));

		var loaded = store.load();
		store.save(loaded);

		check(loaded.unlockedLevel == 1, "unavailable storage starts a new game, and saving does not fail");
	}

	/** @spec pwa::ruffle-save-migrated */
	function testAFlashPlayersSaveIsKeptWhenTheyFirstPlayThePixiVersion() {
		var storage = new FakeStorage();
		storage.setItem(RUFFLE_KEY, RUFFLE_SAVE_LEVEL_1_WON);

		var loaded = new LocalStorageProgressStore(storage, HOST).load();

		check(loaded.unlockedLevel == 2 && loaded.bestScore(1) == 4800, "the Flash version's save comes back: level 2 unlocked, best score 4800");
	}

	/** @spec pwa::ruffle-save-migrated */
	function testThePixiSaveWinsOverTheFlashOne() {
		var storage = new FakeStorage();
		storage.setItem(RUFFLE_KEY, RUFFLE_SAVE_LEVEL_1_WON);
		new LocalStorageProgressStore(storage, HOST).save(Progress.newGame());

		var loaded = new LocalStorageProgressStore(storage, HOST).load();

		check(loaded.unlockedLevel == 1, "the PixiJS save wins: level 1 only");
	}

	/** @spec pwa::ruffle-save-migrated */
	function testAnUnreadableFlashSaveStartsANewGameAndStaysUntouched() {
		var storage = new FakeStorage();
		storage.setItem(RUFFLE_KEY, "AL8AAAAATENTTw==");

		var loaded = new LocalStorageProgressStore(storage, HOST).load();

		check(loaded.unlockedLevel == 1, "an unreadable Flash save starts a new game");
		check(storage.getItem(RUFFLE_KEY) == "AL8AAAAATENTTw==", "the unreadable Flash save stays as it was");
	}

	/** @spec html5.boot::everything-preloaded */
	function testTheManifestListsTheGameImagesWithTheirIds() {
		var images = [for (image in AssetManifest.IMAGES) image.id];

		check(images.indexOf("design.png") >= 0 && images.indexOf("worlds/worldMagma.png") >= 0, "design.png and worlds/worldMagma.png are listed by their ids");
		check(AssetManifest.TEXTS.indexOf("worlds/worldMagma.meta.json") >= 0, "worldMagma's meta.json is listed");
	}

	/** @spec html5.boot::everything-preloaded: pixels cost 16 MB per 2048 px atlas, ButtonLevel only reads the level paths' */
	function testOnlyTheLevelPathImagesKeepTheirPixels() {
		var kept = [for (image in AssetManifest.IMAGES) if (image.keepPixels) image.id];
		kept.sort(Reflect.compare);

		check(kept.join(",") == "levels.png,levels2.png", "only levels.png and levels2.png keep their pixels (got " + kept + ")");
	}

	/** @spec html5.boot::everything-preloaded */
	function testTheManifestListsTheSoundsTheBankAsksFor() {
		check(AssetManifest.SOUNDS.length == 81 && AssetManifest.SOUNDS.indexOf("Rockfaller_WIN.mp3") >= 0, "the 81 sounds are listed by file name (got " + AssetManifest.SOUNDS.length + ")");
	}

	static function check(condition:Bool, expectation:String, ?pos:haxe.PosInfos) {
		utest.Assert.isTrue(condition, expectation, pos);
	}
}

/** localStorage, in memory; unavailable, every call throws like a browser with storage blocked. */
private class FakeStorage {
	var items = new Map<String, String>();
	var unavailable:Bool;

	public function new(unavailable = false) {
		this.unavailable = unavailable;
	}

	public function getItem(key:String):String {
		if (unavailable) throw "SecurityError: storage is blocked";
		return items.exists(key) ? items.get(key) : null;
	}

	public function setItem(key:String, value:String):Void {
		if (unavailable) throw "SecurityError: storage is blocked";
		items.set(key, value);
	}
}
