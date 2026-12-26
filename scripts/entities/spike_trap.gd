class_name SpikeTrap
extends Area3D
## Dark spike pit hazard. Kills the player on entry and glows red when Trap Finder is active.

var _glow_mat: StandardMaterial3D

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2  # Player layer
	add_to_group("spike_traps")

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.1, 1.0, 2.1)
	col.shape = box
	col.position = Vector3(0, 0.1, 0)
	add_child(col)

	# Dark pit frame
	var pit := MeshInstance3D.new()
	var plane := BoxMesh.new()
	plane.size = Vector3(2.2, 0.16, 2.2)
	pit.mesh = plane
	pit.position = Vector3(0, 0.04, 0)
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.albedo_color = Color(0.08, 0.06, 0.05)
	_glow_mat.roughness = 0.95
	pit.material_override = _glow_mat
	add_child(pit)

	# Log rim
	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.32, 0.22, 0.14)
	for offset in [Vector3(0, 0.14, 1.12), Vector3(0, 0.14, -1.12), Vector3(1.12, 0.14, 0), Vector3(-1.12, 0.14, 0)]:
		var log_mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(2.35, 0.18, 0.18) if absf(offset.z) > 0.5 else Vector3(0.18, 0.18, 2.35)
		log_mi.mesh = bm
		log_mi.position = offset
		log_mi.material_override = rim_mat
		add_child(log_mi)

	# Stakes inside pit
	var stake_mat := StandardMaterial3D.new()
	stake_mat.albedo_color = Color(0.45, 0.34, 0.22)
	for sx in [-0.65, 0.0, 0.65]:
		for sz in [-0.65, 0.0, 0.65]:
			var s := MeshInstance3D.new()
			var cone := CylinderMesh.new()
			cone.top_radius = 0.02
			cone.bottom_radius = 0.09
			cone.height = 0.65
			s.mesh = cone
			s.position = Vector3(sx, 0.28, sz)
			s.material_override = stake_mat
			add_child(s)

	body_entered.connect(_on_body_entered)

func set_highlighted(on: bool) -> void:
	if _glow_mat == null:
		return
	if on:
		_glow_mat.albedo_color = Color(0.95, 0.15, 0.12)
		_glow_mat.emission_enabled = true
		_glow_mat.emission = Color(1.0, 0.15, 0.1)
		_glow_mat.emission_energy_multiplier = 2.0
	else:
		_glow_mat.albedo_color = Color(0.08, 0.06, 0.05)
		_glow_mat.emission_enabled = false

func _on_body_entered(body: Node) -> void:
	if body.has_method("fall_in_trap"):
		body.fall_in_trap()

