class_name TerrainGenerator
extends Node3D
## Procedural valley heightmap with mesh, trimesh collision, vertex coloring, and fast height queries.

const WORLD_SIZE := 320.0
const HALF_SIZE := WORLD_SIZE * 0.5
const GRID_RES := 96  # Fast on mobile while still crisp

var _noise_main := FastNoiseLite.new()
var _noise_detail := FastNoiseLite.new()
var _flat_pads: Array[Vector3] = []  # x, z, radius

func setup(seed_val: int, world_cfg: Dictionary, pads: Array[Vector3] = []) -> void:
	_flat_pads = pads
	_noise_main.seed = seed_val
	_noise_main.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise_main.frequency = 0.0085
	_noise_main.fractal_octaves = 4

	_noise_detail.seed = seed_val + 77
	_noise_detail.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise_detail.frequency = 0.032
	_noise_detail.fractal_octaves = 2

	_build_mesh(world_cfg)

func get_height(x: float, z: float) -> float:
	var dist_edge := maxf(absf(x), absf(z)) / HALF_SIZE
	var bowl := clampf((dist_edge - 0.52) / 0.48, 0.0, 1.0)
	var ridge := bowl * bowl * 28.0
	var base := _noise_main.get_noise_2d(x, z) * 14.0
	var detail := _noise_detail.get_noise_2d(x, z) * 2.2
	var h := base + detail + ridge
	# Gentle river/dirt road depression along center Z
	var road_d := absf(x - sin(z * 0.025) * 18.0)
	if road_d < 7.0:
		var t := 1.0 - road_d / 7.0
		h = lerpf(h, 0.0, t * t * 0.6)
	# Flatten house/spawn pads slightly
	for pad in _flat_pads:
		var d := Vector2(x - pad.x, z - pad.y).length()
		if d < pad.z:
			var t := 1.0 - d / pad.z
			h = lerpf(h, _raw_height(pad.x, pad.y), smoothstep(0.0, 1.0, t))
	return h

func _raw_height(x: float, z: float) -> float:
	var dist_edge := maxf(absf(x), absf(z)) / HALF_SIZE
	var bowl := clampf((dist_edge - 0.52) / 0.48, 0.0, 1.0)
	return _noise_main.get_noise_2d(x, z) * 14.0 + bowl * bowl * 28.0

func _build_mesh(cfg: Dictionary) -> void:
	var c_low: Color = cfg.get("ground_low", Color(0.24, 0.42, 0.18))
	var c_mid: Color = cfg.get("ground_mid", Color(0.32, 0.48, 0.22))
	var c_high: Color = cfg.get("ground_high", Color(0.45, 0.43, 0.36))
	var c_road := Color(0.48, 0.40, 0.28)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var step := WORLD_SIZE / float(GRID_RES)
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	verts.resize((GRID_RES + 1) * (GRID_RES + 1))
	cols.resize((GRID_RES + 1) * (GRID_RES + 1))

	for gz in GRID_RES + 1:
		for gx in GRID_RES + 1:
			var x := -HALF_SIZE + gx * step
			var z := -HALF_SIZE + gz * step
			var y := get_height(x, z)
			var idx := gz * (GRID_RES + 1) + gx
			verts[idx] = Vector3(x, y, z)
			var h_norm := clampf((y + 8.0) / 30.0, 0.0, 1.0)
			var col := c_low.lerp(c_mid, clampf(h_norm * 1.6, 0.0, 1.0))
			col = col.lerp(c_high, clampf((h_norm - 0.55) * 2.2, 0.0, 1.0))
			var road_d := absf(x - sin(z * 0.025) * 18.0)
			if road_d < 5.5:
				col = col.lerp(c_road, (1.0 - road_d / 5.5) * 0.85)
			cols[idx] = col

	for gz in GRID_RES:
		for gx in GRID_RES:
			var i0 := gz * (GRID_RES + 1) + gx
			var i1 := i0 + 1
			var i2 := i0 + (GRID_RES + 1)
			var i3 := i2 + 1
			# Triangle 1
			st.set_color(cols[i0]); st.add_vertex(verts[i0])
			st.set_color(cols[i1]); st.add_vertex(verts[i1])
			st.set_color(cols[i2]); st.add_vertex(verts[i2])
			# Triangle 2
			st.set_color(cols[i1]); st.add_vertex(verts[i1])
			st.set_color(cols[i3]); st.add_vertex(verts[i3])
			st.set_color(cols[i2]); st.add_vertex(verts[i2])

	st.generate_normals()
	var mesh := st.commit()

	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.92
	mat.metallic = 0.0

	var mi := MeshInstance3D.new()
	mi.name = "TerrainMesh"
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	body.collision_layer = 1
	body.collision_mask = 0
	var col_shape := CollisionShape3D.new()
	col_shape.shape = mesh.create_trimesh_shape()
	body.add_child(col_shape)
	add_child(body)

