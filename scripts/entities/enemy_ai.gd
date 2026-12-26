class_name EnemyAI
extends CharacterBody3D
## Tactical Soldier & Robot AI: patrol, detect, dive/strafe for cover when hit, shoot back, and drop loot on death.

signal died(pos: Vector3, is_robot: bool, headshot: bool, dist_m: float)

enum State { PATROL, ALERT, COVER }

var is_robot: bool = false
var terrain: Node3D
var target_player: Node3D

var max_hp: float = 95.0
var hp: float = 95.0
var state: int = State.PATROL

var _dead: bool = false
var _fire_timer: float = 1.4
var _state_timer: float = 0.0
var _patrol_target: Vector3 = Vector3.ZERO
var _strafe_dir: float = 1.0
var _visor_mat: StandardMaterial3D
var _body_pivot: Node3D

func _ready() -> void:
	collision_layer = 4  # Enemies layer
	collision_mask = 1
	add_to_group("enemies")

	max_hp = 165.0 if is_robot else 95.0
	hp = max_hp

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 1.85 if not is_robot else 2.2
	col.shape = cap
	col.position = Vector3(0, cap.height * 0.5, 0)
	add_child(col)

	_build_visuals()
	_pick_patrol_point()

func _build_visuals() -> void:
	_body_pivot = Node3D.new()
	add_child(_body_pivot)
	var scale_f := 1.25 if is_robot else 1.0

	var torso_mat := StandardMaterial3D.new()
	torso_mat.albedo_color = Color(0.28, 0.30, 0.34) if is_robot else Color(0.32, 0.38, 0.24)
	torso_mat.roughness = 0.45 if is_robot else 0.82
	torso_mat.metallic = 0.55 if is_robot else 0.05

	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(0.22, 0.24, 0.28) if is_robot else Color(0.76, 0.60, 0.48)

	# Torso
	var torso := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.62, 0.78, 0.36) * scale_f
	torso.mesh = bm
	torso.position = Vector3(0, 1.02 * scale_f, 0)
	torso.material_override = torso_mat
	_body_pivot.add_child(torso)

	# Legs
	var leg_mesh := BoxMesh.new()
	leg_mesh.size = Vector3(0.22, 0.66, 0.24) * scale_f
	for lx in [-0.16, 0.16]:
		var leg := MeshInstance3D.new()
		leg.mesh = leg_mesh
		leg.position = Vector3(lx * scale_f, 0.33 * scale_f, 0)
		leg.material_override = torso_mat
		_body_pivot.add_child(leg)

	# Head
	var head := MeshInstance3D.new()
	var hs := BoxMesh.new()
	hs.size = Vector3(0.36, 0.34, 0.36) * scale_f
	head.mesh = hs
	head.position = Vector3(0, 1.62 * scale_f, 0)
	head.material_override = head_mat
	_body_pivot.add_child(head)

	# Visor / Helmet indicator (cyan -> amber -> red)
	_visor_mat = StandardMaterial3D.new()
	_visor_mat.albedo_color = Color(0.2, 0.9, 1.0) if is_robot else Color(0.25, 0.30, 0.18)
	if is_robot:
		_visor_mat.emission_enabled = true
		_visor_mat.emission = Color(0.2, 0.9, 1.0)
		_visor_mat.emission_energy_multiplier = 1.6
	var visor := MeshInstance3D.new()
	var vm := BoxMesh.new()
	vm.size = Vector3(0.38, 0.11, 0.14) * scale_f
	visor.mesh = vm
	visor.position = Vector3(0, (1.64 if is_robot else 1.76) * scale_f, 0.18 * scale_f if is_robot else 0.0)
	visor.material_override = _visor_mat
	_body_pivot.add_child(visor)

func _physics_process(delta: float) -> void:
	if _dead or target_player == null:
		return

	var to_p := target_player.global_position - global_position
	var dist := to_p.length()

	# Detect player
	if state == State.PATROL and dist < 85.0:
		if _has_line_of_sight():
			_set_state(State.ALERT)

	# Gravity
	if not is_on_floor():
		velocity.y -= 19.0 * delta

	match state:
		State.PATROL:
			var d_pat := _patrol_target - global_position
			d_pat.y = 0.0
			if d_pat.length() < 2.2:
				_pick_patrol_point()
			else:
				var dir := d_pat.normalized()
				velocity.x = dir.x * 2.4
				velocity.z = dir.z * 2.4
				look_at(global_position + dir, Vector3.UP)
				rotation.x = 0.0
				rotation.z = 0.0
		State.COVER:
			_state_timer -= delta
			_body_pivot.scale.y = lerpf(_body_pivot.scale.y, 0.68, minf(1.0, delta * 8.0))
			var side := to_p.cross(Vector3.UP).normalized() * _strafe_dir
			velocity.x = side.x * 4.5
			velocity.z = side.z * 4.5
			if _state_timer <= 0.0:
				_set_state(State.ALERT)
		State.ALERT:
			_body_pivot.scale.y = lerpf(_body_pivot.scale.y, 1.0, minf(1.0, delta * 8.0))
			var flat := Vector3(to_p.x, 0.0, to_p.z).normalized()
			if dist > 26.0:
				velocity.x = flat.x * (3.8 if is_robot else 4.4)
				velocity.z = flat.z * (3.8 if is_robot else 4.4)
			elif dist < 12.0:
				var side := flat.cross(Vector3.UP).normalized() * _strafe_dir
				velocity.x = side.x * 3.2
				velocity.z = side.z * 3.2
			else:
				velocity.x = lerpf(velocity.x, 0.0, minf(1.0, delta * 6.0))
				velocity.z = lerpf(velocity.z, 0.0, minf(1.0, delta * 6.0))

			look_at(global_position + flat, Vector3.UP)
			rotation.x = 0.0
			rotation.z = 0.0

			_fire_timer -= delta
			if _fire_timer <= 0.0 and dist < 110.0 and _has_line_of_sight():
				_shoot_at_player(dist)

	move_and_slide()

func _set_state(new_state: int) -> void:
	state = new_state
	if is_robot and _visor_mat:
		var c := Color(0.2, 0.9, 1.0)
		if state == State.ALERT:
			c = Color(1.0, 0.18, 0.12)
		elif state == State.COVER:
			c = Color(1.0, 0.72, 0.12)
		_visor_mat.albedo_color = c
		_visor_mat.emission = c
	if state == State.COVER:
		_state_timer = randf_range(2.4, 4.6)
		_strafe_dir = 1.0 if randf() > 0.5 else -1.0

func _pick_patrol_point() -> void:
	var px := clampf(global_position.x + randf_range(-20.0, 20.0), -110.0, 110.0)
	var pz := clampf(global_position.z + randf_range(-20.0, 20.0), -110.0, 48.0)
	var py: float = float(terrain.get_height(px, pz)) if terrain else global_position.y
	_patrol_target = Vector3(px, py, pz)

func _has_line_of_sight() -> bool:
	if target_player == null:
		return false
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(
		global_position + Vector3(0, 1.5, 0),
		target_player.global_position + Vector3(0, 1.3, 0)
	)
	q.collision_mask = 1  # world geometry only
	return space.intersect_ray(q).is_empty()

func _shoot_at_player(dist: float) -> void:
	_fire_timer = randf_range(1.1, 1.9) if is_robot else randf_range(1.3, 2.3)
	SFX.play("enemy_shot", -9.0, randf_range(0.88, 1.12))
	var hit_chance := clampf(1.0 - dist / 130.0, 0.18, 0.72)
	if randf() < hit_chance and target_player.has_method("take_damage"):
		target_player.take_damage(10.0 if is_robot else 7.5)

func take_damage(amount: float, headshot: bool = false, dist_m: float = 0.0) -> void:
	if _dead:
		return
	hp -= amount
	# Alert nearby squadmates
	for e in get_tree().get_nodes_in_group("enemies"):
		if e != self and e is Node3D and e.global_position.distance_to(global_position) < 30.0:
			if e.has_method("alert_from_squad"):
				e.alert_from_squad()

	if hp <= 0.0:
		_dead = true
		died.emit(global_position, is_robot, headshot, dist_m)
		queue_free()
	else:
		_set_state(State.COVER)

func alert_from_squad() -> void:
	if not _dead and state == State.PATROL:
		_set_state(State.COVER)
