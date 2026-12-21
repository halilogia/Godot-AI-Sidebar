extends SceneTree

## run_headless_tests timeout fixture'ı: uzun süre çalışıp zaman aşımına uğraması beklenir.

func _init() -> void:
	print("TIMEOUT_FIXTURE_STARTED")
	OS.delay_msec(10000)
	quit()
