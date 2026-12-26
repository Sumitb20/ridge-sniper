extends Control
## Main menu: Play Green Valley, Campaign world list, Settings (Quality, Touch, Sound), Career summary.

const MissionDataScript := preload("res://scripts/core/mission_data.gd")

var _career_label: Label
var _quality_btn: Button
var _touch_btn: Button
var _sound_btn: Button
var _worlds_panel: PanelContainer
var _armoury_panel: PanelContainer
var _armoury_list: VBoxContainer

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build_ui()
	_refresh_labels()

func _build_ui() -> void:
	# Background gradient-ish panel
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.13, 0.10)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 42)
	margin.add_theme_constant_override("margin_right", 42)
	margin.add_theme_constant_override("margin_top", 32)
	margin.add_theme_constant_override("margin_bottom", 28)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 18)
	margin.add_child(root)

	# Title bar
	var header := HBoxContainer.new()
	root.add_child(header)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_box)

	var title := Label.new()
	title.text = "RIDGE SNIPER"
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", Color(0.88, 0.96, 0.80))
	title_box.add_child(title)

	var sub := Label.new()
	sub.text = "Open-World Tactical Sniper • Android & Desktop"
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", Color(0.62, 0.76, 0.64))
	title_box.add_child(sub)

	_career_label = Label.new()
	_career_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_career_label.add_theme_font_size_override("font_size", 16)
	_career_label.add_theme_color_override("font_color", Color(0.95, 0.84, 0.45))
	header.add_child(_career_label)

	# Content split
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 28)
	root.add_child(split)

	# Left buttons
	var btn_col := VBoxContainer.new()
	btn_col.custom_minimum_size = Vector2(280, 0)
	btn_col.add_theme_constant_override("separation", 14)
	split.add_child(btn_col)

	var play_btn := _make_btn("PLAY GREEN VALLEY", Color(0.22, 0.56, 0.28), 22)
	play_btn.custom_minimum_size = Vector2(0, 62)
	play_btn.pressed.connect(_start_world.bind(0))
	btn_col.add_child(play_btn)

	var armoury_btn := _make_btn("ARMOURY UPGRADES", Color(0.52, 0.38, 0.16), 17)
	armoury_btn.pressed.connect(_toggle_armoury)
	btn_col.add_child(armoury_btn)

	_quality_btn = _make_btn("Quality: Medium", Color(0.20, 0.28, 0.24), 17)
	_quality_btn.pressed.connect(_cycle_quality)
	btn_col.add_child(_quality_btn)

	_touch_btn = _make_btn("Touch Controls: Auto", Color(0.20, 0.28, 0.24), 17)
	_touch_btn.pressed.connect(_toggle_touch)
	btn_col.add_child(_touch_btn)

	_sound_btn = _make_btn("Sound: On", Color(0.20, 0.28, 0.24), 17)
	_sound_btn.pressed.connect(_toggle_sound)
	btn_col.add_child(_sound_btn)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	btn_col.add_child(spacer)

	var quit_btn := _make_btn("Quit", Color(0.36, 0.20, 0.20), 17)
	quit_btn.pressed.connect(func(): get_tree().quit())
	btn_col.add_child(quit_btn)

	# Right campaign list
	_worlds_panel = PanelContainer.new()
	_worlds_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.17, 0.13, 0.92)
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_left = 10
	sb.corner_radius_bottom_right = 10
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	_worlds_panel.add_theme_stylebox_override("panel", sb)
	split.add_child(_worlds_panel)

	var scroll := ScrollContainer.new()
	_worlds_panel.add_child(scroll)

	var world_list := VBoxContainer.new()
	world_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	world_list.add_theme_constant_override("separation", 10)
	scroll.add_child(world_list)

	var camp_hdr := Label.new()
	camp_hdr.text = "CAMPAIGN — 7 WORLDS"
	camp_hdr.add_theme_font_size_override("font_size", 18)
	camp_hdr.add_theme_color_override("font_color", Color(0.82, 0.92, 0.78))
	world_list.add_child(camp_hdr)

	for w in MissionDataScript.WORLDS:
		var card := HBoxContainer.new()
		card.add_theme_constant_override("separation", 12)
		var playable: bool = bool(w.get("playable", false))

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var name_lbl := Label.new()
		name_lbl.text = "%d. %s" % [int(w["id"]) + 1, String(w["name"])]
		name_lbl.add_theme_font_size_override("font_size", 18)
		name_lbl.add_theme_color_override("font_color", Color.WHITE if playable else Color(0.55, 0.60, 0.56))
		info.add_child(name_lbl)

		var goal_lbl := Label.new()
		goal_lbl.text = String(w["goal"])
		goal_lbl.add_theme_font_size_override("font_size", 13)
		goal_lbl.add_theme_color_override("font_color", Color(0.70, 0.80, 0.70) if playable else Color(0.45, 0.50, 0.46))
		info.add_child(goal_lbl)
		card.add_child(info)

		var stars := int(GameState.best_stars.get(str(w["id"]), 0))
		var star_lbl := Label.new()
		star_lbl.text = "★".repeat(stars) + "☆".repeat(3 - stars) if playable else "LOCKED"
		star_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.25) if playable else Color(0.5, 0.5, 0.5))
		card.add_child(star_lbl)

		if playable:
			var b := _make_btn("Deploy", Color(0.24, 0.48, 0.28), 15)
			b.custom_minimum_size = Vector2(96, 40)
			b.pressed.connect(_start_world.bind(int(w["id"])))
			card.add_child(b)

		world_list.add_child(card)

	# Armoury overlay panel (toggled from left button)
	_armoury_panel = PanelContainer.new()
	_armoury_panel.visible = false
	_armoury_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var asb := StyleBoxFlat.new()
	asb.bg_color = Color(0.13, 0.15, 0.11, 0.96)
	asb.corner_radius_top_left = 10; asb.corner_radius_top_right = 10
	asb.corner_radius_bottom_left = 10; asb.corner_radius_bottom_right = 10
	asb.content_margin_left = 18; asb.content_margin_right = 18
	asb.content_margin_top = 14; asb.content_margin_bottom = 14
	_armoury_panel.add_theme_stylebox_override("panel", asb)
	split.add_child(_armoury_panel)

	var ascroll := ScrollContainer.new()
	_armoury_panel.add_child(ascroll)
	_armoury_list = VBoxContainer.new()
	_armoury_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_armoury_list.add_theme_constant_override("separation", 10)
	ascroll.add_child(_armoury_list)
	_rebuild_armoury()

func _make_btn(text: String, bg: Color, font_size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 48)
	b.add_theme_font_size_override("font_size", font_size)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = 8
	sb.corner_radius_top_right = 8
	sb.corner_radius_bottom_left = 8
	sb.corner_radius_bottom_right = 8
	b.add_theme_stylebox_override("normal", sb)
	return b

func _refresh_labels() -> void:
	_career_label.text = "%s  •  %d Credits  •  %d XP" % [GameState.get_rank_title(), GameState.credits, GameState.xp]
	var q_names := ["Low", "Medium", "High"]
	_quality_btn.text = "Quality: " + q_names[clampi(GameState.quality, 0, 2)]
	_touch_btn.text = "Touch Controls: " + ("On" if GameState.force_touch_controls else "Auto")
	_sound_btn.text = "Sound: " + ("On" if GameState.sound_enabled else "Off")

func _cycle_quality() -> void:
	GameState.set_quality((GameState.quality + 1) % 3)
	_refresh_labels()

func _toggle_touch() -> void:
	GameState.force_touch_controls = not GameState.force_touch_controls
	GameState.save_profile()
	_refresh_labels()

func _toggle_sound() -> void:
	GameState.sound_enabled = not GameState.sound_enabled
	GameState.save_profile()
	_refresh_labels()

func _toggle_armoury() -> void:
	var show_arm := not _armoury_panel.visible
	_armoury_panel.visible = show_arm
	_worlds_panel.visible = not show_arm
	if show_arm:
		_rebuild_armoury()

func _rebuild_armoury() -> void:
	for c in _armoury_list.get_children():
		c.queue_free()
	var hdr := Label.new()
	hdr.text = "ARMOURY — SPEND CREDITS (%d)" % GameState.credits
	hdr.add_theme_font_size_override("font_size", 18)
	hdr.add_theme_color_override("font_color", Color(1.0, 0.86, 0.42))
	_armoury_list.add_child(hdr)

	for d in GameState.UPGRADE_DEFS:
		var uid := String(d["id"])
		var lvl := GameState.get_upgrade_level(uid)
		var max_lvl := int(d["max"])
		var cost := GameState.get_upgrade_cost(uid)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var name_l := Label.new()
		name_l.text = "%s  (Lv %d / %d)" % [String(d["name"]), lvl, max_lvl]
		name_l.add_theme_font_size_override("font_size", 16)
		info.add_child(name_l)
		var desc_l := Label.new()
		desc_l.text = String(d["desc"])
		desc_l.add_theme_font_size_override("font_size", 13)
		desc_l.add_theme_color_override("font_color", Color(0.72, 0.78, 0.72))
		info.add_child(desc_l)
		row.add_child(info)

		var buy_b := _make_btn("MAXED" if lvl >= max_lvl else ("%d cr" % cost), Color(0.24, 0.50, 0.28) if lvl < max_lvl else Color(0.28, 0.28, 0.28), 14)
		buy_b.custom_minimum_size = Vector2(96, 38)
		buy_b.disabled = lvl >= max_lvl or GameState.credits < cost
		buy_b.pressed.connect(func():
			if GameState.buy_upgrade(uid):
				SFX.play("pickup", -2.0)
				_refresh_labels()
				_rebuild_armoury()
		)
		row.add_child(buy_b)
		_armoury_list.add_child(row)

func _start_world(world_id: int) -> void:
	GameState.current_world_id = world_id
	get_tree().change_scene_to_file("res://scenes/world.tscn")

