class_name GameHUD
extends CanvasLayer
## In-game HUD: crosshair, sniper scope overlay, vitals, ammo, enemies, timer, hitmarker, messages, pause & results.

signal resume_pressed
signal restart_pressed
signal menu_pressed

var touch_controls: TouchControls

var _crosshair: Control
var _scope_overlay: Control
var _hp_bar: ProgressBar
var _armour_bar: ProgressBar
var _ammo_label: Label
var _ordnance_label: Label
var _enemies_label: Label
var _timer_label: Label
var _score_label: Label
var _buffs_label: Label
var _msg_label: Label
var _hitmarker: Label
var _drive_hint: Label
var _pause_panel: PanelContainer
var _end_panel: PanelContainer
var _end_title: Label
var _end_stats: Label
var _msg_timer: float = 0.0
var _hit_timer: float = 0.0

func _ready() -> void:
	layer = 5
	_build_hud()

func attach_player(player: Node3D) -> void:
	touch_controls = TouchControls.new()
	add_child(touch_controls)
	touch_controls.setup(player, func(): _toggle_pause_signal())

	player.connect("vitals_changed", _on_vitals)
	player.connect("scope_changed", _on_scope)
	player.connect("status_message", show_message)
	player.connect("buffs_changed", func(t: String): _buffs_label.text = t)
	player.connect("drive_prompt_changed", _on_drive_prompt)

	var ws: Node = player.get("weapon_system")
	if ws:
		ws.connect("ammo_changed", _on_ammo)
		ws.connect("hit_confirmed", _on_hit)
		ws.connect("ordnance_changed", _on_ordnance)

func _toggle_pause_signal() -> void:
	if _pause_panel.visible:
		resume_pressed.emit()
	else:
		show_pause(true)

func _process(delta: float) -> void:
	if _msg_timer > 0.0:
		_msg_timer -= delta
		if _msg_timer <= 0.0:
			_msg_label.text = ""
	if _hit_timer > 0.0:
		_hit_timer -= delta
		_hitmarker.visible = _hit_timer > 0.0

func update_mission_hud(enemies_alive: int, enemies_total: int, elapsed: float, score: int) -> void:
	_enemies_label.text = "TARGETS: %d / %d" % [enemies_alive, enemies_total]
	var mins := int(elapsed / 60.0)
	var secs := int(elapsed) % 60
	_timer_label.text = "%02d:%02d" % [mins, secs]
	_score_label.text = "SCORE: %d" % score

func show_message(text: String) -> void:
	_msg_label.text = text
	_msg_timer = 3.0

func show_pause(on: bool) -> void:
	_pause_panel.visible = on

func show_end_screen(won: bool, title: String, stats_text: String) -> void:
	_end_panel.visible = true
	_end_title.text = title
	_end_title.add_theme_color_override("font_color", Color(0.45, 0.95, 0.55) if won else Color(1.0, 0.38, 0.32))
	_end_stats.text = stats_text

func _on_vitals(hp: float, max_hp: float, armour: float) -> void:
	_hp_bar.max_value = max_hp
	_hp_bar.value = hp
	_armour_bar.value = armour

func _on_scope(scoped: bool, zoom_level: int) -> void:
	_scope_overlay.visible = scoped
	_crosshair.visible = not scoped
	if scoped:
		show_message("SCOPE %s" % ("8x" if zoom_level == 1 else "4x"))

func _on_ammo(mag: int, reserve: int, weapon_name: String, reloading: bool) -> void:
	_ammo_label.text = "%s  %s" % [weapon_name, "RELOADING..." if reloading else ("%d / %d" % [mag, reserve])]

func _on_ordnance(grenades: int, missiles: int, medkits: int) -> void:
	_ordnance_label.text = "GRN %d   MSL %d   MED %d" % [grenades, missiles, medkits]

func _on_hit(headshot: bool, dist_m: float) -> void:
	_hitmarker.text = "✕ HEADSHOT %dm" % int(dist_m) if headshot else "✕ %dm" % int(dist_m)
	_hitmarker.add_theme_color_override("font_color", Color(1.0, 0.32, 0.25) if headshot else Color(1.0, 0.96, 0.85))
	_hit_timer = 0.55

func _on_drive_prompt(can_drive: bool, driving: bool) -> void:
	if touch_controls:
		touch_controls.set_drive_state(can_drive, driving)
	_drive_hint.text = "Press E to exit vehicle" if driving else ("Press E to drive Jeep" if can_drive else "")

func _build_hud() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Scope overlay
	_scope_overlay = Control.new()
	_scope_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scope_overlay.visible = false
	_scope_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_scope_overlay)

	# Dark vignette bars + crisp crosshair lines
	for rect_info in [
		[0.0, 0.0, 0.24, 1.0],
		[0.76, 0.0, 1.0, 1.0],
		[0.24, 0.0, 0.76, 0.14],
		[0.24, 0.86, 0.76, 1.0],
	]:
		var cr := ColorRect.new()
		cr.color = Color(0.02, 0.03, 0.02, 0.94)
		cr.anchor_left = rect_info[0]; cr.anchor_top = rect_info[1]
		cr.anchor_right = rect_info[2]; cr.anchor_bottom = rect_info[3]
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_scope_overlay.add_child(cr)

	var hline := ColorRect.new()
	hline.color = Color(0.85, 1.0, 0.82, 0.9)
	hline.anchor_left = 0.24; hline.anchor_right = 0.76
	hline.anchor_top = 0.5; hline.anchor_bottom = 0.5
	hline.offset_top = -1; hline.offset_bottom = 1
	hline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scope_overlay.add_child(hline)

	var vline := ColorRect.new()
	vline.color = Color(0.85, 1.0, 0.82, 0.9)
	vline.anchor_left = 0.5; vline.anchor_right = 0.5
	vline.anchor_top = 0.14; vline.anchor_bottom = 0.86
	vline.offset_left = -1; vline.offset_right = 1
	vline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scope_overlay.add_child(vline)

	# Hip-fire crosshair
	_crosshair = Control.new()
	_crosshair.anchor_left = 0.5; _crosshair.anchor_right = 0.5
	_crosshair.anchor_top = 0.5; _crosshair.anchor_bottom = 0.5
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_crosshair)
	var dot := ColorRect.new()
	dot.color = Color(1, 1, 1, 0.9)
	dot.position = Vector2(-2, -2); dot.size = Vector2(4, 4)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.add_child(dot)

	# Hitmarker
	_hitmarker = Label.new()
	_hitmarker.anchor_left = 0.5; _hitmarker.anchor_right = 0.5
	_hitmarker.anchor_top = 0.5; _hitmarker.anchor_bottom = 0.5
	_hitmarker.position = Vector2(-80, 18)
	_hitmarker.custom_minimum_size = Vector2(160, 28)
	_hitmarker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hitmarker.add_theme_font_size_override("font_size", 18)
	_hitmarker.visible = false
	root.add_child(_hitmarker)

	# Top-left mission info
	var tl := VBoxContainer.new()
	tl.position = Vector2(18, 14)
	root.add_child(tl)
	_enemies_label = _make_hud_lbl("TARGETS: 0 / 0", 20, Color(1.0, 0.88, 0.65))
	_timer_label = _make_hud_lbl("00:00", 17, Color.WHITE)
	_score_label = _make_hud_lbl("SCORE: 0", 16, Color(0.75, 0.95, 0.78))
	tl.add_child(_enemies_label)
	tl.add_child(_timer_label)
	tl.add_child(_score_label)

	# Top-center message & drive hint
	_msg_label = _make_hud_lbl("", 18, Color(1.0, 0.95, 0.62))
	_msg_label.anchor_left = 0.5; _msg_label.anchor_right = 0.5
	_msg_label.position = Vector2(-220, 18)
	_msg_label.custom_minimum_size = Vector2(440, 28)
	_msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_msg_label)

	_drive_hint = _make_hud_lbl("", 17, Color(1.0, 0.84, 0.25))
	_drive_hint.anchor_left = 0.5; _drive_hint.anchor_right = 0.5
	_drive_hint.anchor_top = 1.0; _drive_hint.anchor_bottom = 1.0
	_drive_hint.position = Vector2(-180, -140)
	_drive_hint.custom_minimum_size = Vector2(360, 28)
	_drive_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_drive_hint)

	# Bottom-left vitals & ammo (offset up slightly so touch joystick has room on mobile)
	var bl := VBoxContainer.new()
	bl.anchor_top = 1.0; bl.anchor_bottom = 1.0
	bl.position = Vector2(18, -110 if not GameState.is_touch_active() else -296)
	bl.add_theme_constant_override("separation", 5)
	root.add_child(bl)

	_buffs_label = _make_hud_lbl("", 14, Color(0.55, 0.95, 0.95))
	bl.add_child(_buffs_label)

	_hp_bar = ProgressBar.new()
	_hp_bar.custom_minimum_size = Vector2(210, 16)
	_hp_bar.max_value = 100.0; _hp_bar.value = 100.0
	_hp_bar.show_percentage = false
	var hp_fill := StyleBoxFlat.new(); hp_fill.bg_color = Color(0.28, 0.86, 0.36)
	_hp_bar.add_theme_stylebox_override("fill", hp_fill)
	bl.add_child(_hp_bar)

	_armour_bar = ProgressBar.new()
	_armour_bar.custom_minimum_size = Vector2(210, 10)
	_armour_bar.max_value = 100.0; _armour_bar.value = 50.0
	_armour_bar.show_percentage = false
	var ar_fill := StyleBoxFlat.new(); ar_fill.bg_color = Color(0.26, 0.62, 0.98)
	_armour_bar.add_theme_stylebox_override("fill", ar_fill)
	bl.add_child(_armour_bar)

	_ammo_label = _make_hud_lbl("M24 Sniper  5 / 30", 17, Color.WHITE)
	_ordnance_label = _make_hud_lbl("GRN 3   MSL 6   MED 2", 14, Color(0.84, 0.88, 0.82))
	bl.add_child(_ammo_label)
	bl.add_child(_ordnance_label)

	# Pause panel
	_pause_panel = _build_modal("PAUSED", true)
	root.add_child(_pause_panel)

	# End panel
	_end_panel = _build_modal("MISSION COMPLETE", false)
	root.add_child(_end_panel)

func _build_modal(title_text: String, is_pause: bool) -> PanelContainer:
	var p := PanelContainer.new()
	p.visible = false
	p.anchor_left = 0.5; p.anchor_right = 0.5
	p.anchor_top = 0.5; p.anchor_bottom = 0.5
	p.position = Vector2(-190, -145)
	p.custom_minimum_size = Vector2(380, 290)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.12, 0.10, 0.95)
	sb.corner_radius_top_left = 12; sb.corner_radius_top_right = 12
	sb.corner_radius_bottom_left = 12; sb.corner_radius_bottom_right = 12
	sb.content_margin_left = 24; sb.content_margin_right = 24
	sb.content_margin_top = 22; sb.content_margin_bottom = 22
	p.add_theme_stylebox_override("panel", sb)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	p.add_child(vb)

	var t := Label.new()
	t.text = title_text
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 28)
	vb.add_child(t)

	if not is_pause:
		_end_title = t
		_end_stats = Label.new()
		_end_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_end_stats.add_theme_font_size_override("font_size", 16)
		vb.add_child(_end_stats)
	else:
		var res_b := Button.new()
		res_b.text = "RESUME"
		res_b.custom_minimum_size = Vector2(0, 48)
		res_b.pressed.connect(func(): resume_pressed.emit())
		vb.add_child(res_b)

	var retry_b := Button.new()
	retry_b.text = "RESTART MISSION"
	retry_b.custom_minimum_size = Vector2(0, 48)
	retry_b.pressed.connect(func(): restart_pressed.emit())
	vb.add_child(retry_b)

	var menu_b := Button.new()
	menu_b.text = "MAIN MENU"
	menu_b.custom_minimum_size = Vector2(0, 48)
	menu_b.pressed.connect(func(): menu_pressed.emit())
	vb.add_child(menu_b)

	return p

func _make_hud_lbl(txt: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	return l

