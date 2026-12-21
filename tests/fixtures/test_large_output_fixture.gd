extends SceneTree

## run_headless_tests büyük çıktı fixture'ı: ~200 KB stdout üretir, ardından özet basar.

func _init() -> void:
	for i in range(2000):
		print("bulk %d %s" % [i, "x".repeat(100)])
	print("TESTS passed=7 failed=0")
	print("ALL TESTS PASSED")
	quit()
