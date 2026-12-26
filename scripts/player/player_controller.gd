class_name PlayerController
extends CharacterBody3D
## First-person sniper controller with keyboard/mouse + mobile touch support, scope zoom, buffs, and jeep driving.

signal vitals_changed(hp: float, max_hp: float, armour: float)
signal scope_changed(scoped: bool, zoom_level: int)
signal status_message(text: String)
signal buffs_changed(buff_text: String)
signal drive_prompt_changed(can_drive: bool, driving: bool)
signal player_died(reason: String)

const WeaponSystemScript := preload("res://scripts/player/weapon_system.gd")

const WALK_SPEED := 7.2
const SPRINT_SPEED := 11.4
const CROUCH_SPEED := 4.2
const JUMP_VEL := 7.0
const GRAVITY := 19.5

var terrain: Node3D
var camera: Camera3D
var weapon_system: Node3D

var hp: float = 100.0
var max_hp: float = 100.0
var armour: float = 50.0
var dead: bool = false
var scoped: bool = false
var scope_zoom: int = 0  # 0 = 4x, 1 = 8x
var crouching: bool = false
var current_vehicle: Node3D = null
var nearby_vehicle: Node3D = null

# Active buffs (seconds remaining)
var buff_double_damage: float = 0.0
var buff_swift_boots: float = 0.0
var buff_iron_skin: float = 0.0
var buff_trap_finder: float = 0.0

# Touch input state (fed by TouchControls UI)
var touch_move: Vector2 = Vector2.ZERO
var touch_fire_held: bool = false

var _yaw: float = 0.0
var _pitch: float = -0.05
var _head: Node3D
var _col_shape: CollisionShape3D

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	add_to_group("player")

	_col_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.75
	_col_shape.shape = cap
	_col_shape.position = Vector3(0, 0.88, 0)
	add_child(_col_shape)

	_head = Node3D.new()
	_head.position = Vector3(0, 1.6, 0)
	add_child(_head)

	camera = Camera3D.new()
	camera.fov = 72.0
	camera.far = 420.0
	camera.current = true
	_head.add_child(camera)

	max_hp = 100.0 + 20.0 * float(GameState.get_upgrade_level("health"))
	hp = max_hp
	armour = minf(100.0, 50.0 + 15.0 * float(GameState.get_upgrade_level("armour")))

	weapon_system = WeaponSystemScript.new()
	add_child(weapon_system)
	weapon_system.call("setup", camera, self)

	vitals_changed.emit(hp, max_hp, armour)

func _unhandled_input(event: InputEvent) -> void:
	if dead:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens := GameState.mouse_sensitivity * (0.35 if scoped else 1.0)
		_yaw -= event.relative.x * sens
		_pitch = clampf(_pitch - event.relative.y * sens, -1.25, 1.25)
	elif event.is_action_pressed("scope") and current_vehicle == null:
		toggle_scope()
	elif event.is_action_pressed("fire"):
		if current_vehicle != null:
			current_vehicle.call("fire_mg", camera)
		else:
			_do_fire(false)
	elif event.is_action_pressed("reload"):
		weapon_system.call("start_reload")
	elif event.is_action_pressed("switch_weapon"):
		weapon_system.call("switch_weapon")
	elif event.is_action_pressed("knife"):
		weapon_system.call("try_knife")
	elif event.is_action_pressed("grenade"):
		weapon_system.call("throw_grenade")
	elif event.is_action_pressed("missile"):
		weapon_system.call("fire_missile")
	elif event.is_action_pressed("medkit"):
		use_medkit()
	elif event.is_action_pressed("crouch"):
		toggle_crouch()
	elif event.is_action_pressed("interact"):
		toggle_drive()

func add_touch_look(delta_xy: Vector2) -> void:
	var sens := GameState.touch_sensitivity * (0.35 if scoped else 1.0)
	_yaw -= delta_xy.x * sens
	_pitch = clampf(_pitch - delta_xy.y * sens, -1.25, 1.25)

func toggle_scope() -> void:
	if not scoped:
		scoped = true
		scope_zoom = 0
	elif scope_zoom == 0:
		scope_zoom = 1
	else:
		scoped = false
	weapon_system.call("set_viewmodel_visible", not scoped)
	scope_changed.emit(scoped, scope_zoom)

func toggle_crouch() -> void:
	crouching = not crouching

func trigger_fire_pressed() -> void:
	if dead:
		return
	if current_vehicle != null:
		current_vehicle.call("fire_mg", camera)
	else:
		_do_fire(false)

func _do_fire(auto_hold: bool) -> void:
	var recoil: float = float(weapon_system.call("try_fire", auto_hold))
	if recoil > 0.0:
		_pitch = clampf(_pitch + recoil * (0.45 if scoped else 1.0), -1.25, 1.25)

func use_medkit() -> void:
	if hp >= max_hp:
		return
	if bool(weapon_system.call("use_medkit")):
		hp = minf(max_hp, hp + 55.0)
		SFX.play("pickup", -3.0)
		vitals_changed.emit(hp, max_hp, armour)
		status_message.emit("Medkit used (+55 HP)")

func toggle_drive() -> void:
	if current_vehicle != null:
		var exit_pos := current_vehicle.global_position + Vector3(2.8, 0.5, 0)
		if terrain:
			exit_pos.y = terrain.get_height(exit_pos.x, exit_pos.z) + 0.3
		current_vehicle.call("set_driver", null)
		current_vehicle = null
		global_position = exit_pos
		_col_shape.disabled = false
		weapon_system.call("set_viewmodel_visible", not scoped)
		drive_prompt_changed.emit(nearby_vehicle != null, false)
	elif nearby_vehicle != null:
		if scoped:
			scoped = false
			scope_changed.emit(false, 0)
		current_vehicle = nearby_vehicle
		current_vehicle.call("set_driver", self)
		_col_shape.disabled = true
		weapon_system.call("set_viewmodel_visible", false)
		drive_prompt_changed.emit(false, true)
		status_message.emit("Driving Jeep — W/S drive, A/D steer, Fire MG")

func _physics_process(delta: float) -> void:
	if dead:
		return
	_update_buffs(delta)

	# Smooth camera FOV for scope zoom (Armoury unlocks tighter 12x)
	var target_fov := 72.0
	if scoped:
		var scope_lvl := GameState.get_upgrade_level("scope")
		if scope_zoom == 0:
			target_fov = 22.0
		else:
			target_fov = 11.0 if scope_lvl == 0 else (7.5 if scope_lvl == 1 else 5.5)
	camera.fov = lerpf(camera.fov, target_fov, minf(1.0, delta * 14.0))

	# Rotation
	rotation.y = _yaw
	_head.rotation.x = _pitch

	# Crouch head height
	var target_head_y := 1.05 if crouching else 1.6
	_head.position.y = lerpf(_head.position.y, target_head_y, minf(1.0, delta * 10.0))

	# Continuous fire (carbine or mounted MG)
	if Input.is_action_pressed("fire") or touch_fire_held:
		if current_vehicle != null:
			current_vehicle.call("fire_mg", camera)
		else:
			_do_fire(true)

	# Driving mode
	if current_vehicle != null:
		var accel := Input.get_axis("move_back", "move_forward") - touch_move.y
		var steer := Input.get_axis("move_right", "move_left") - touch_move.x
		var brake := Input.is_action_pressed("jump")
		current_vehicle.call("drive_input", clampf(accel, -1.0, 1.0), clampf(steer, -1.0, 1.0), brake, delta)
		global_position = current_vehicle.global_position + Vector3(0, 1.4, 0)
		return

	# Check nearby jeep
	var found_v: Node3D = null
	for v in get_tree().get_nodes_in_group("vehicles"):
		if v is Node3D and global_position.distance_to(v.global_position) < 4.5:
			found_v = v
			break
	if found_v != nearby_vehicle:
		nearby_vehicle = found_v
		drive_prompt_changed.emit(nearby_vehicle != null, false)

	# On-foot movement
	var input_vec := Vector2(
		Input.get_axis("move_left", "move_right") + touch_move.x,
		Input.get_axis("move_forward", "move_back") + touch_move.y
	)
	if input_vec.length() > 1.0:
		input_vec = input_vec.normalized()

	var speed := WALK_SPEED
	if crouching:
		speed = CROUCH_SPEED
	elif Input.is_action_pressed("sprint") and not scoped:
		speed = SPRINT_SPEED
	if buff_swift_boots > 0.0:
		speed *= 1.35

	var move_dir := (transform.basis * Vector3(input_vec.x, 0.0, input_vec.y))
	velocity.x = lerpf(velocity.x, move_dir.x * speed, minf(1.0, delta * 12.0))
	velocity.z = lerpf(velocity.z, move_dir.z * speed, minf(1.0, delta * 12.0))

	if is_on_floor():
		if Input.is_action_just_pressed("jump"):
			velocity.y = JUMP_VEL
	else:
		velocity.y -= GRAVITY * delta

	move_and_slide()

	# Keep inside valley bounds
	global_position.x = clampf(global_position.x, -148.0, 148.0)
	global_position.z = clampf(global_position.z, -148.0, 148.0)

func _update_buffs(delta: float) -> void:
	var prev_trap := buff_trap_finder > 0.0
	buff_double_damage = maxf(0.0, buff_double_damage - delta)
	buff_swift_boots = maxf(0.0, buff_swift_boots - delta)
	buff_iron_skin = maxf(0.0, buff_iron_skin - delta)
	buff_trap_finder = maxf(0.0, buff_trap_finder - delta)
	weapon_system.set("damage_multiplier", 2.0 if buff_double_damage > 0.0 else 1.0)

	var now_trap := buff_trap_finder > 0.0
	if now_trap != prev_trap:
		for t in get_tree().get_nodes_in_group("spike_traps"):
			if t.has_method("set_highlighted"):
				t.set_highlighted(now_trap)

	var parts: PackedStringArray = []
	if buff_double_damage > 0.0: parts.append("2x DMG %ds" % int(buff_double_damage))
	if buff_swift_boots > 0.0: parts.append("SWIFT %ds" % int(buff_swift_boots))
	if buff_iron_skin > 0.0: parts.append("IRON %ds" % int(buff_iron_skin))
	if buff_trap_finder > 0.0: parts.append("TRAPS %ds" % int(buff_trap_finder))
	buffs_changed.emit("  |  ".join(parts))

func take_damage(amount: float) -> void:
	if dead:
		return
	var dmg := amount
	if current_vehicle != null:
		dmg *= 0.35
	if buff_iron_skin > 0.0:
		dmg *= 0.5
	if armour > 0.0:
		var soaked := minf(armour, dmg * 0.6)
		armour -= soaked
		dmg -= soaked
	hp = maxf(0.0, hp - dmg)
	SFX.play("damage", -2.0)
	vitals_changed.emit(hp, max_hp, armour)
	if hp <= 0.0:
		dead = true
		player_died.emit("Killed in action")

func penalty_civilian_hit() -> void:
	if dead:
		return
	hp = maxf(5.0, hp * 0.5)
	armour *= 0.5
	vitals_changed.emit(hp, max_hp, armour)
	status_message.emit("CIVILIAN HIT! Lost half your health & armour!")

func fall_in_trap() -> void:
	if dead or current_vehicle != null:
		return
	hp = 0.0
	dead = true
	vitals_changed.emit(0.0, max_hp, armour)
	player_died.emit("Fell into a spike trap")

func apply_pickup(kind: int, label_text: String) -> void:
	match kind:
		PickupItem.Kind.FIRST_AID:
			hp = max_hp
		PickupItem.Kind.MEDKITS:
			weapon_system.call("add_medkits", 2)
		PickupItem.Kind.AMMO:
			weapon_system.call("add_ammo", 15, 60, 2)
		PickupItem.Kind.ARMOUR:
			armour = minf(100.0, armour + 50.0)
		PickupItem.Kind.DOUBLE_DAMAGE:
			buff_double_damage = 60.0
		PickupItem.Kind.SWIFT_BOOTS:
			buff_swift_boots = 60.0
		PickupItem.Kind.IRON_SKIN:
			buff_iron_skin = 45.0
		PickupItem.Kind.TRAP_FINDER:
			buff_trap_finder = 90.0
			for t in get_tree().get_nodes_in_group("spike_traps"):
				if t.has_method("set_highlighted"):
					t.set_highlighted(true)
		PickupItem.Kind.LOOT_PACK:
			weapon_system.call("add_ammo", 4, 18, 0)
			weapon_system.call("add_medkits", 1)
			armour = minf(100.0, armour + 20.0)
	vitals_changed.emit(hp, max_hp, armour)
	status_message.emit("Picked up: " + label_text)

