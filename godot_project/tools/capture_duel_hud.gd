extends Node

## Capture rapide d'une image réelle de DuelDemo.tscn (fond éclairci + HUD 100 PV + personnages)
## pour inspection visuelle directe par l'agent QA.

func _ready() -> void:
	var scene := load("res://scenes/DuelDemo.tscn") as PackedScene
	var inst := scene.instantiate()
	add_child(inst)

	# Laisser la scène s'initialiser et avancer jusqu'au premier coup de sabre (-5 PV !)
	for _i in range(6):
		await get_tree().process_frame

	# Simuler un impact de sabre (-5 PV sur Zara) pour vérifier visuellement le bandeau 100 -> 95 PV !
	if inst.has_method("_apply_damage"):
		inst._apply_damage("zara", 5, "Coup de sabre")
	if inst.chars.has("leo") and inst.chars.has("zara"):
		inst.chars["leo"].position = Vector3(-1.35, 0.25, 0.0)
		inst.chars["zara"].position = Vector3(1.35, 0.25, 0.0)
		inst.chars["leo"].set_saber_ignited(true)
		inst.chars["zara"].set_saber_ignited(true)
		inst.chars["leo"].set_action("slash_diag_120", true)
		inst.chars["zara"].set_action("block", true)

	for _j in range(18):
		await get_tree().process_frame

	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var out_path := ProjectSettings.globalize_path("res://").path_join("../renders/qa/07_bright_arena_hp_hud.png")
	img.save_png(out_path)
	print("QA_HUD_SAVED:", out_path)
	get_tree().quit()
