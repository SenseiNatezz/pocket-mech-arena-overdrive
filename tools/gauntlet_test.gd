extends Node
## GAUNTLET test (Game.start_gauntlet / next_arena / restart_arena, HUD results, main menu card):
##   godot --headless --path . -- --arena=1 --sector=1 --no-intro --no-rival --temp-save --attach=res://tools/gauntlet_test.gd
## A one-life run through every arena: the build, HP (+GAUNTLET_REPAIR) and kits carry arena to arena, there is
## no RETRY / RETRY BOSS (RESTART = a new run from arena 1), each clear pays a growing streak bonus, dying shows
## the run summary, and the best run is saved.
## -> "GAUNTLET TEST OK (0 failed)"

static var _running := false
var _fails := 0


func _ready() -> void:
	if _running:
		queue_free()
		return
	_running = true
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _arena() -> ScenicArena:
	return get_tree().get_first_node_in_group("arena") as ScenicArena


func _mech() -> Mech:
	return get_tree().get_first_node_in_group("player") as Mech


func _hud() -> Node:
	for n in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if n.has_method("_show_victory"):
			return n
	return null


## Waits for a new arena scene (with its mech and HUD) to be up.
func _wait_arena(old: Node) -> void:
	for i in 600:
		await _frames(1)
		var a := _arena()
		if a and a != old and _mech() and _hud():
			await _frames(5)
			return


func _btn(panel: Control, n: String) -> Button:
	return panel.find_child(n, true, false) as Button


func _title(panel: Control) -> String:
	return (panel.find_child("VBox", true, false).get_child(0) as Label).text


func _run() -> void:
	reparent(get_tree().root)
	process_mode = Node.PROCESS_MODE_ALWAYS
	Controls.ignore_real_input = true
	await _wait_arena(null)
	var best0 := Game.gauntlet_best
	_check("a normal campaign start is not a gauntlet", not Game.gauntlet)

	# --- a new run ---
	var old := _arena()
	Game.start_gauntlet()
	await _wait_arena(old)
	_check("GAUNTLET starts on arena 1, sector 1", Game.gauntlet and Game.arena_index == 0 and Game.campaign_sector == 1)
	_check("...with a fresh run count", Game.gauntlet_cleared == 0 and Game.gauntlet_kills == 0)
	Game.boss_checkpoint = {"arena": Game.arena_index}
	_check("no RETRY BOSS in a gauntlet", not Game.can_retry_boss())
	var hud = _hud()
	_check("pause RESTART says RESTART RUN", _btn(hud._pause_panel, "Btn1").text == "RESTART RUN")

	# --- clear arena 1 with a build and a hurt mech ---
	Upgrades.level = 4
	Upgrades.choosing = false
	Upgrades.pending = 0
	var m := _mech()
	m.hp = m.max_hp * 0.3
	m.repair_charges = 1
	Game.kills = 7
	Game.run_time = 60.0
	var before := Game.run_scrap
	Game.mark_cleared()
	_check("clear 1: run count 1, best >= 1", Game.gauntlet_cleared == 1 and Game.gauntlet_best >= 1)
	_check("clear 1: RUN STREAK bonus paid (+%d)" % roundi(Game.run_scrap - before),
		Game.run_scrap - before >= Game.GAUNTLET_STREAK)
	hud._show_victory()
	await _frames(2)
	_check("win panel: ARENA CLEARED, NEXT ARENA shown", _title(hud._win_panel) == "ARENA CLEARED" and hud._next_btn.visible)
	_check("win panel: no PLAY AGAIN mid-run", not _btn(hud._win_panel, "Btn1").visible)
	_check("win panel shows the run (%s)" % hud._win_stats.text.get_slice("\n", 0), "RUN: 1 / 8" in hud._win_stats.text)
	var scrap1 := Game.gauntlet_scrap
	_check("arena 1's scrap is tallied for the run (%d)" % scrap1, scrap1 > 0)

	# --- on to arena 2: the build, HP and kits carry ---
	old = _arena()
	get_tree().paused = false
	hud._next()
	await _wait_arena(old)
	m = _mech()
	_check("arena 2 is still the gauntlet", Game.gauntlet and Game.arena_index == 1 and Game.campaign_sector == 1)
	_check("level carried (%d)" % Upgrades.level, Upgrades.level == 4)
	var frac := m.hp / m.max_hp
	_check("HP carried + patched (%.2f, want 0.80)" % frac, absf(frac - (0.3 + Game.GAUNTLET_REPAIR)) < 0.03)
	_check("repair kits carried (%d)" % m.repair_charges, m.repair_charges == 1)
	_check("run kills / time keep counting (%d, %.0f s)" % [Game.gauntlet_total_kills(), Game.gauntlet_total_time()],
		Game.gauntlet_total_kills() >= 7 and Game.gauntlet_total_time() >= 60.0)

	# --- die in arena 2 ---
	hud = _hud()
	Game.boss_checkpoint = {"arena": Game.arena_index}
	hud._show_game_over()
	await _frames(2)
	_check("game over: RUN OVER", _title(hud._over_panel) == "RUN OVER")
	_check("game over: NEW RUN, no RETRY BOSS", _btn(hud._over_panel, "Btn0").text == "NEW RUN" and not hud._retry_boss_btn.visible)
	_check("game over: run summary (%s)" % hud._over_stats.text.get_slice("\n", 0), "FELL IN ARENA 2" in hud._over_stats.text
		and "1 / 8 cleared" in hud._over_stats.text)
	_check("the best run is saved", ConfigFile.new().load(Game.save_path) == OK
		and _saved("gauntlet_best") >= 1)

	# --- NEW RUN: back to arena 1 with a fresh mech and build ---
	old = _arena()
	get_tree().paused = false
	hud._restart()
	await _wait_arena(old)
	_check("NEW RUN: arena 1 again, run count 0", Game.gauntlet and Game.arena_index == 0 and Game.gauntlet_cleared == 0)
	_check("NEW RUN: fresh build (level %d)" % Upgrades.level, Upgrades.level < 4)
	_check("NEW RUN: full HP", absf(_mech().hp - _mech().max_hp) < 1.0)

	# --- the last arena: GAUNTLET COMPLETE ---
	hud = _hud()
	var wins := Game.gauntlet_wins
	Game.arena_index = Game.ARENAS.size() - 1
	Game.gauntlet_cleared = Game.ARENAS.size() - 1
	Upgrades.choosing = false
	before = Game.run_scrap
	Game.mark_cleared()
	_check("final clear: a full run counted (%d wins)" % Game.gauntlet_wins, Game.gauntlet_wins == wins + 1
		and Game.gauntlet_best == Game.ARENAS.size())
	_check("final clear: completion bonus paid", Game.run_scrap - before >= Game.GAUNTLET_WIN)
	hud._show_victory()
	await _frames(2)
	_check("final panel: GAUNTLET COMPLETE + NEW RUN, no NEXT", _title(hud._win_panel) == "GAUNTLET COMPLETE"
		and _btn(hud._win_panel, "Btn1").visible and _btn(hud._win_panel, "Btn1").text == "NEW RUN" and not hud._next_btn.visible)
	_check("final panel: ALL ARENAS line", "ALL 8 ARENAS CLEARED" in hud._win_stats.text)

	# --- a normal campaign start is not a gauntlet any more (and has its retries back) ---
	old = _arena()
	get_tree().paused = false
	Game.start_arena(0)
	await _wait_arena(old)
	_check("campaign after a gauntlet: not a gauntlet", not Game.gauntlet)
	Game.boss_checkpoint = {"arena": Game.arena_index}
	_check("...and RETRY BOSS is back", Game.can_retry_boss())
	_check("...and pause says RESTART ARENA", _btn(_hud()._pause_panel, "Btn1").text == "RESTART ARENA")
	Game.to_menu()
	_check("leaving to the menu ends a run", not Game.gauntlet)

	# (put the record back so the temp save doesn't carry the forced 8 / 8 into other suites)
	Game.gauntlet_best = best0
	print("GAUNTLET TEST %s (%d failed)" % ["OK" if _fails == 0 else "FAILED", _fails])
	get_tree().quit(1 if _fails else 0)


func _saved(key: String) -> int:
	var cfg := ConfigFile.new()
	if cfg.load(Game.save_path) != OK:
		return -1
	return int(cfg.get_value("progress", key, -1))


func _check(what: String, ok: bool) -> void:
	print(("  ok  " if ok else "  FAIL ") + what)
	if not ok:
		_fails += 1
