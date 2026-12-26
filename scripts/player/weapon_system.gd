class_name WeaponSystem
extends Node3D
## Sniper rifle, carbine, knife, grenades, and missiles with raycast ballistics, tracers, and viewmodel.

signal ammo_changed(mag: int, reserve: int, weapon_name: String, reloading: bool)
signal hit_confirmed(headshot: bool, dist_m: float)
signal ordnance_changed(grenades: int, missiles: int, medkits: int)

const ProjectileScript := preload("res://scripts/entities/projectile.gd")

enum Weapon { SNIPER = 0, CARBINE = 1 }

const WEAPON_STATS := [
	{
		"name": "M24 Sniper",
		"damage": 115.0,
		"fire_delay": 0.95,
		"mag_size": 5,
		"reload_time": 1.65,
		"spread": 0.0006,
		"auto": false,
		"sfx": "sniper",
		"recoil": 0.055,
	},
	{
		"name": "CAR-7 Carbine",
		"damage": 38.0,
		"fire_delay": 0.14,
		"mag_size": 24,
		"reload_time": 1.35,
		"spread": 0.012,
		"auto": true,
		"sfx": "carbine",
		"recoil": 0.016,
	},
]

var current: int = Weapon.SNIPER
var mags: Array[int] = [5, 24]
var reserves: Array[int] = [30, 120]
var grenades: int = 3
var missiles: int = 6
var medkits: int = 2
var reloading: bool = false
var damage_multiplier: float = 1.0

var _cooldown: float = 0.0
var _reload_timer: float = 0.0
var _camera: Camera3D
var _owner_player: Node3D
var _viewmodel: Node3D
var _barrel: MeshInstance3D

var base_damage_mult: float = 1.0
var reload_mult: float = 1.0
var mag_bonuses: Array[int] = [0, 0]

func setup(cam: Camera3D, player: Node3D) -> void:
	_camera = cam
	_owner_player = player
	# Apply Armoury upgrades
	base_damage_mult = 1.0 + 0.15 * float(GameState.get_upgrade_level("damage"))
	reload_mult = maxf(0.45, 1.0 - 0.12 * float(GameState.get_upgrade_level("reload")))
	var mag_lvl := GameState.get_upgrade_level("mag")
	mag_bonuses = [mag_lvl, mag_lvl * 4]
	mags = [5 + mag_bonuses[0], 24 + mag_bonuses[1]]
	grenades = 3 + GameState.get_upgrade_level("grenades")
	medkits = 2 + GameState.get_upgrade_level("medkits")
	missiles = 6 + GameState.get_upgrade_level("missiles")
	_build_viewmodel()
	_emit_ammo()
	ordnance_changed.emit(grenades, missiles, medkits)

func _process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown -= delta
	if reloading:
		_reload_timer -= delta
		if _reload_timer <= 0.0:
			_finish_reload()
	# Return viewmodel smoothly
	if _viewmodel:
		_viewmodel.position = _viewmodel.position.lerp(Vector3(0.28, -0.24, -0.45), minf(1.0, delta * 12.0))
		_viewmodel.rotation.x = lerpf(_viewmodel.rotation.x, 0.0, minf(1.0, delta * 10.0))

func set_viewmodel_visible(vis: bool) -> void:
	if _viewmodel:
		_viewmodel.visible = vis

func switch_weapon() -> void:
	reloading = false
	current = Weapon.CARBINE if current == Weapon.SNIPER else Weapon.SNIPER
	_update_viewmodel_style()
	_emit_ammo()

func start_reload() -> void:
	var stats: Dictionary = WEAPON_STATS[current]
	var max_mag := int(stats["mag_size"]) + mag_bonuses[current]
	if reloading or mags[current] >= max_mag or reserves[current] <= 0:
		return
	reloading = true
	_reload_timer = float(stats["reload_time"]) * reload_mult
	SFX.play("reload", -2.0)
	_emit_ammo()

func _finish_reload() -> void:
	var stats: Dictionary = WEAPON_STATS[current]
	var max_mag := int(stats["mag_size"]) + mag_bonuses[current]
	var needed := max_mag - mags[current]
	var taken := mini(needed, reserves[current])
	mags[current] += taken
	reserves[current] -= taken
	reloading = false
	_emit_ammo()

func try_fire(is_auto_hold: bool) -> float:
	var stats: Dictionary = WEAPON_STATS[current]
	if is_auto_hold and not bool(stats["auto"]):
		return 0.0
	if reloading or _cooldown > 0.0:
		return 0.0
	if mags[current] <= 0:
		start_reload()
		return 0.0

	mags[current] -= 1
	_cooldown = float(stats["fire_delay"])
	SFX.play(String(stats["sfx"]), 0.0 if current == Weapon.SNIPER else -3.0, randf_range(0.96, 1.04))

	if _viewmodel:
		_viewmodel.position.z += 0.09
		_viewmodel.rotation.x += 0.08

	_perform_raycast(stats)
	_emit_ammo()
	return float(stats["recoil"])

func _perform_raycast(stats: Dictionary) -> void:
	if _camera == null:
		return
	var origin := _camera.global_position
	var forward := -_camera.global_transform.basis.z
	var spread: float = float(stats["spread"])
	var dir := (forward + Vector3(randf_range(-spread, spread), randf_range(-spread, spread), randf_range(-spread, spread))).normalized()
	var end_pos := origin + dir * 340.0

	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(origin, end_pos)
	q.collision_mask = 1 | 4 | 8  # terrain/walls, enemies, civilians
	if _owner_player is CollisionObject3D:
		q.exclude = [_owner_player.get_rid()]
	var hit := space.intersect_ray(q)
	var tracer_end := end_pos
	if not hit.is_empty():
		tracer_end = hit["position"]
		var collider: Node = hit["collider"]
		var dist_m := origin.distance_to(tracer_end)
		if collider.is_in_group("enemies") and collider.has_method("take_damage"):
			var rel_y: float = tracer_end.y - collider.global_position.y
			var headshot := rel_y >= 1.38
			var dmg := float(stats["damage"]) * base_damage_mult * damage_multiplier * (2.2 if headshot else 1.0)
			collider.take_damage(dmg, headshot, dist_m)
			SFX.play("headshot" if headshot else "hit", 0.0)
			hit_confirmed.emit(headshot, dist_m)
		elif collider.is_in_group("civilians") and collider.has_method("take_damage"):
			collider.take_damage(100.0)
			hit_confirmed.emit(false, dist_m)
		_spawn_impact(tracer_end)
	_spawn_tracer(origin + forward * 0.8 + Vector3(0, -0.05, 0), tracer_end)

func try_knife() -> void:
	if _cooldown > 0.0 or _camera == null:
		return
	_cooldown = 0.45
	SFX.play("knife", -1.0)
	var origin := _camera.global_position
	var forward := -_camera.global_transform.basis.z
	for n in get_tree().get_nodes_in_group("enemies"):
		if not (n is Node3D):
			continue
		var to_e: Vector3 = n.global_position - origin
		var d := to_e.length()
		if d <= 3.2 and to_e.normalized().dot(forward) > 0.35:
			if n.has_method("take_damage"):
				n.take_damage(180.0, true, d)
				hit_confirmed.emit(true, d)

func throw_grenade() -> void:
	if grenades <= 0 or _camera == null:
		return
	grenades -= 1
	ordnance_changed.emit(grenades, missiles, medkits)
	var p: Node3D = ProjectileScript.new()
	var dir := (-_camera.global_transform.basis.z + Vector3(0, 0.25, 0)).normalized()
	p.setup(false, dir * 22.0, _owner_player)
	get_tree().current_scene.add_child(p)
	p.global_position = _camera.global_position + dir * 1.1

func fire_missile() -> void:
	if missiles <= 0 or _camera == null:
		return
	missiles -= 1
	ordnance_changed.emit(grenades, missiles, medkits)
	SFX.play("sniper", 2.0, 0.6)
	var p: Node3D = ProjectileScript.new()
	var dir := -_camera.global_transform.basis.z.normalized()
	p.setup(true, dir * 68.0, _owner_player)
	get_tree().current_scene.add_child(p)
	p.global_position = _camera.global_position + dir * 1.5

func add_ammo(sniper_rounds: int, carbine_rounds: int, extra_missiles: int = 0) -> void:
	reserves[Weapon.SNIPER] += sniper_rounds
	reserves[Weapon.CARBINE] += carbine_rounds
	missiles = mini(10, missiles + extra_missiles)
	_emit_ammo()
	ordnance_changed.emit(grenades, missiles, medkits)

func add_medkits(n: int) -> void:
	medkits += n
	ordnance_changed.emit(grenades, missiles, medkits)

func use_medkit() -> bool:
	if medkits <= 0:
		return false
	medkits -= 1
	ordnance_changed.emit(grenades, missiles, medkits)
	return true

func _emit_ammo() -> void:
	var stats: Dictionary = WEAPON_STATS[current]
	ammo_changed.emit(mags[current], reserves[current], String(stats["name"]), reloading)

func _build_viewmodel() -> void:
	_viewmodel = Node3D.new()
	_viewmodel.position = Vector3(0.28, -0.24, -0.45)
	_camera.add_child(_viewmodel)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.18, 0.20, 0.18)
	body_mat.roughness = 0.55
	var stock_mat := StandardMaterial3D.new()
	stock_mat.albedo_color = Color(0.32, 0.24, 0.16)
	stock_mat.roughness = 0.78

	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.08, 0.10, 0.55)
	body.mesh = bm
	body.material_override = stock_mat
	_viewmodel.add_child(body)

	_barrel = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.018
	cyl.bottom_radius = 0.022
	cyl.height = 0.65
	_barrel.mesh = cyl
	_barrel.rotation_degrees.x = 90.0
	_barrel.position = Vector3(0, 0.03, -0.48)
	_barrel.material_override = body_mat
	_viewmodel.add_child(_barrel)

	var scope_mi := MeshInstance3D.new()
	var sc := CylinderMesh.new()
	sc.top_radius = 0.026
	sc.bottom_radius = 0.026
	sc.height = 0.28
	scope_mi.mesh = sc
	scope_mi.rotation_degrees.x = 90.0
	scope_mi.position = Vector3(0, 0.09, -0.05)
	scope_mi.material_override = body_mat
	_viewmodel.add_child(scope_mi)

func _update_viewmodel_style() -> void:
	if _barrel == null:
		return
	_barrel.scale = Vector3(1, 1.0, 1) if current == Weapon.SNIPER else Vector3(1.2, 0.55, 1.2)

func _spawn_tracer(from_pos: Vector3, to_pos: Vector3) -> void:
	var dist := from_pos.distance_to(to_pos)
	if dist < 2.0:
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.03, 0.03, minf(dist, 28.0))
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.92, 0.55)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.85, 0.35)
	mat.emission_energy_multiplier = 2.5
	mi.material_override = mat
	get_tree().current_scene.add_child(mi)
	mi.global_position = from_pos.lerp(to_pos, 0.25)
	mi.look_at(to_pos, Vector3.UP)
	var tw := mi.create_tween()
	tw.tween_property(mi, "global_position", to_pos, 0.06)
	tw.tween_callback(mi.queue_free)

func _spawn_impact(pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.14
	sp.height = 0.28
	mi.mesh = sp
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.72, 0.28)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.55, 0.15)
	mat.emission_energy_multiplier = 2.0
	mi.material_override = mat
	get_tree().current_scene.add_child(mi)
	mi.global_position = pos
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * 0.1, 0.22)
	tw.tween_callback(mi.queue_free)

