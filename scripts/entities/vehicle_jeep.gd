class_name VehicleJeep
extends CharacterBody3D
## Drivable off-road jeep with steering, handbrake, enemy ramming, and mounted machine gun.

var driver: Node3D = null
var _speed: float = 0.0
var _mg_cooldown: float = 0.0
var _mg_heat: float = 0.0

func _ready() -> void:
	collision_layer = 1
	collision_mask = 1
	add_to_group("vehicles")

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.2, 1.4, 4.1)
	col.shape = box
	col.position = Vector3(0, 0.9, 0)
	add_child(col)

	var chassis_mat := StandardMaterial3D.new()
	chassis_mat.albedo_color = Color(0.24, 0.34, 0.20)
	chassis_mat.roughness = 0.62
	chassis_mat.metallic = 0.25

	var wheel_mat := StandardMaterial3D.new()
	wheel_mat.albedo_color = Color(0.10, 0.10, 0.11)
	wheel_mat.roughness = 0.9

	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.1, 0.72, 4.0)
	body.mesh = bm
	body.position = Vector3(0, 0.72, 0)
	body.material_override = chassis_mat
	add_child(body)

	var cab := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(1.85, 0.68, 1.8)
	cab.mesh = cm
	cab.position = Vector3(0, 1.38, -0.15)
	cab.material_override = chassis_mat
	add_child(cab)

	# 4 wheels
	var wm := CylinderMesh.new()
	wm.top_radius = 0.42
	wm.bottom_radius = 0.42
	wm.height = 0.32
	for wx in [-1.1, 1.1]:
		for wz in [-1.35, 1.35]:
			var w := MeshInstance3D.new()
			w.mesh = wm
			w.rotation_degrees.z = 90.0
			w.position = Vector3(wx, 0.42, wz)
			w.material_override = wheel_mat
			add_child(w)

	# Mounted MG post
	var mg := MeshInstance3D.new()
	var mgm := CylinderMesh.new()
	mgm.top_radius = 0.04
	mgm.bottom_radius = 0.05
	mgm.height = 1.2
	mg.mesh = mgm
	mg.rotation_degrees.x = 90.0
	mg.position = Vector3(0, 1.9, -0.4)
	mg.material_override = wheel_mat
	add_child(mg)

func set_driver(p: Node3D) -> void:
	driver = p
	if p == null:
		_speed = 0.0

func _physics_process(delta: float) -> void:
	_mg_cooldown = maxf(0.0, _mg_cooldown - delta)
	_mg_heat = maxf(0.0, _mg_heat - delta * 0.38)
	if not is_on_floor():
		velocity.y -= 20.0 * delta
	if driver == null:
		velocity.x = lerpf(velocity.x, 0.0, minf(1.0, delta * 5.0))
		velocity.z = lerpf(velocity.z, 0.0, minf(1.0, delta * 5.0))
		move_and_slide()

func drive_input(accel: float, steer: float, handbrake: bool, delta: float) -> void:
	var max_speed := 21.0
	if handbrake:
		_speed = lerpf(_speed, 0.0, minf(1.0, delta * 6.0))
	elif absf(accel) > 0.05:
		_speed = clampf(_speed + accel * 18.0 * delta, -9.0, max_speed)
	else:
		_speed = lerpf(_speed, 0.0, minf(1.0, delta * 2.5))

	if absf(_speed) > 0.4:
		var dir_sign := 1.0 if _speed >= 0.0 else -1.0
		rotation.y += steer * dir_sign * 1.95 * delta

	var forward := -transform.basis.z
	velocity.x = forward.x * _speed
	velocity.z = forward.z * _speed
	move_and_slide()

	# Ram enemies at speed
	if absf(_speed) > 6.5:
		for e in get_tree().get_nodes_in_group("enemies"):
			if e is Node3D and global_position.distance_to(e.global_position) < 2.6:
				if e.has_method("take_damage"):
					e.take_damage(200.0, false, 1.0)

func fire_mg(cam: Camera3D) -> void:
	if _mg_cooldown > 0.0 or _mg_heat >= 1.0 or cam == null:
		return
	_mg_cooldown = 0.095
	_mg_heat = minf(1.0, _mg_heat + 0.06)
	SFX.play("carbine", -2.0, 0.86)

	var origin := cam.global_position
	var forward := -cam.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(origin, origin + forward * 240.0)
	q.collision_mask = 1 | 4 | 8
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		var col: Node = hit["collider"]
		if col.is_in_group("enemies") and col.has_method("take_damage"):
			col.take_damage(42.0, false, origin.distance_to(hit["position"]))
			SFX.play("hit", -2.0)
		elif col.is_in_group("civilians") and col.has_method("take_damage"):
			col.take_damage(100.0)

