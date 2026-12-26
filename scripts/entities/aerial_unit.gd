class_name AerialUnit
extends CharacterBody3D
## Flying birds and drones over the valley: Red Bird (friend bonus), Hawk (diver), Gun Drone (shooter).

signal aerial_downed(is_friend: bool, score_bonus: int)

enum Kind { RED_BIRD, HAWK, DRONE }

var kind: int = Kind.DRONE
var target_player: Node3D
var center: Vector3 = Vector3(0, 26, -20)
var radius: float = 42.0
var speed: float = 0.55
var hp: float = 45.0

var _angle: float = 0.0
var _fire_timer: float = 3.0
var _dead: bool = false

func setup(k: int, player: Node3D, orbit_center: Vector3, orbit_radius: float, start_angle: float) -> void:
	kind = k
	target_player = player
	center = orbit_center
	radius = orbit_radius
	_angle = start_angle
	speed = 0.62 if k == Kind.HAWK else (0.45 if k == Kind.RED_BIRD else 0.36)
	hp = 35.0 if k != Kind.DRONE else 65.0

func _ready() -> void:
	collision_layer = 4  # Targetable by weapons
	collision_mask = 0
	add_to_group("enemies" if kind != Kind.RED_BIRD else "birds")

	var col := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 0.9
	col.shape = sp
	add_child(col)

	var mat := StandardMaterial3D.new()
	if kind == Kind.RED_BIRD:
		mat.albedo_color = Color(1.0, 0.22, 0.18)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.22, 0.18)
		mat.emission_energy_multiplier = 1.4
	elif kind == Kind.HAWK:
		mat.albedo_color = Color(0.26, 0.20, 0.16)
	else:
		mat.albedo_color = Color(0.22, 0.26, 0.30)
		mat.metallic = 0.65
		mat.roughness = 0.35

	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.5, 0.32, 0.72) if kind != Kind.DRONE else Vector3(1.4, 0.45, 1.4)
	body.mesh = bm
	body.material_override = mat
	add_child(body)

func _physics_process(delta: float) -> void:
	if _dead:
		return
	_angle += speed * delta
	var target := Vector3(
		center.x + cos(_angle) * radius,
		center.y + sin(_angle * 2.1) * 3.5,
		center.z + sin(_angle) * radius
	)
	global_position = target
	look_at(global_position + Vector3(-sin(_angle), 0.0, cos(_angle)), Vector3.UP)

	if kind == Kind.DRONE and target_player != null:
		var dist := global_position.distance_to(target_player.global_position)
		_fire_timer -= delta
		if _fire_timer <= 0.0 and dist < 115.0:
			_fire_timer = randf_range(2.6, 4.2)
			SFX.play("enemy_shot", -11.0, 1.35)
			if randf() < 0.35 and target_player.has_method("take_damage"):
				target_player.take_damage(5.0)

func take_damage(amount: float, _headshot: bool = false, _dist_m: float = 0.0) -> void:
	if _dead:
		return
	hp -= amount
	if hp <= 0.0:
		_dead = true
		var is_friend := (kind == Kind.RED_BIRD)
		if is_friend and target_player != null and target_player.has_method("apply_pickup"):
			target_player.apply_pickup(PickupItem.Kind.FIRST_AID, "Red Bird Bonus (+150 pts, Full HP)")
		aerial_downed.emit(is_friend, 150 if is_friend else 120)
		queue_free()

