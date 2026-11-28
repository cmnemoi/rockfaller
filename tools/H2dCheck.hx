package tools;

import h2d.Bitmap;
import h2d.RenderContext;
import h2d.RenderContext.DrawCommand;
import h2d.Scene;
import h2d.Sprite;
import h2d.SpriteBatch;
import h2d.Tile;
import hxd.Event.EventKind;

/**
 * The h2d layer's checks that need mt (the colorize of ButtonWorld, HParticle's bounds): the others live with the
 * layer, in cmnemoi/h3d (tests/H2dTest.hx). These move to the mt repository with mt (docs/specs/packaging.md).
 * Run: mise run html5:check:h2d (compiled to JS: an Int left unset is null there, as in the browser)
 */
class H2dCheck {
	static function main() {
		theColorizeMatrixOfTheGameGivesTheFlashColorizeFilter();
		particleBoundsContainLikeFlash();
		trace("PASS");
	}

	/** @spec html5.h2d.color::color-like-fork-shader: the world rollover of ButtonWorld */
	static function theColorizeMatrixOfTheGameGivesTheFlashColorizeFilter() {
		var scene = new Scene();
		var bitmap = new Bitmap(atlasTile().sub(0, 0, 8, 8), scene);
		bitmap.colorMatrix = mt.deepnight.Color.getColorizeMatrixH2d(0xECB96C, 0.5, 0.5);

		var matrix = render(scene)[0].colorMatrix;

		// The rows of mt.deepnight.Color.getColorizeFilter(0xECB96C, 0.5, 0.5), the Flash version of the same effect.
		var r = 0.5 * 0xEC / 255, g = 0.5 * 0xB9 / 255, b = 0.5 * 0x6C / 255;
		check(sameMatrix(matrix, [
			0.5 + r, r, r, 0, 0,
			g, 0.5 + g, g, 0, 0,
			b, b, 0.5 + b, 0, 0,
			0, 0, 0, 1, 0,
		]), "the colorize matrix gives the rows of the Flash colorize filter (got " + matrix + ")");
	}

	/** A font drawn by hand: A is 6 px wide, B 7, the space 3, é 6; lines are 10 px high. */
	static function testFont():h2d.Font {
		var font = @:privateAccess new h2d.Font("test", 10);
		@:privateAccess font.lineHeight = 10;
		@:privateAccess font.tile = atlasTile();
		var glyphs:Map<Int, h2d.Font.FontChar> = @:privateAccess font.glyphs;
		glyphs.set("A".code, new h2d.Font.FontChar(atlasTile().sub(0, 0, 5, 8), 6));
		glyphs.set("B".code, new h2d.Font.FontChar(atlasTile().sub(8, 0, 6, 8), 7));
		glyphs.set(" ".code, new h2d.Font.FontChar(atlasTile().sub(16, 0, 2, 8), 3));
		glyphs.set(0xE9, new h2d.Font.FontChar(atlasTile().sub(24, 0, 5, 8), 6));
		return font;
	}

	static function textIn(scene:Scene, text:String):h2d.Text {
		var shown = new h2d.Text(testFont(), scene);
		shown.text = text;
		return shown;
	}

	static function glyphsDrawn(scene:Scene):String {
		return [for (command in render(scene)) command.cutX + "@" + command.tx + "," + command.ty].join(" ");
	}

	/** An interactive of 50 x 30 px at (100, 100), and what it was told. */
	static function interactiveIn(parent:Sprite, ?x = 100.0, ?y = 100.0):{interactive:h2d.Interactive, heard:Array<String>} {
		var interactive = new h2d.Interactive(50, 30, parent);
		interactive.setPos(x, y);
		var heard = [];
		interactive.onPush = function(e) heard.push("push");
		interactive.onRelease = function(e) heard.push("release");
		interactive.onClick = function(e) heard.push("click@" + Math.round(e.relX) + "," + Math.round(e.relY));
		interactive.onOver = function(e) heard.push("over");
		interactive.onOut = function(e) heard.push("out");
		return {interactive: interactive, heard: heard};
	}

	/** Sends pointer events to the scene as the stage would, then lets the scene dispatch them, as Process.updateAll does. */
	static function pointer(scene:Scene, kind:hxd.Event.EventKind, x:Float, y:Float) {
		// A frame of the game loop first: like the fork, the scene only queues events once checkEvents has run.
		render(scene);
		scene.checkEvents();
		@:privateAccess scene.onEvent(new hxd.Event(kind, x, y));
		scene.checkEvents();
	}

	static function click(scene:Scene, x:Float, y:Float) {
		pointer(scene, EPush, x, y);
		pointer(scene, ERelease, x, y);
	}

	/** The transition's black screen of ProcessManager: a black rectangle over the whole stage. */
	static function blackScreenIn(scene:Scene):h2d.Graphics {
		var blackScreen = new h2d.Graphics(scene);
		blackScreen.beginFill(0xFF000000);
		blackScreen.drawRect(0, 0, 640, 768);
		blackScreen.endFill();
		return blackScreen;
	}

	/** flash.geom.Rectangle.contains: the left and top edges are in, the right and bottom edges are out. */
	static function particleBoundsContainLikeFlash() {
		var bounds = new mt.deepnight.HParticle.HParticleBounds(10, 20, 30, 40);

		check(bounds.contains(10, 20) && bounds.contains(39.9, 59.9), "the top-left corner and the inside are in");
		check(!bounds.contains(40, 30) && !bounds.contains(20, 60) && !bounds.contains(9.9, 30), "the right and bottom edges, and what is left of x, are out");
	}

	static function bitmapCutAt(cutX:Int):Bitmap {
		return new Bitmap(atlasTile().sub(cutX, 0, 8, 8));
	}

	static function cutsDrawn(scene:Scene):String {
		return [for (command in render(scene)) command.cutX].join(",");
	}

	static function sameMatrix(matrix:Array<Float>, expected:Array<Float>) {
		if (matrix == null || matrix.length != expected.length) return false;
		for (index in 0...expected.length)
			if (!near(matrix[index], expected[index])) return false;
		return true;
	}

	static function near(value:Float, expected:Float) {
		return Math.abs(value - expected) < 1e-9;
	}

	static function atlasTile():Tile {
		return Tile.fromTexture(new h3d.mat.Texture(64, 64));
	}

	static function render(scene:Scene):Array<DrawCommand> {
		var context = new RenderContext();
		scene.render(context);
		return context.drawn;
	}

	/** How many times the loop runs over one second of screen frames, each frame time off by jitter ms, in turns. */
	static function loopCallsInOneSecond(hertz:Int, jitter:Float):Int {
		var calls = 0;
		var frameMs = 1000 / hertz;
		loopOnFrames([for (frame in 0...hertz) frame * frameMs + (frame % 2 == 0 ? jitter : -jitter)], function() calls++);
		return calls;
	}

	/** Runs the game loop on fake animation frames at the given times, then lets it stop. */
	static function loopOnFrames(frameTimes:Array<Float>, loop:Void->Void) {
		var frames:Array<Float->Void> = [];
		js.Syntax.code("globalThis.window = {0}", {requestAnimationFrame: function(frame) frames.push(frame)});
		hxd.System.setLoop(loop);
		for (time in frameTimes)
			try frames.shift()(time) catch (_:Dynamic) {}
		hxd.System.setLoop(null);
		frames.shift()(frameTimes[frameTimes.length - 1] + 1000); // finds no loop, and stops asking for frames
		js.Syntax.code("delete globalThis.window");
	}

	static function check(condition:Bool, expectation:String) {
		if (!condition)
			throw "FAILED: " + expectation;
	}
}

private class FieldsLeftUnset {
	public var count:Int;
	public var ratio:Float;
	public var shown:Bool;
	public var name:String;

	public function new() {}
}
