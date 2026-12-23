# Run: godot --headless --path <Borda> --script <this file>, then --import.
# Bakes assets/audio/weapons/shots from the recipes in src/audio/weapon_bank.gd.
extends SceneTree

func _init():
	var bank = load("res://src/audio/weapon_bank.gd")
	var folder := ProjectSettings.globalize_path("res://assets/audio/"+bank.FOLDER)
	var failed := 0
	for id in bank.SHOTS:
		for i in 4:
			if bank._shot(id,i).save_to_wav(folder+"%s_shot_%d.wav"%[id,i+1])!=OK: failed += 1
		for i in 2:
			if bank._far(id,i).save_to_wav(folder+"%s_far_%d.wav"%[id,i+1])!=OK: failed += 1
	print("baked ",bank.SHOTS.size()," guns, failed ",failed)
	quit(failed)
