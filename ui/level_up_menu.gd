extends CanvasLayer
## Level-up menu (created by the HUD): pauses the game and offers 3 compact upgrade cards from
## Upgrades.roll_choices(). Short, wide cards (icon left, name + description right) under a light shade:
## side by side on landscape screens, one column of wider cards on portrait / narrow ones.
## PLACEMENT: every time it opens it looks at what's on screen (the HUD status card / run info / boss
## bar, the mech, other overlays like the Weapon Range weapon bar + spawn panel) and
## sits in the free band that covers the least of them (preferring the upper half).
## Mouse, touch (tap a card) and keyboard/gamepad (left/right + accept) all work. Several level-ups in
## a row open one after another. Cards ignore presses for a moment after appearing so a held fire
## button / thumb can't pick one by accident. Automated runs (Controls.ignore_real_input) pick the
## first card by themselves.
## Under the cards: REROLL (fresh cards), BANISH (then pick a card: that upgrade is gone for the run)
## and SKIP (no upgrade, a quick repair) - charges per run live in Upgrades. The VX-7 Standard chassis
## deals 4 cards instead of 3 (Upgrades.card_count).

signal closed

const UpgradeIcons := preload("res://ui/upgrade_icons.gd")
const MASTERY_STAR := preload("res://ui/mastery_pips.gd")
const ARM_TIME := 0.35
const CARD_SIZE := Vector2(270, 104)
## Covering the mech counts this many times more than covering other UI.
const MECH_WEIGHT := 3.0


class UpgradeCard:
	extends Button
	var id := &""
	var armed := false
	## Banish mode: the card shows it would be removed for the run.
	var banish := false
	var _hl := 0.0
	var _t := 0.0
	var _desc: Label

	func _init() -> void:
		flat = true
		focus_mode = Control.FOCUS_ALL
		custom_minimum_size = CARD_SIZE
		pivot_offset = CARD_SIZE / 2
		for s in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())
		mouse_entered.connect(func() -> void:
			if armed:
				grab_focus())
		_desc = Label.new()
		_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_desc.position = Vector2(86, 54)
		_desc.size = Vector2(CARD_SIZE.x - 94, 46)
		_desc.add_theme_font_size_override("font_size", 12)
		_desc.add_theme_constant_override("line_spacing", -2)
		_desc.add_theme_color_override("font_color", Color(0.82, 0.88, 0.96))
		_desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_desc)

	## Portrait / narrow screens use wider cards stacked vertically.
	func set_width(w: float) -> void:
		custom_minimum_size = Vector2(w, CARD_SIZE.y)
		pivot_offset = custom_minimum_size / 2
		_desc.size = Vector2(w - 94, 46)

	func setup(upgrade: StringName) -> void:
		id = upgrade
		_desc.text = Upgrades.describe(id)
		queue_redraw()

	## A weapon's Armory art (assets/hq/weapons/<icon>.png) for the EVOLUTION card.
	func _weapon_tex(icon: String) -> Texture2D:
		var path := "res://assets/hq/weapons/%s.png" % icon
		return load(path) if icon != "" and ResourceLoader.exists(path) else null

	func _process(delta: float) -> void:
		_t += delta
		var target := 1.0 if has_focus() or (armed and is_hovered()) else 0.0
		_hl = move_toward(_hl, target, delta * 8.0)
		scale = Vector2.ONE * (1.0 + 0.03 * _hl)
		queue_redraw()

	func _draw() -> void:
		var col := Upgrades.color(id) if not banish else Color(1.0, 0.3, 0.3)
		var r := Rect2(Vector2.ZERO, size)
		# Glow when highlighted.
		if _hl > 0.01:
			for i in 3:
				draw_rect(r.grow(3 + i * 4), Color(col, 0.16 * _hl / (i + 1)), false, 4.0)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.04, 0.06, 0.12, 0.96).lerp(Color(col.darkened(0.75), 0.97), 0.35 + 0.3 * _hl)
		bg.border_color = Color(col, 0.55 + 0.45 * _hl)
		bg.set_border_width_all(2 + int(_hl * 2.0))
		bg.set_corner_radius_all(10)
		draw_style_box(bg, r)
		draw_rect(Rect2(8, 8, 3, size.y - 16), Color(col, 0.7))
		# Icon (left).
		var c := Vector2(46, size.y / 2)
		draw_circle(c, 31, Color(col, 0.12 + 0.08 * sin(_t * 3.0)))
		draw_circle(c, 25, Color(0.02, 0.03, 0.07, 0.9))
		draw_arc(c, 25, 0, TAU, 40, Color(col, 0.9), 2.0, true)
		var font: Font = UiFont.BOLD
		if banish:
			# Big red X over the icon: picking this card banishes it.
			var cx := Vector2(46, size.y / 2)
			draw_line(cx + Vector2(-16, -16), cx + Vector2(16, 16), Color(1.0, 0.35, 0.35, 0.9), 4.0)
			draw_line(cx + Vector2(16, -16), cx + Vector2(-16, 16), Color(1.0, 0.35, 0.35, 0.9), 4.0)
			draw_string(font, Vector2(86, 28), Upgrades.display_name(id), HORIZONTAL_ALIGNMENT_LEFT, size.x - 94, 17,
				Color(1, 0.85, 0.85))
			draw_string(font, Vector2(86, 46), "BANISH FOR THIS RUN", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.45, 0.45))
			return
		if Upgrades.is_evolution(id):
			# EVOLUTION: the weapon's art in a double spinning ring, "EVOLUTION" + "Beam Rifle -> Hyper Beam Rifle".
			var winfo := Game.weapon_info(Game.weapon)
			var tex := _weapon_tex(String(winfo.get("icon", "")))
			draw_arc(c, 30, -_t * 2.5, -_t * 2.5 + PI * 1.3, 24, Color(col, 0.95), 3.0, true)
			draw_arc(c, 34, _t * 1.7, _t * 1.7 + PI * 0.8, 24, Color(col.lightened(0.4), 0.6), 2.0, true)
			if tex:
				var ts := tex.get_size()
				var k := 40.0 / maxf(ts.x, ts.y)
				draw_set_transform(c, -0.6, Vector2.ONE * k)
				draw_texture(tex, -ts / 2.0, Color(1.2, 1.1, 1.25))
				draw_set_transform(Vector2.ZERO)
			for i in 6:
				var a := _t * 1.2 + i * TAU / 6.0
				draw_circle(c + Vector2.from_angle(a) * 30.0, 2.0, Color(col.lightened(0.5), 0.6 + 0.4 * sin(_t * 6.0 + i)))
			draw_string(font, Vector2(86, 28), "EVOLUTION!", HORIZONTAL_ALIGNMENT_LEFT, size.x - 94, 17,
				col.lightened(0.3).lerp(Color.WHITE, 0.3 + 0.3 * sin(_t * 5.0)))
			var line := "%s  >  %s" % [String(winfo.get("name", "")), Upgrades.display_name(id)]
			var fs := 12
			while fs > 7 and font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > size.x - 94:
				fs -= 1
			draw_string(font, Vector2(86, 46), line, HORIZONTAL_ALIGNMENT_LEFT, size.x - 94, fs, Color(1.0, 0.85, 1.0))
			return
		if Upgrades.is_combo(id):
			# COMBO: the two parent icons fused, a rotating gold ring, and "A + B" under the name.
			var needs: Array = Upgrades.COMBOS[id]["needs"]
			UpgradeIcons.draw(self, needs[0], c + Vector2(-8, -3), 10.0, Upgrades.color(needs[0]).lightened(0.25))
			UpgradeIcons.draw(self, needs[1], c + Vector2(8, 4), 10.0, Upgrades.color(needs[1]).lightened(0.25))
			draw_arc(c, 30, _t * 2.0, _t * 2.0 + PI * 1.2, 24, Color(col, 0.9), 2.5, true)
			draw_string(font, Vector2(86, 28), Upgrades.display_name(id), HORIZONTAL_ALIGNMENT_LEFT, size.x - 94, 17, col.lightened(0.3))
			var line := "COMBO: " + Upgrades.combo_parents(id)
			var fs := 11
			while fs > 7 and font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > size.x - 94:
				fs -= 1
			draw_string(font, Vector2(86, 46), line, HORIZONTAL_ALIGNMENT_LEFT, size.x - 94, fs,
				Color(col, 0.75 + 0.25 * sin(_t * 6.0)))
			return
		UpgradeIcons.draw(self, id, c, 15.0, col.lightened(0.25))
		# Name + NEW / level pips (right).
		draw_string(font, Vector2(86, 28), Upgrades.display_name(id), HORIZONTAL_ALIGNMENT_LEFT, size.x - 94, 17,
			Color.WHITE)
		var have := Upgrades.level_of(id)
		var mx := Upgrades.max_level(id)
		if id == Upgrades.FIELD_REPAIR:
			draw_string(font, Vector2(86, 46), "INSTANT", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.5, 1.0, 0.6))
		elif have == 0:
			draw_string(font, Vector2(86, 46), "NEW!", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.45, 1.0, 0.6))
		else:
			for i in mx:
				var p := Vector2(92 + i * 13.0, 42)
				if i < have:
					draw_circle(p, 4.0, col)
				elif i == have:
					draw_circle(p, 4.0, Color(col.lightened(0.5), 0.5 + 0.5 * sin(_t * 8.0)))
				else:
					draw_arc(p, 3.5, 0, TAU, 16, Color(1, 1, 1, 0.3), 1.5, true)
		# The weapon's EVOLUTION catalyst says so (right end of the pip row).
		if id == Upgrades.evolve_catalyst() and not Upgrades.is_evolved():
			var tag := "EVOLVES WEAPON"
			var ev := Upgrades.EVOLVE_COLOR
			var tw := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
			var tx := size.x - 10.0 - tw
			if tx > 92.0 + mx * 13.0:
				MASTERY_STAR.draw_star(self, Vector2(tx - 8.0, 42.0), 4.0, ev)
				draw_string(font, Vector2(tx, 46), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(ev, 0.75 + 0.25 * sin(_t * 5.0)))


var _root: Control
var _box: VBoxContainer
var _title: Label
var _sub: Label
## Horizontal on landscape screens, vertical (stacked cards) on portrait / narrow ones.
var _row: BoxContainer
var _stacked := false
var _cards: Array[UpgradeCard] = []
var _arm_t := 0.0
var _auto_t := -1.0
var _reroll_btn: TitleButton
var _banish_btn: TitleButton
var _skip_btn: TitleButton
var _hint: Label
var _banish_mode := false


func _ready() -> void:
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.02, 0.06, 0.3)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(shade)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 5)
	_root.add_child(_box)
	# One header line: LEVEL UP!  LEVEL 2 - choose an upgrade.
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 14)
	_box.add_child(head)
	_title = _label("LEVEL UP!", 24, Color(0.45, 1.0, 0.8))
	UiFont.display_label(_title, 26, Color(0.45, 1.0, 0.8), Color(0.05, 0.45, 0.35))
	head.add_child(_title)
	_sub = _label("", 15, Color(0.8, 0.9, 1.0))
	head.add_child(_sub)
	_row = BoxContainer.new()
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 12)
	_box.add_child(_row)
	for i in 4:
		var card := UpgradeCard.new()
		card.pressed.connect(_on_card_pressed.bind(card))
		_row.add_child(card)
		_cards.append(card)
	var tools := HBoxContainer.new()
	tools.alignment = BoxContainer.ALIGNMENT_CENTER
	tools.add_theme_constant_override("separation", 10)
	_box.add_child(tools)
	_reroll_btn = _tool_btn(tools, _on_reroll)
	_banish_btn = _tool_btn(tools, _on_banish)
	_skip_btn = _tool_btn(tools, _on_skip)
	_hint = _label("", 11, Color(1, 1, 1, 0.5))
	_box.add_child(_hint)
	Upgrades.level_up_ready.connect(open)
	# Rotating the phone while the menu is up re-fits it (column vs row) and re-places it.
	get_viewport().size_changed.connect(_on_screen_changed, CONNECT_DEFERRED)
	var layout := get_node_or_null("/root/Layout")
	if layout:
		layout.changed.connect(func(_p: bool) -> void: _on_screen_changed())
	if Upgrades.pending > 0:
		open.call_deferred()


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 7)
	return l


func _tool_btn(parent: Control, action: Callable) -> TitleButton:
	var b := TitleButton.new("", Vector2(190, 36))
	b.pressed.connect(func() -> void:
		if _arm_t <= 0.0:
			action.call())
	parent.add_child(b)
	return b


## REROLL / BANISH / SKIP labels (with charges left), dimmed when empty; the hint line under them.
func _refresh_tools() -> void:
	_reroll_btn.label_text = "Reroll (%d)" % Upgrades.rerolls
	_banish_btn.label_text = "Cancel banish" if _banish_mode else "Banish (%d)" % Upgrades.banishes
	_skip_btn.label_text = "Skip (+%d HP)" % roundi(Upgrades.SKIP_REPAIR)
	_reroll_btn.modulate.a = 1.0 if Upgrades.rerolls > 0 else 0.4
	_banish_btn.modulate.a = 1.0 if Upgrades.banishes > 0 or _banish_mode else 0.4
	for b in [_reroll_btn, _banish_btn, _skip_btn]:
		b.queue_redraw()
	for c in _cards:
		c.banish = _banish_mode and c.id != Upgrades.FIELD_REPAIR
		c.queue_redraw()
	_hint.text = "BANISH: pick the upgrade you never want to see again this run" if _banish_mode \
		else "Click / tap a card   -   Arrows + Enter   -   D-pad + A"
	_hint.add_theme_color_override("font_color", Color(1.0, 0.5, 0.5) if _banish_mode else Color(1, 1, 1, 0.5))


func _on_reroll() -> void:
	if Upgrades.use_reroll():
		_banish_mode = false
		Sfx.play(&"select", -6.0)
		_deal()
	else:
		Sfx.play(&"deny", -8.0)


func _on_banish() -> void:
	if not _banish_mode and Upgrades.banishes <= 0:
		Sfx.play(&"deny", -8.0)
		return
	_banish_mode = not _banish_mode
	_refresh_tools()


func _on_skip() -> void:
	_banish_mode = false
	Upgrades.skip()
	Sfx.play(&"repair", -6.0)
	if Upgrades.pending > 0:
		_deal()
	else:
		close()


func is_open() -> bool:
	return visible


## BREATHING ROOM: after the menu closes, the next level-up waits LEVELUP_GAP seconds of fighting (levels
## earned meanwhile bank up and come in one menu - "N more after this"). Free picks and a cleared field
## (no robots left - a sector / wave just ended) open it straight away.
const LEVELUP_GAP := 5.0
var _gap := 0.0
var _waiting := false


func open() -> void:
	if Upgrades.pending <= 0:
		return
	if visible:
		return
	if _gap > 0.0 and Upgrades.bonus_picks <= 0 and not get_tree().get_nodes_in_group("enemies").is_empty():
		_waiting = true
		return
	_waiting = false
	var mech := get_tree().get_first_node_in_group("player") as Mech
	if mech == null or mech.dead:
		return
	Upgrades.choosing = true
	get_tree().paused = true
	visible = true
	_deal()


## Shows a fresh set of 3 (or 4) cards (animated in).
func _deal() -> void:
	var choices := Upgrades.roll_choices(Upgrades.card_count())
	for i in _cards.size():
		_cards[i].visible = i < choices.size()
	_fit_to_screen()
	var more := "   (%d more after this)" % (Upgrades.pending - 1) if Upgrades.pending > 1 else ""
	if Upgrades.bonus_picks > 0:
		# Free pick (Hangar Head Start, Endless boss kill): not a level.
		_title.text = Upgrades.bonus_title
		_title.add_theme_color_override("font_color", Color(1.0, 0.8, 0.3))
		_sub.text = "free upgrade   -   choose one%s" % more
	else:
		_title.text = "LEVEL UP!"
		_title.add_theme_color_override("font_color", Color(0.45, 1.0, 0.8))
		_sub.text = "LEVEL %d   -   choose an upgrade%s" % [Upgrades.level - Upgrades.pending + 1, more]
	_arm_t = ARM_TIME
	for i in _cards.size():
		var card := _cards[i]
		card.visible = i < choices.size()
		if not card.visible:
			continue
		card.setup(choices[i])
		card.armed = false
		card.modulate.a = 0.0
		var tw := card.create_tween().set_parallel()
		tw.tween_property(card, "modulate:a", 1.0, 0.2).set_delay(i * 0.07)
		if not _stacked:  # (a stacked column owns the cards' y, so those only fade in)
			tw.tween_property(card, "position:y", 0.0, 0.25).from(24.0).set_delay(i * 0.07) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_refresh_tools()
	_place()
	_title.pivot_offset = _title.size / 2
	_title.scale = Vector2(1.25, 1.25)
	_title.create_tween().tween_property(_title, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK)
	_auto_t = 0.5 if Controls.ignore_real_input else -1.0


# --- placement ------------------------------------------------------------------------------------------

func _on_screen_changed() -> void:
	if visible:
		_fit_to_screen()
		_place()


## Landscape: 3 cards side by side. Portrait (or too narrow for 3 across): one column of wider cards.
func _fit_to_screen() -> void:
	var vp := get_viewport().get_visible_rect().size
	var n := 0
	for c in _cards:
		n += 1 if c.visible else 0
	_stacked = vp.x < vp.y or vp.x < CARD_SIZE.x * n + 12 * (n - 1) + 32
	_row.vertical = _stacked
	_row.add_theme_constant_override("separation", 10 if _stacked else 12)
	var w := minf(460.0, vp.x - 48.0) if _stacked else CARD_SIZE.x
	for c in _cards:
		c.set_width(w)
	_row.reset_size()
	_box.reset_size()


## Puts the menu (centred horizontally) at the height where it covers the least of what's on screen.
func _place() -> void:
	var vp := get_viewport().get_visible_rect().size
	var size := _box.get_combined_minimum_size()
	_box.size = size
	var x := roundf(vp.x / 2 - size.x / 2)
	var reserved := _reserved_rects(vp)
	var best_y := 8.0
	var best_score := INF
	var prefer := vp.y * 0.3
	var y := 8.0
	while y <= vp.y - size.y - 8.0:
		var r := Rect2(x, y, size.x, size.y)
		var score := 0.0
		for item: Array in reserved:
			var hit := r.intersection(item[0])
			score += hit.get_area() * item[1]
		# Ties (e.g. several spots covering nothing) go to the one nearest the upper third.
		score += absf(y + size.y / 2 - prefer) * 0.01
		if score < best_score:
			best_score = score
			best_y = y
		y += 4.0
	_box.position = Vector2(x, best_y)


## [rect, weight] for everything the menu should avoid, in screen coordinates.
func _reserved_rects(vp: Vector2) -> Array:
	var out := []
	var touch := Controls.device == Controls.Device.TOUCH
	# HUD: status card (top-left) and run info (top-right).
	out.append([Rect2(0, 0, 392, 124 if touch else 132), 1.0])
	out.append([Rect2(vp.x - 440, 108 if touch else 0, 440, 56 if touch else 62), 1.0])
	var hud := get_parent()
	if hud and is_instance_valid(hud.get("boss")) and not hud.boss.dead and hud.has_method("boss_bar_rect"):
		var bar: Rect2 = hud.boss_bar_rect()
		out.append([bar.grow_individual(0, 26, 0, 8), 1.0])
	# The mech.
	var mech := get_tree().get_first_node_in_group("player") as Node2D
	if mech:
		var p := mech.get_global_transform_with_canvas().origin
		out.append([Rect2(p - Vector2(80, 80), Vector2(160, 160)), MECH_WEIGHT])
	# Visible controls on other overlay layers (the Weapon Range weapon bar + spawn panel, ...).
	for layer_node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		var cl := layer_node as CanvasLayer
		# (Touch sticks / buttons hide themselves while the game is paused, i.e. while this menu is up.)
		if cl == self or cl == hud or not cl.visible or cl.name == "TouchControls":
			continue
		for c in cl.find_children("*", "Control", true, false):
			var ctrl := c as Control
			if not ctrl.is_visible_in_tree() or ctrl.modulate.a < 0.05:
				continue
			var r := ctrl.get_global_rect()
			if r.size.x >= vp.x * 0.9 and r.size.y >= vp.y * 0.9:
				continue  # full-screen roots
			if ctrl is Label and (ctrl as Label).text.is_empty():
				continue
			out.append([r, 1.0])
	return out


func _process(delta: float) -> void:
	if not visible:
		if not get_tree().paused:
			_gap = maxf(_gap - delta, 0.0)
			if _waiting and (_gap <= 0.0 or get_tree().get_nodes_in_group("enemies").is_empty()):
				open()
		return
	if _arm_t > 0.0:
		_arm_t -= delta
		if _arm_t <= 0.0:
			for c in _cards:
				c.armed = true
			_cards[0].grab_focus()
	if _auto_t > 0.0:
		_auto_t -= delta
		if _auto_t <= 0.0:
			pick(_cards[0].id)


func _on_card_pressed(card: UpgradeCard) -> void:
	if not card.armed:
		return
	if _banish_mode:
		if Upgrades.banish(card.id):
			_banish_mode = false
			Sfx.play(&"explode", -12.0, 0.0)
			_deal()
		return
	pick(card.id)


## Takes an upgrade, then deals the next set of cards or closes.
func pick(id: StringName) -> void:
	Upgrades.apply(id)
	Sfx.play(&"shield", -4.0, 0.0)
	if Upgrades.pending > 0:
		_deal()
	else:
		close()


func close() -> void:
	_banish_mode = false
	_gap = LEVELUP_GAP
	visible = false
	Upgrades.choosing = false
	get_tree().paused = false
	var mech := get_tree().get_first_node_in_group("player") as Mech
	if mech:
		mech.grant_invuln(0.8)
	closed.emit()
