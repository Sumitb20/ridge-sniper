class_name PickupItem
extends Area3D
## House gifts and enemy loot drops.

enum Kind {
	FIRST_AID,
	MEDKITS,
	AMMO,
	ARMOUR,
	DOUBLE_DAMAGE,
	SWIFT_BOOTS,
	IRON_SKIN,
	TRAP_FINDER,
	LOOT_PACK,
}

var kind: int = Kind.FIRST_AID
var _mesh_pivot: Node3D
var _bob_t: float = 0.0

static func color_for(k: int) -> Color:
	match k:
		Kind.FIRST_AID: return Color(0.95, 0.25, 0.25)
		Kind.MEDKITS: return Color(0.25, 0.85, 0.42)
		Kind.AMMO: return Color(0.95, 0.78, 0.20)
		Kind.ARMOUR: return Color(0.25, 0.62, 0.95)
		Kind.DOUBLE_DAMAGE: return Color(1.0, 0.42, 0.10)
		Kind.SWIFT_BOOTS: return Color(0.20, 0.95, 0.92)
		Kind.IRON_SKIN: return Color(0.68, 0.72, 0.80)
		Kind.TRAP_FINDER: return Color(0.95, 0.20, 0.85)
		_: return Color(0.95, 0.85, 0.35)

static func label_for(k: int) -> String:
	match k:
		Kind.FIRST_AID: return "First Aid (Full HP)"
		Kind.MEDKITS: return "Medkits +2"
		Kind.AMMO: return "Ammo Crate + Missiles"
		Kind.ARMOUR: return "Armour Vest +50"
		Kind.DOUBLE_DAMAGE: return "Double Damage (60s)"
		Kind.SWIFT_BOOTS: return "Swift Boots (60s)"
		Kind.IRON_SKIN: return "Iron Skin (45s)"
		Kind.TRAP_FINDER: return "Trap Finder (90s)"
		_: return "Loot Pack (+Ammo +Armour +Medkit)"

func setup(k: int) -> void:
	kind = k

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2  # Player layer

	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.4
	col.shape = sphere
	add_child(col)

	_mesh_pivot = Node3D.new()
	add_child(_mesh_pivot)

	var c := color_for(kind)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.emission_enabled = true
	mat.emission = c
	mat.emission_energy_multiplier = 0.85
	mat.roughness = 0.35

	var box_mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.65, 0.65, 0.65)
	box_mi.mesh = bm
	box_mi.position = Vector3(0, 0.55, 0)
	box_mi.material_override = mat
	_mesh_pivot.add_child(box_mi)

	# Ribbon / beacon strip
	var ribbon_mat := StandardMaterial3D.new()
	ribbon_mat.albedo_color = Color.WHITE
	ribbon_mat.emission_enabled = true
	ribbon_mat.emission = Color.WHITE
	ribbon_mat.emission_energy_multiplier = 0.5
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.04
	cyl.bottom_radius = 0.08
	cyl.height = 4.2
	beam.mesh = cyl
	beam.position = Vector3(0, 2.1, 0)
	var beam_mat := StandardMaterial3D.new()
	beam_mat.albedo_color = Color(c.r, c.g, c.b, 0.35)
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.emission_enabled = true
	beam_mat.emission = c
	beam_mat.emission_energy_multiplier = 1.1
	beam.material_override = beam_mat
	add_child(beam)

	body_entered.connect(_on_body_entered)

func _process(delta: float) -> void:
	_bob_t += delta
	if _mesh_pivot:
		_mesh_pivot.position.y = sin(_bob_t * 2.8) * 0.14
		_mesh_pivot.rotation.y += delta * 1.4

func _on_body_entered(body: Node) -> void:
	if body.has_method("apply_pickup"):
		body.apply_pickup(kind, label_for(kind))
		SFX.play("pickup", -2.0)
		queue_free()

