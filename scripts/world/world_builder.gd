class_name WorldBuilder
extends Node3D
## Builds the procedural valley world: lighting, terrain, houses, trees, rocks, traps, gifts, jeep, AI, and player.

signal enemy_killed(enemy_type: String, headshot: bool, dist_m: float, score_delta: int)
signal civilian_hurt()
signal counts_updated(enemies_alive: int, enemies_total: int)

const EnemyAIScript := preload("res://scripts/entities/enemy_ai.gd")
const CivilianAIScript := preload("res://scripts/entities/civilian_ai.gd")
const TankAIScript := preload("res://scripts/entities/tank_ai.gd")
const AerialUnitScript := preload("res://scripts/entities/aerial_unit.gd")
const JeepScript := preload("res://scripts/entities/vehicle_jeep.gd")
const PlayerScript := preload("res://scripts/player/player_controller.gd")

var terrain: TerrainGenerator
var player: Node3D
var jeep: Node3D
var enemies_total: int = 0
var enemies_alive: int = 0
var rng := RandomNumberGenerator.new()

func build_world(world_cfg: Dictionary) -> void:
	var seed_val: int = int(world_cfg.get("seed", 4201))
	rng.seed = seed_val

	_setup_environment(world_cfg)

	# Plan house positions first so terrain flattens gently under them
	var house_positions: Array[Vector2] = [
		Vector2(-38, -28),
		Vector2(42, -34),
		Vector2(-52, 26),
		Vector2(48, 32),
		Vector2(-12, -78),
		Vector2(18, 76),
	]
	var pads: Array[Vector3] = [Vector3(0, 68, 12.0)]
	for hp in house_positions:
		pads.append(Vector3(hp.x, hp.y, 11.0))

	terrain = TerrainGenerator.new()
	terrain.name = "Terrain"
	add_child(terrain)
	terrain.setup(seed_val, world_cfg, pads)

	# Houses + one unique gift inside each house
	var gift_kinds: Array[int] = [
		PickupItem.Kind.FIRST_AID,
		PickupItem.Kind.MEDKITS,
		PickupItem.Kind.AMMO,
		PickupItem.Kind.ARMOUR,
		PickupItem.Kind.DOUBLE_DAMAGE,
		PickupItem.Kind.TRAP_FINDER,
	]
	for i in house_positions.size():
		var hp := house_positions[i]
		var y := terrain.get_height(hp.x, hp.y)
		_spawn_house(Vector3(hp.x, y, hp.y), rng.randf_range(-0.4, 0.4))
		var gift := PickupItem.new()
		gift.setup(gift_kinds[i % gift_kinds.size()])
		gift.position = Vector3(hp.x, y + 0.1, hp.y)
		add_child(gift)

	# Trees
	var tree_count: int = int(world_cfg.get("trees", 100))
	if GameState.quality == GameState.Quality.LOW:
		tree_count = int(tree_count * 0.45)
	_spawn_trees(tree_count, house_positions, world_cfg.get("tree_color", Color(0.14, 0.34, 0.14)))

	# Rocks
	_spawn_rocks(int(world_cfg.get("rocks", 40)), house_positions)

	# Spike traps
	var trap_count: int = int(world_cfg.get("traps", 14))
	for i in trap_count:
		var tx := rng.randf_range(-95.0, 95.0)
		var tz := rng.randf_range(-95.0, 52.0)
		if _near_any(Vector2(tx, tz), house_positions, 9.0):
			continue
		if Vector2(tx, tz - 68.0).length() < 16.0:
			continue
		var trap := SpikeTrap.new()
		trap.position = Vector3(tx, terrain.get_height(tx, tz) - 0.04, tz)
		add_child(trap)

	# Drivable Jeep near player spawn
	jeep = JeepScript.new()
	jeep.name = "Jeep"
	var jx := 9.0
	var jz := 60.0
	jeep.position = Vector3(jx, terrain.get_height(jx, jz) + 0.6, jz)
	add_child(jeep)

	# Player spawn on ridge overlooking Green Valley
	player = PlayerScript.new()
	player.name = "Player"
	var px := 0.0
	var pz := 68.0
	player.position = Vector3(px, terrain.get_height(px, pz) + 0.1, pz)
	player.set("terrain", terrain)
	add_child(player)

	# Enemies: Soldiers + Robots + Tanks
	var num_soldiers: int = int(world_cfg.get("soldiers", 10))
	var num_robots: int = int(world_cfg.get("robots", 6))
	var num_tanks: int = int(world_cfg.get("tanks", 1))
	if GameState.quality == GameState.Quality.LOW:
		num_soldiers = maxi(6, int(num_soldiers * 0.75))
		num_robots = maxi(4, int(num_robots * 0.75))
	enemies_total = num_soldiers + num_robots + num_tanks
	enemies_alive = enemies_total

	for i in num_soldiers:
		var pos := _random_enemy_pos(house_positions)
		var e: Node3D = EnemyAIScript.new()
		e.set("is_robot", false)
		e.set("terrain", terrain)
		e.set("target_player", player)
		e.position = pos
		e.connect("died", _on_enemy_died)
		add_child(e)

	for i in num_robots:
		var pos := _random_enemy_pos(house_positions)
		var e: Node3D = EnemyAIScript.new()
		e.set("is_robot", true)
		e.set("terrain", terrain)
		e.set("target_player", player)
		e.position = pos
		e.connect("died", _on_enemy_died)
		add_child(e)

	for i in num_tanks:
		var tx := rng.randf_range(-65.0, 65.0)
		var tz := rng.randf_range(-78.0, 12.0)
		var tk: Node3D = TankAIScript.new()
		tk.set("terrain", terrain)
		tk.set("target_player", player)
		tk.position = Vector3(tx, terrain.get_height(tx, tz) + 0.5, tz)
		tk.connect("died", _on_enemy_died)
		add_child(tk)

	# Birds & Drones (bonus targets, not required for mission completion)
	var num_drones: int = int(world_cfg.get("drones", 4))
	for i in num_drones:
		var au: Node3D = AerialUnitScript.new()
		var kind := AerialUnit.Kind.DRONE if i % 3 == 0 else (AerialUnit.Kind.RED_BIRD if i == 1 else AerialUnit.Kind.HAWK)
		au.call("setup", kind, player, Vector3(rng.randf_range(-30.0, 30.0), rng.randf_range(22.0, 34.0), rng.randf_range(-40.0, 10.0)), rng.randf_range(28.0, 56.0), rng.randf_range(0.0, TAU))
		add_child(au)

	# Civilians
	var num_civ: int = int(world_cfg.get("civilians", 8))
	for i in num_civ:
		var hp := house_positions[i % house_positions.size()]
		var cx := hp.x + rng.randf_range(-10.0, 10.0)
		var cz := hp.y + rng.randf_range(-10.0, 10.0)
		var c: Node3D = CivilianAIScript.new()
		c.set("terrain", terrain)
		c.position = Vector3(cx, terrain.get_height(cx, cz) + 0.1, cz)
		c.connect("civilian_shot", _on_civilian_shot)
		add_child(c)

	counts_updated.emit(enemies_alive, enemies_total)

func _random_enemy_pos(house_positions: Array[Vector2]) -> Vector3:
	if rng.randf() < 0.5 and not house_positions.is_empty():
		var hp := house_positions[rng.randi() % house_positions.size()]
		var x := hp.x + rng.randf_range(-18.0, 18.0)
		var z := hp.y + rng.randf_range(-18.0, 18.0)
		return Vector3(x, terrain.get_height(x, z) + 0.1, z)
	var x := rng.randf_range(-95.0, 95.0)
	var z := rng.randf_range(-95.0, 32.0)
	return Vector3(x, terrain.get_height(x, z) + 0.1, z)

func _on_enemy_died(enemy_pos: Vector3, is_robot: bool, headshot: bool, dist_m: float) -> void:
	enemies_alive = maxi(0, enemies_alive - 1)
	var base := 150 if is_robot else 100
	var bonus := (75 if headshot else 0) + (int(dist_m) if dist_m >= 60.0 else 0)
	var loot := PickupItem.new()
	loot.setup(PickupItem.Kind.LOOT_PACK)
	loot.position = Vector3(enemy_pos.x, terrain.get_height(enemy_pos.x, enemy_pos.z) + 0.1, enemy_pos.z)
	add_child(loot)
	enemy_killed.emit("Robot" if is_robot else "Soldier", headshot, dist_m, base + bonus)
	counts_updated.emit(enemies_alive, enemies_total)

func _on_civilian_shot() -> void:
	civilian_hurt.emit()

func _setup_environment(cfg: Dictionary) -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = cfg.get("sky_top", Color(0.24, 0.49, 0.82))
	sky_mat.sky_horizon_color = cfg.get("sky_horizon", Color(0.76, 0.86, 0.94))
	sky_mat.ground_bottom_color = cfg.get("ground_low", Color(0.24, 0.42, 0.18))
	sky_mat.ground_horizon_color = cfg.get("fog_color", Color(0.72, 0.82, 0.88))
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.75
	env.fog_enabled = true
	env.fog_light_color = cfg.get("fog_color", Color(0.72, 0.82, 0.88))
	env.fog_density = float(cfg.get("fog_density", 0.0022))
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_energy = float(cfg.get("sun_energy", 1.35))
	sun.light_color = cfg.get("sun_color", Color(1.0, 0.96, 0.86))
	sun.rotation_degrees = Vector3(-42, 34, 0)
	sun.shadow_enabled = GameState.quality >= GameState.Quality.MEDIUM
	sun.directional_shadow_max_distance = 160.0 if GameState.quality == GameState.Quality.HIGH else 95.0
	add_child(sun)

func _spawn_house(pos: Vector3, yaw: float) -> void:
	var h := Node3D.new()
	h.position = pos
	h.rotation.y = yaw
	add_child(h)

	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.84, 0.79, 0.70)
	wall_mat.roughness = 0.9
	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = Color(0.56, 0.24, 0.16)
	roof_mat.roughness = 0.82
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.42, 0.34, 0.26)

	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	h.add_child(body)

	# Floor slab
	_add_box(body, Vector3(0, 0.12, 0), Vector3(7.6, 0.25, 6.4), floor_mat)
	# Back wall
	_add_box(body, Vector3(0, 1.75, -3.05), Vector3(7.6, 3.3, 0.3), wall_mat)
	# Left & Right walls
	_add_box(body, Vector3(-3.65, 1.75, 0), Vector3(0.3, 3.3, 6.4), wall_mat)
	_add_box(body, Vector3(3.65, 1.75, 0), Vector3(0.3, 3.3, 6.4), wall_mat)
	# Front wall with wide doorway
	_add_box(body, Vector3(-2.35, 1.75, 3.05), Vector3(2.9, 3.3, 0.3), wall_mat)
	_add_box(body, Vector3(2.35, 1.75, 3.05), Vector3(2.9, 3.3, 0.3), wall_mat)
	_add_box(body, Vector3(0, 2.95, 3.05), Vector3(1.8, 0.9, 0.3), wall_mat)
	# Roof
	_add_box(body, Vector3(0, 3.55, 0), Vector3(8.4, 0.45, 7.2), roof_mat)

func _add_box(parent: StaticBody3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	parent.add_child(cs)

func _spawn_trees(count: int, houses: Array[Vector2], leaf_color: Color = Color(0.14, 0.34, 0.14)) -> void:
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.30, 0.20, 0.12)
	trunk_mat.roughness = 0.95
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = leaf_color
	leaf_mat.roughness = 0.85

	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.18
	trunk_mesh.bottom_radius = 0.32
	trunk_mesh.height = 3.2
	var cone_mesh := CylinderMesh.new()
	cone_mesh.top_radius = 0.05
	cone_mesh.bottom_radius = 2.1
	cone_mesh.height = 5.4

	var root := Node3D.new()
	root.name = "Trees"
	add_child(root)

	for i in count:
		var tx := rng.randf_range(-132.0, 132.0)
		var tz := rng.randf_range(-132.0, 132.0)
		if absf(tx - sin(tz * 0.025) * 18.0) < 9.0:
			continue
		if _near_any(Vector2(tx, tz), houses, 10.5):
			continue
		if Vector2(tx, tz - 68.0).length() < 12.0:
			continue
		var s := rng.randf_range(0.85, 1.45)
		var ty := terrain.get_height(tx, tz)
		var t := Node3D.new()
		t.position = Vector3(tx, ty, tz)
		t.scale = Vector3.ONE * s
		root.add_child(t)

		var trunk := MeshInstance3D.new()
		trunk.mesh = trunk_mesh
		trunk.position = Vector3(0, 1.6, 0)
		trunk.material_override = trunk_mat
		t.add_child(trunk)

		var crown := MeshInstance3D.new()
		crown.mesh = cone_mesh
		crown.position = Vector3(0, 4.9, 0)
		crown.material_override = leaf_mat
		t.add_child(crown)

		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.35
		cyl.height = 3.2
		cs.shape = cyl
		cs.position = Vector3(0, 1.6, 0)
		sb.add_child(cs)
		t.add_child(sb)

func _spawn_rocks(count: int, houses: Array[Vector2]) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.46, 0.45, 0.43)
	mat.roughness = 0.94
	var mesh := SphereMesh.new()
	mesh.radial_segments = 8
	mesh.rings = 5

	var root := Node3D.new()
	root.name = "Rocks"
	add_child(root)

	for i in count:
		var rx := rng.randf_range(-128.0, 128.0)
		var rz := rng.randf_range(-128.0, 128.0)
		if _near_any(Vector2(rx, rz), houses, 9.0):
			continue
		var s := Vector3(rng.randf_range(1.2, 3.2), rng.randf_range(0.8, 2.0), rng.randf_range(1.2, 3.0))
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
		sb.position = Vector3(rx, terrain.get_height(rx, rz) + s.y * 0.25, rz)
		sb.rotation.y = rng.randf_range(0, TAU)
		root.add_child(sb)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.scale = s
		mi.material_override = mat
		sb.add_child(mi)
		var cs := CollisionShape3D.new()
		var sp := SphereShape3D.new()
		sp.radius = maxf(s.x, s.z) * 0.45
		cs.shape = sp
		sb.add_child(cs)

func _near_any(p: Vector2, list: Array[Vector2], radius: float) -> bool:
	for item in list:
		if p.distance_to(item) < radius:
			return true
	return false

