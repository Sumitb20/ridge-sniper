class_name TankAI
extends CharacterBody3D
## Enemy armoured tank: patrols the valley, tracks player with rotating turret, fires heavy cannon shells.

signal died(pos: Vector3, is_robot: bool, headshot: bool, dist_m: float)

var terrain: Node3D
var target_player: Node3D

var hp: float = 420.0
var _dead: bool = false
var _turret: Node3D
var _fire_timer: float = 3.2
var _patrol_target: Vector3 = Vector3.ZERO

func _ready() -> void:
	collision_layer = 4  # Enemies layer
	collision_mask = 1
	add_to_group("enemies")

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.2, 2.0, 4.8)
	col.shape = box
	col.position = Vector3(0, 1.0, 0)
	add_child(col)

	var hull_mat := StandardMaterial3D.new()
	hull_mat.albedo_color = Color(0.28, 0.30, 0.24)
	hull_mat.roughness = 0.6
	hull_mat.metallic = 0.45

	var tread_mat := StandardMaterial3D.new()
	tread_mat.albedo_color = Color(0.12, 0.12, 0.12)

	# Hull
	var hull := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(3.0, 1.05, 4.6)
	hull.mesh = hm
	hull.position = Vector3(0, 0.85, 0)
	hull.material_override = hull_mat
	add_child(hull)

	# Treads
	for tx in [-1.45, 1.45]:
		var tread := MeshInstance3D.new()
		var tm := BoxMesh.new()
		tm.size = Vector3(0.55, 0.72, 4.7)
		tread.mesh = tm
		tread.position = Vector3(tx, 0.38, 0)
		tread.material_override = tread_mat
		add_child(tread)

	# Turret pivot
	_turret = Node3D.new()
	_turret.position = Vector3(0, 1.55, 0)
	add_child(_turret)

	var t_box := MeshInstance3D.new()
	var tbm := BoxMesh.new()
	tbm.size = Vector3(1.9, 0.75, 2.2)
	t_box.mesh = tbm
	t_box.material_override = hull_mat
	_turret.add_child(t_box)

	var barrel := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.09
	bm.bottom_radius = 0.12
	bm.height = 3.2
	barrel.mesh = bm
	barrel.rotation_degrees.x = 90.0
	barrel.position = Vector3(0, 0.08, -2.3)
	barrel.material_override = tread_mat
	_turret.add_child(barrel)

	_pick_patrol()

func _physics_process(delta: float) -> void:
	if _dead:
		return
	if not is_on_floor():
		velocity.y -= 20.0 * delta

	var d := _patrol_target - global_position
	d.y = 0.0
	if d.length() < 4.0:
		_pick_patrol()
	else:
		var dir := d.normalized()
		velocity.x = dir.x * 3.0
		velocity.z = dir.z * 3.0
		look_at(global_position + dir, Vector3.UP)
		rotation.x = 0.0
		rotation.z = 0.0

	move_and_slide()

	if target_player == null:
		return
	var to_p := target_player.global_position - global_position
	var dist := to_p.length()
	if dist < 130.0:
		var target_yaw := atan2(-to_p.x, -to_p.z) - rotation.y
		_turret.rotation.y = lerp_angle(_turret.rotation.y, target_yaw, minf(1.0, delta * 1.8))
		_fire_timer -= delta
		if _fire_timer <= 0.0:
			_fire_cannon(dist)

func _fire_cannon(dist: float) -> void:
	_fire_timer = randf_range(3.2, 4.6)
	SFX.play("explosion", -4.0, 0.85)
	var hit_chance := clampf(0.85 - dist / 160.0, 0.2, 0.65)
	if randf() < hit_chance and target_player.has_method("take_damage"):
		target_player.take_damage(22.0)

func _pick_patrol() -> void:
	var px := clampf(global_position.x + randf_range(-28.0, 28.0), -100.0, 100.0)
	var pz := clampf(global_position.z + randf_range(-28.0, 28.0), -100.0, 32.0)
	var py: float = float(terrain.get_height(px, pz)) if terrain else global_position.y
	_patrol_target = Vector3(px, py, pz)

func take_damage(amount: float, _headshot: bool = false, dist_m: float = 0.0) -> void:
	if _dead:
		return
	# Tanks resist small-arms fire slightly; missiles/grenades shred them
	hp -= amount * 0.72
	if hp <= 0.0:
		_dead = true
		SFX.play("explosion", 3.0, 0.72)
		var flash := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 2.6
		sp.height = 5.2
		flash.mesh = sp
		var fm := StandardMaterial3D.new()
		fm.albedo_color = Color(1.0, 0.5, 0.1, 0.85)
		fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fm.emission_enabled = true
		fm.emission = Color(1.0, 0.45, 0.08)
		fm.emission_energy_multiplier = 3.2
		flash.material_override = fm
		get_tree().current_scene.add_child(flash)
		flash.global_position = global_position + Vector3(0, 1.4, 0)
		var tw := flash.create_tween()
		tw.tween_property(flash, "scale", Vector3.ONE * 2.2, 0.4)
		tw.parallel().tween_property(fm, "albedo_color:a", 0.0, 0.42)
		tw.tween_callback(flash.queue_free)
		died.emit(global_position, true, false, dist_m)
		queue_free()

