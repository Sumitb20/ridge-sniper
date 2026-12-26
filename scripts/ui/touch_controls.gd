class_name TouchControls
extends Control
## Mobile-friendly virtual controls: left move joystick, right-side drag look, and action buttons.

var player: Node3D
var drive_btn: Button

var _move_finger: int = -1
var _move_origin: Vector2 = Vector2.ZERO
var _move_base: Panel
var _move_knob: Panel
var _look_finger: int = -1
var _joy_radius: float = 68.0

func setup(p: Node3D, on_pause: Callable) -> void:
	player = p
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = GameState.is_touch_active()
	_build_joystick()
	_build_buttons(on_pause)

func _build_joystick() -> void:
	_move_base = Panel.new()
	_move_base.custom_minimum_size = Vector2(_joy_radius * 2.0, _joy_radius * 2.0)
	_move_base.size = _move_base.custom_minimum_size
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.14)
	sb.corner_radius_top_left = int(_joy_radius)
	sb.corner_radius_top_right = int(_joy_radius)
	sb.corner_radius_bottom_left = int(_joy_radius)
	sb.corner_radius_bottom_right = int(_joy_radius)
	sb.border_width_left = 2; sb.border_width_right = 2
	sb.border_width_top = 2; sb.border_width_bottom = 2
	sb.border_color = Color(1, 1, 1, 0.35)
	_move_base.add_theme_stylebox_override("panel", sb)
	_move_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_move_base.anchor_left = 0.0; _move_base.anchor_top = 1.0
	_move_base.anchor_right = 0.0; _move_base.anchor_bottom = 1.0
	_move_base.position = Vector2(36, -184)
	add_child(_move_base)

	_move_knob = Panel.new()
	_move_knob.size = Vector2(56, 56)
	var kb := StyleBoxFlat.new()
	kb.bg_color = Color(1, 1, 1, 0.38)
	kb.corner_radius_top_left = 28; kb.corner_radius_top_right = 28
	kb.corner_radius_bottom_left = 28; kb.corner_radius_bottom_right = 28
	_move_knob.add_theme_stylebox_override("panel", kb)
	_move_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_move_knob.position = Vector2(_joy_radius - 28, _joy_radius - 28)
	_move_base.add_child(_move_knob)

func _build_buttons(on_pause: Callable) -> void:
	# Pause top-right
	var pause_b := _make_btn("II", Vector2(-78, 18), Vector2(58, 48), Color(0.15, 0.18, 0.16, 0.72), true)
	pause_b.pressed.connect(on_pause)

	# Fire button (big, bottom-right)
	var fire_b := _make_btn("FIRE", Vector2(-132, -142), Vector2(106, 106), Color(0.85, 0.24, 0.18, 0.78), false)
	fire_b.button_down.connect(func():
		if player:
			player.set("touch_fire_held", true)
			player.call("trigger_fire_pressed")
	)
	fire_b.button_up.connect(func():
		if player:
			player.set("touch_fire_held", false)
	)

	var scope_b := _make_btn("SCOPE", Vector2(-232, -128), Vector2(84, 64), Color(0.18, 0.36, 0.56, 0.78), false)
	scope_b.pressed.connect(func(): if player: player.call("toggle_scope"))

	var reload_b := _make_btn("RLD", Vector2(-232, -206), Vector2(72, 54), Color(0.22, 0.26, 0.24, 0.75), false)
	reload_b.pressed.connect(func(): if player and player.get("weapon_system"): player.get("weapon_system").call("start_reload"))

	var weap_b := _make_btn("GUN", Vector2(-146, -214), Vector2(76, 54), Color(0.22, 0.26, 0.24, 0.75), false)
	weap_b.pressed.connect(func(): if player and player.get("weapon_system"): player.get("weapon_system").call("switch_weapon"))

	var crouch_b := _make_btn("CRCH", Vector2(-320, -108), Vector2(72, 52), Color(0.22, 0.26, 0.24, 0.72), false)
	crouch_b.pressed.connect(func(): if player: player.call("toggle_crouch"))

	var gren_b := _make_btn("GRN", Vector2(-320, -174), Vector2(72, 52), Color(0.45, 0.34, 0.16, 0.78), false)
	gren_b.pressed.connect(func(): if player and player.get("weapon_system"): player.get("weapon_system").call("throw_grenade"))

	var mis_b := _make_btn("MSL", Vector2(-320, -238), Vector2(72, 52), Color(0.58, 0.22, 0.14, 0.78), false)
	mis_b.pressed.connect(func(): if player and player.get("weapon_system"): player.get("weapon_system").call("fire_missile"))

	drive_btn = _make_btn("DRIVE", Vector2(-200, -296), Vector2(120, 56), Color(0.86, 0.66, 0.14, 0.90), false)
	drive_btn.visible = false
	drive_btn.pressed.connect(func(): if player: player.call("toggle_drive"))

func set_drive_state(can_drive: bool, driving: bool) -> void:
	if drive_btn == null:
		return
	drive_btn.visible = can_drive or driving
	drive_btn.text = "EXIT" if driving else "DRIVE"

func _make_btn(txt: String, offset: Vector2, sz: Vector2, color: Color, top_anchor: bool) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = sz
	b.size = sz
	b.anchor_left = 1.0
	b.anchor_right = 1.0
	b.anchor_top = 0.0 if top_anchor else 1.0
	b.anchor_bottom = 0.0 if top_anchor else 1.0
	b.position = offset
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.corner_radius_top_left = 14; sb.corner_radius_top_right = 14
	sb.corner_radius_bottom_left = 14; sb.corner_radius_bottom_right = 14
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_font_size_override("font_size", 15)
	add_child(b)
	return b

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if not visible:
			visible = true
		var half_w := get_viewport_rect().size.x * 0.45
		if event.pressed:
			if event.position.x < half_w and _move_finger == -1:
				_move_finger = event.index
				_move_origin = _move_base.global_position + Vector2(_joy_radius, _joy_radius)
			elif event.position.x >= half_w and _look_finger == -1:
				_look_finger = event.index
		else:
			if event.index == _move_finger:
				_move_finger = -1
				if player:
					player.set("touch_move", Vector2.ZERO)
				_move_knob.position = Vector2(_joy_radius - 28, _joy_radius - 28)
			elif event.index == _look_finger:
				_look_finger = -1
	elif event is InputEventScreenDrag:
		if event.index == _move_finger and player:
			var delta_v: Vector2 = event.position - _move_origin
			var clamped: Vector2 = delta_v.limit_length(_joy_radius)
			_move_knob.position = Vector2(_joy_radius - 28, _joy_radius - 28) + clamped
			player.set("touch_move", clamped / _joy_radius)
		elif event.index == _look_finger and player:
			player.call("add_touch_look", event.relative)
