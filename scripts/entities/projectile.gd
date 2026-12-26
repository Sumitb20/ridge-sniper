class_name Projectile
extends Node3D
## Handles thrown grenades (arc + bounce + fuse) and straight-flying missiles (arming distance + impact blast).

var is_missile: bool = false
var velocity: Vector3 = Vector3.ZERO
var fuse: float = 2.2
var traveled: float = 0.0
var shooter: Node = null
var damage_radius: float = 8.5
var max_damage: float = 160.0

var _exploded: bool = false
var _mesh: MeshInstance3D

func setup(missile: bool, vel: Vector3, owner_node: Node) -> void:
	is_missile = missile
	velocity = vel
	shooter = owner_node
	fuse = 4.5 if missile else 2.2
	damage_radius = 10.5 if missile else 8.5
	max_damage = 220.0 if missile else 160.0

func _ready() -> void:
	_mesh = MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	if is_missile:
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.06
		cyl.bottom_radius = 0.09
		cyl.height = 0.55
		_mesh.mesh = cyl
		_mesh.rotation_degrees.x = 90.0
		mat.albedo_color = Color(0.85, 0.28, 0.14)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.45, 0.1)
		mat.emission_energy_multiplier = 1.6
	else:
		var sp := SphereMesh.new()
		sp.radius = 0.13
		sp.height = 0.26
		_mesh.mesh = sp
		mat.albedo_color = Color(0.20, 0.34, 0.20)
	_mesh.material_override = mat
	add_child(_mesh)

func _physics_process(delta: float) -> void:
	if _exploded:
		return
	fuse -= delta
	if fuse <= 0.0:
		_explode()
		return

	if not is_missile:
		velocity.y -= 18.0 * delta

	var step := velocity * delta
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + step)
	q.collision_mask = 1 | 4 | 8  # world, enemies, civilians
	if shooter is CollisionObject3D:
		q.exclude = [shooter.get_rid()]
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		global_position = hit["position"] + hit["normal"] * 0.08
		if is_missile:
			if traveled >= 5.0:
				_explode()
			else:
				# Dud before arming distance
				queue_free()
			return
		else:
			velocity = velocity.bounce(hit["normal"]) * 0.42
	else:
		global_position += step
		traveled += step.length()

	if is_missile and velocity.length() > 0.1:
		look_at(global_position + velocity, Vector3.UP)

func _explode() -> void:
	_exploded = true
	SFX.play("explosion", 2.0, randf_range(0.92, 1.08))

	# Visual blast flash
	var flash := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = damage_radius * 0.45
	sp.height = damage_radius * 0.9
	flash.mesh = sp
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(1.0, 0.55, 0.12, 0.72)
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.emission_enabled = true
	fmat.emission = Color(1.0, 0.45, 0.08)
	fmat.emission_energy_multiplier = 3.0
	flash.material_override = fmat
	get_tree().current_scene.add_child(flash)
	flash.global_position = global_position
	var tw := flash.create_tween()
	tw.tween_property(flash, "scale", Vector3.ONE * 1.8, 0.28)
	tw.parallel().tween_property(fmat, "albedo_color:a", 0.0, 0.30)
	tw.tween_callback(flash.queue_free)

	# Radial damage
	for grp in ["enemies", "civilians", "player"]:
		for n in get_tree().get_nodes_in_group(grp):
			if not (n is Node3D):
				continue
			var d := global_position.distance_to(n.global_position)
			if d <= damage_radius:
				var falloff := 1.0 - (d / damage_radius) * 0.75
				var dmg := max_damage * falloff
				if n.has_method("take_damage"):
					if grp == "enemies":
						n.take_damage(dmg, false, d)
					else:
						n.take_damage(dmg * (0.55 if grp == "player" else 1.0))

	queue_free()

