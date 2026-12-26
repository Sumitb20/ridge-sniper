class_name CivilianAI
extends CharacterBody3D
## Wandering civilian. Shooting a civilian penalizes the player (half health & armour).

signal civilian_shot()

var terrain: Node3D
var _target: Vector3 = Vector3.ZERO
var _dead: bool = false

func _ready() -> void:
	collision_layer = 8  # Civilians layer
	collision_mask = 1
	add_to_group("civilians")

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 1.68
	col.shape = cap
	col.position = Vector3(0, 0.84, 0)
	add_child(col)

	var shirt := StandardMaterial3D.new()
	shirt.albedo_color = Color(randf_range(0.25, 0.9), randf_range(0.25, 0.85), randf_range(0.35, 0.95))
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.84, 0.68, 0.56)

	var body_mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.46, 0.85, 0.28)
	body_mi.mesh = bm
	body_mi.position = Vector3(0, 0.92, 0)
	body_mi.material_override = shirt
	add_child(body_mi)

	var head_mi := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.19
	hm.height = 0.38
	head_mi.mesh = hm
	head_mi.position = Vector3(0, 1.54, 0)
	head_mi.material_override = skin
	add_child(head_mi)

	_pick_target()

func _physics_process(delta: float) -> void:
	if _dead:
		return
	if not is_on_floor():
		velocity.y -= 19.0 * delta
	var d := _target - global_position
	d.y = 0.0
	if d.length() < 1.8:
		_pick_target()
	else:
		var dir := d.normalized()
		velocity.x = dir.x * 1.6
		velocity.z = dir.z * 1.6
		look_at(global_position + dir, Vector3.UP)
		rotation.x = 0.0
		rotation.z = 0.0
	move_and_slide()

func _pick_target() -> void:
	var px := clampf(global_position.x + randf_range(-14.0, 14.0), -110.0, 110.0)
	var pz := clampf(global_position.z + randf_range(-14.0, 14.0), -110.0, 52.0)
	var py: float = float(terrain.get_height(px, pz)) if terrain else global_position.y
	_target = Vector3(px, py, pz)

func take_damage(_amount: float) -> void:
	if _dead:
		return
	_dead = true
	civilian_shot.emit()
	queue_free()
