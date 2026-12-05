extends Node
## GAUNTLET preview captures (results screens of a one-life run):
##   godot --path . --audio-driver Dummy -- --arena=1 --sector=1 --no-intro --no-rival --temp-save \
##       --attach=res://tools/gauntlet_shots.gd --gauntlet-shot=PATH [--gauntlet-win]
## Starts a gauntlet, fakes a run 3 arenas deep (level, kills, time), then shows RUN OVER (or, with
## --gauntlet-win, the ARENA CLEARED panel mid-run) and saves a screenshot to PATH.

static var _running := false


func _ready() -> void:
	if _running:
		queue_free()
		return
	_running = true
	_run.call_deferred()


func _hud() -> Node:
	for n in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if n.has_method("_show_victory"):
			return n
	return null


func _run() -> void:
	reparent(get_tree().root)
	process_mode = Node.PROCESS_MODE_ALWAYS
	Controls.ignore_real_input = true
	var path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--gauntlet-shot="):
			path = a.trim_prefix("--gauntlet-shot=")
	await get_tree().create_timer(1.0).timeout
	var old := get_tree().get_first_node_in_group("arena")
	Game.start_gauntlet()
	for i in 600:
		await get_tree().process_frame
		var a := get_tree().get_first_node_in_group("arena")
		if a and a != old and _hud() and get_tree().get_first_node_in_group("player"):
			break
	await get_tree().create_timer(1.5).timeout
	Game.arena_index = 2
	Game.gauntlet_cleared = 2
	Game.gauntlet_kills = 184
	Game.gauntlet_time = 1240.0
	Game.gauntlet_scrap = 3860
	Upgrades.level = 14
	Upgrades.choosing = false
	var hud = _hud()
	if OS.get_cmdline_user_args().has("--gauntlet-win"):
		Game.mark_cleared()
		hud._show_victory()
	else:
		hud._show_game_over()
	await get_tree().create_timer(0.6, true, false, true).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("screenshot saved: ", path)
	get_tree().quit()
