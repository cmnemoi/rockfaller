/** The game's unit tests: mise run test:unit (test.hxml). */
class TestMain {
	static function main() {
		utest.UTest.run([new ProtocolTest(), new ProgressTest(), new BootTest()]);
	}
}
