class_name TestSuiteBase
extends RefCounted
## Lightweight zero-dependency base class for built-in Godot 4.7.2 module & regression tests.

var passed: int = 0
var failed: int = 0
var failures: Array[String] = []


func assert_true(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		failures.append("FAIL: %s" % msg)


func assert_eq(actual: Variant, expected: Variant, msg: String) -> void:
	if actual == expected:
		passed += 1
	else:
		failed += 1
		failures.append("FAIL: %s (expected=%s, actual=%s)" % [msg, str(expected), str(actual)])


func assert_gt(actual: float, threshold: float, msg: String) -> void:
	if actual > threshold:
		passed += 1
	else:
		failed += 1
		failures.append("FAIL: %s (expected > %s, actual=%s)" % [msg, str(threshold), str(actual)])


static func drain_audio(tree: SceneTree) -> void:
	# Movie and fixed-FPS tests can finish before the real-time audio thread
	# releases its final playback buffer. Give both threads a few updates.
	for i in range(8):
		OS.delay_msec(20)
		await tree.process_frame
