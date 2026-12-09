class_name MapBuilder
extends Node3D

const TILE_SIZE := 3.0
const PLATEAU_Y := 0.36

enum TileType {
	GRASS,
	ROAD,
	RIVER,
	BRIDGE,
	SPAWN,
	CITADEL,
	SCENIC,
}

var grid_w := 18
var grid_h := 12
var paths: Array = []
var river_cols: Array[int] = [8]
var river_rows: Array[int] = []
var citadel_coord := Vector2i(17, 7)
var citadels_list: Array[Vector2i] = []
var rune_tiles: Dictionary = {}
var obstacle_cells: Dictionary = {}
var _bank_coord := Vector2i(17, 5)

var tile_grid: Array = []
var buildable_grid: Array = []
var road_cells: Dictionary = {}
var river_cells: Dictionary = {}
var world_paths: Array = []
var path_lengths_list: Array = []
var total_path_lengths: Array[float] = []

var build_grid_overlay: Node3D
var _tile_overlays: Dictionary = {}
var _mat_grass: ShaderMaterial
var _mat_road: ShaderMaterial
var _mat_cliff: StandardMaterial3D
var _biome: Dictionary = {}
var _rune_visuals: Array[Dictionary] = []
var _rune_fx: Array[Dictionary] = []
var _rune_anim_time := 0.0
var _portal_rings: Array[MeshInstance3D] = []
var _portal_positions: Array[Vector3] = []
var active_portals: Array[int] = []


func clear_map() -> void:
	for c in get_children():
		c.queue_free()
	tile_grid.clear()
	buildable_grid.clear()
	road_cells.clear()
	river_cells.clear()
	citadels_list.clear()
	rune_tiles.clear()
	obstacle_cells.clear()
	world_paths.clear()
	path_lengths_list.clear()
	total_path_lengths.clear()
	_tile_overlays.clear()
	_rune_visuals.clear()
	_rune_fx.clear()
	_rune_anim_time = 0.0
	_portal_rings.clear()
	_portal_positions.clear()
	active_portals.clear()
	build_grid_overlay = null


func build_map(level_def: Dictionary) -> void:
	clear_map()
	grid_w = int(level_def["grid_w"])
	grid_h = int(level_def["grid_h"])
	paths = level_def["paths"]
	river_cols.clear()
	for rc in level_def.get("river_cols", []):
		river_cols.append(int(rc))
	river_rows.clear()
	for rr in level_def.get("river_rows", []):
		river_rows.append(int(rr))
	if level_def.has("citadels"):
		for cc in level_def["citadels"]:
			citadels_list.append(cc)
	elif level_def.has("citadel"):
		citadels_list.append(level_def["citadel"])
	if not citadels_list.is_empty():
		citadel_coord = citadels_list[0]
	for rt in level_def.get("rune_tiles", []):
		rune_tiles[rt["pos"]] = str(rt["type"])
	for oc in level_def.get("obstacles", []):
		obstacle_cells[oc] = true
	_biome = CampaignData.get_biome(level_def["biome"])

	_init_grid()
	_load_materials()
	_build_terrain_meshes()
	_build_river_and_bridges()
	_build_landmarks_and_foliage()
	_build_tactical_overlay()


func get_rune_at(g: Vector2i) -> String:
	return str(rune_tiles.get(g, ""))


func get_bank_world() -> Vector3:
	return tile_to_world(_bank_coord.x, _bank_coord.y, PLATEAU_Y)


func tile_to_world(gx: int, gz: int, y: float = 0.0) -> Vector3:
	return Vector3((float(gx) + 0.5) * TILE_SIZE, y, (float(gz) + 0.5) * TILE_SIZE)


func world_to_tile(pos: Vector3) -> Vector2i:
	return Vector2i(int(floor(pos.x / TILE_SIZE)), int(floor(pos.z / TILE_SIZE)))


func is_in_bounds(g: Vector2i) -> bool:
	return g.x >= 0 and g.x < grid_w and g.y >= 0 and g.y < grid_h


func is_buildable(g: Vector2i) -> bool:
	if not is_in_bounds(g):
		return false
	return buildable_grid[g.y][g.x]


func get_tile_type(g: Vector2i) -> int:
	if not is_in_bounds(g):
		return TileType.SCENIC
	return tile_grid[g.y][g.x]


func set_build_overlay_visible(visible_flag: bool) -> void:
	if build_grid_overlay:
		build_grid_overlay.visible = visible_flag


func get_portal_world_positions() -> Array[Vector3]:
	return _portal_positions


func set_active_portals(indices: Array) -> void:
	active_portals.clear()
	for idx in indices:
		active_portals.append(int(idx))
	for i in range(_portal_rings.size()):
		var ring := _portal_rings[i]
		if not is_instance_valid(ring):
			continue
		var is_act := active_portals.has(i)
		ring.scale = Vector3(1.22, 1.0, 1.22) if is_act else Vector3(0.84, 1.0, 0.84)
		var mat := ring.material_override as StandardMaterial3D
		if mat:
			if is_act:
				mat.albedo_color = Color(1.0, 0.36, 0.16)
				mat.emission = Color(1.0, 0.36, 0.16)
				mat.emission_energy_multiplier = 3.2
			else:
				mat.albedo_color = Color(0.28, 0.34, 0.42)
				mat.emission = Color(0.20, 0.26, 0.34)
				mat.emission_energy_multiplier = 0.35


func get_path_count() -> int:
	return world_paths.size()


func get_total_path_length(path_idx: int) -> float:
	if path_idx < 0 or path_idx >= total_path_lengths.size():
		return 1.0
	return total_path_lengths[path_idx]


func get_path_position(path_idx: int, dist: float) -> Dictionary:
	var p_idx := clampi(path_idx, 0, world_paths.size() - 1)
	var wps: PackedVector3Array = world_paths[p_idx]
	var lens: PackedFloat32Array = path_lengths_list[p_idx]
	var total_len: float = total_path_lengths[p_idx]
	var d := clampf(dist, 0.0, total_len)
	for i in range(lens.size()):
		var seg_len := lens[i]
		if d <= seg_len or i == lens.size() - 1:
			var a := wps[i]
			var b := wps[i + 1]
			var t := clampf(d / maxf(0.001, seg_len), 0.0, 1.0)
			return {"pos": a.lerp(b, t), "dir": (b - a).normalized()}
		d -= seg_len
	return {"pos": wps[wps.size() - 1], "dir": Vector3.RIGHT}


func _init_grid() -> void:
	for z in range(grid_h):
		var row := []
		var brow := []
		for x in range(grid_w):
			row.append(TileType.GRASS)
			brow.append(false)
		tile_grid.append(row)
		buildable_grid.append(brow)

	for rcol in river_cols:
		if rcol > 0 and rcol < grid_w - 1:
			for z in range(grid_h):
				tile_grid[z][rcol] = TileType.RIVER
				river_cells[Vector2i(rcol, z)] = true

	for rrow in river_rows:
		if rrow > 0 and rrow < grid_h - 1:
			for x in range(grid_w):
				tile_grid[rrow][x] = TileType.RIVER
				river_cells[Vector2i(x, rrow)] = true

	# Carve all paths (1 to 6 paths)
	for path_arr in paths:
		for i in range(path_arr.size() - 1):
			var a: Vector2i = path_arr[i]
			var b: Vector2i = path_arr[i + 1]
			var step := Vector2i(signi(b.x - a.x), signi(b.y - a.y))
			var cur := a
			while true:
				if river_cells.has(cur):
					tile_grid[cur.y][cur.x] = TileType.BRIDGE
				else:
					tile_grid[cur.y][cur.x] = TileType.ROAD
				road_cells[cur] = true
				if cur == b:
					break
				cur += step

	# Landmarks: Portals at start of every path, Citadels at every goal
	for path_arr in paths:
		var sp: Vector2i = path_arr[0]
		tile_grid[sp.y][sp.x] = TileType.SPAWN

	for cit in citadels_list:
		tile_grid[cit.y][cit.x] = TileType.CITADEL

	for oc in obstacle_cells.keys():
		if is_in_bounds(oc) and tile_grid[oc.y][oc.x] == TileType.GRASS:
			tile_grid[oc.y][oc.x] = TileType.SCENIC

	_bank_coord = _pick_bank_coord()

	# Border scenic forest/cliff rim (skip near portals, citadels, runes, and bank landmark)
	for z in range(grid_h):
		for x in range(grid_w):
			if (x == 0 or x == grid_w - 1 or z == 0 or z == grid_h - 1) and tile_grid[z][x] == TileType.GRASS:
				var c := Vector2i(x, z)
				var near_landmark := maxi(absi(c.x - _bank_coord.x), absi(c.y - _bank_coord.y)) <= 1 or rune_tiles.has(c)
				if not near_landmark:
					for cit in citadels_list:
						if maxi(absi(c.x - cit.x), absi(c.y - cit.y)) <= 2:
							near_landmark = true
							break
				if not near_landmark:
					for path_arr in paths:
						var sp: Vector2i = path_arr[0]
						if maxi(absi(c.x - sp.x), absi(c.y - sp.y)) <= 1:
							near_landmark = true
							break
				if not near_landmark:
					tile_grid[z][x] = TileType.SCENIC

	# Buildable tiles within 2 tiles of any road (and any grass rune tile)
	for z in range(1, grid_h - 1):
		for x in range(1, grid_w - 1):
			if tile_grid[z][x] != TileType.GRASS:
				continue
			var pos_v := Vector2i(x, z)
			var near_road := rune_tiles.has(pos_v)
			if not near_road:
				for rc in road_cells.keys():
					var dx := absi(x - rc.x)
					var dz := absi(z - rc.y)
					if maxi(dx, dz) <= 2:
						near_road = true
						break
			buildable_grid[z][x] = near_road

	# Build world waypoints for each path
	for path_arr in paths:
		var wps := PackedVector3Array()
		var lens := PackedFloat32Array()
		var tot := 0.0
		for i in range(path_arr.size()):
			var c: Vector2i = path_arr[i]
			var wp := tile_to_world(c.x, c.y, 0.02)
			if i == 0 and path_arr.size() > 1:
				var next_c: Vector2i = path_arr[1]
				var step_dir := Vector2i(signi(next_c.x - c.x), signi(next_c.y - c.y))
				wp -= Vector3(float(step_dir.x), 0.0, float(step_dir.y)) * 0.4
			wps.append(wp)
		for i in range(wps.size() - 1):
			var seg := wps[i].distance_to(wps[i + 1])
			lens.append(seg)
			tot += seg
		world_paths.append(wps)
		path_lengths_list.append(lens)
		total_path_lengths.append(tot)


func _pick_bank_coord() -> Vector2i:
	var c0 := citadel_coord
	var offsets := [
		Vector2i(0, -2), Vector2i(0, 2), Vector2i(-2, -2), Vector2i(-2, 2),
		Vector2i(2, -2), Vector2i(2, 2), Vector2i(-2, -1), Vector2i(-2, 1),
		Vector2i(1, -2), Vector2i(1, 2), Vector2i(-1, -2), Vector2i(-1, 2),
	]
	for off: Vector2i in offsets:
		var cand: Vector2i = c0 + off
		if is_in_bounds(cand) and tile_grid[cand.y][cand.x] == TileType.GRASS and not rune_tiles.has(cand) and not obstacle_cells.has(cand):
			return cand
	for r in range(2, 6):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var cand := c0 + Vector2i(dx, dz)
				if is_in_bounds(cand) and tile_grid[cand.y][cand.x] == TileType.GRASS and not rune_tiles.has(cand) and not obstacle_cells.has(cand):
					return cand
	return Vector2i(clampi(c0.x, 1, grid_w - 2), clampi(c0.y - 2, 1, grid_h - 2))


func _load_materials() -> void:
	var grass_tex := load("res://assets/textures/grass_lordaeron.png") as Texture2D
	var road_tex := load("res://assets/textures/cobblestone_road.png") as Texture2D
	var cliff_tex := load("res://assets/textures/cliff_stone.png") as Texture2D

	var grass_shader := load("res://shaders/terrain_biome.gdshader") as Shader
	_mat_grass = ShaderMaterial.new()
	_mat_grass.shader = grass_shader
	_mat_grass.set_shader_parameter("albedo_tex", grass_tex)
	_mat_grass.set_shader_parameter("biome_tint", _biome.get("grass", Color(0.95, 1.0, 0.92)))
	_mat_grass.set_shader_parameter("biome_blend", float(_biome.get("grass_blend", 0.0)))
	_mat_grass.set_shader_parameter("uv_scale", 0.14)
	_mat_grass.set_shader_parameter("roughness_val", 0.90)

	var road_shader := load("res://shaders/road_detail.gdshader") as Shader
	_mat_road = ShaderMaterial.new()
	_mat_road.shader = road_shader
	_mat_road.set_shader_parameter("albedo_tex", road_tex)
	_mat_road.set_shader_parameter("road_tint", _biome.get("road", Color(0.96, 0.92, 0.86)))
	var gcol: Color = _biome.get("grass", Color(0.95, 1.0, 0.92))
	_mat_road.set_shader_parameter("moss_tint", Color(0.20 * gcol.r, 0.26 * gcol.g, 0.16 * gcol.b, 1.0))
	_mat_road.set_shader_parameter("uv_scale", 0.36)

	_mat_cliff = StandardMaterial3D.new()
	_mat_cliff.albedo_texture = cliff_tex
	_mat_cliff.albedo_color = _biome.get("cliff", Color(0.84, 0.80, 0.74))
	_mat_cliff.roughness = 0.92
	_mat_cliff.uv1_scale = Vector3(0.45, 0.45, 0.45)
	_mat_cliff.uv1_triplanar = true


func _build_terrain_meshes() -> void:
	var river_floor := MeshInstance3D.new()
	var floor_box := BoxMesh.new()
	floor_box.size = Vector3(grid_w * TILE_SIZE + 160.0, 0.6, grid_h * TILE_SIZE + 160.0)
	river_floor.mesh = floor_box
	var mat_bed := StandardMaterial3D.new()
	var deep_c: Color = _biome.get("water_deep", Color(0.18, 0.24, 0.22))
	mat_bed.albedo_color = Color(deep_c.r * 0.65, deep_c.g * 0.65, deep_c.b * 0.65)
	mat_bed.roughness = 0.95
	river_floor.material_override = mat_bed
	river_floor.position = Vector3(grid_w * TILE_SIZE * 0.5, -0.95, grid_h * TILE_SIZE * 0.5)
	add_child(river_floor)

	var st_road := SurfaceTool.new()
	st_road.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_grass := SurfaceTool.new()
	st_grass.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_cliff := SurfaceTool.new()
	st_cliff.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Outer grass skirt beyond playable map (wide enough for full-map view on 28x20)
	_add_quad(st_grass, Vector3(-80.0, PLATEAU_Y, -80.0), Vector3(grid_w * TILE_SIZE + 80.0, PLATEAU_Y, 0.0))
	_add_quad(st_grass, Vector3(-80.0, PLATEAU_Y, grid_h * TILE_SIZE), Vector3(grid_w * TILE_SIZE + 80.0, PLATEAU_Y, grid_h * TILE_SIZE + 80.0))
	_add_quad(st_grass, Vector3(-80.0, PLATEAU_Y, 0.0), Vector3(0.0, PLATEAU_Y, grid_h * TILE_SIZE))
	_add_quad(st_grass, Vector3(grid_w * TILE_SIZE, PLATEAU_Y, 0.0), Vector3(grid_w * TILE_SIZE + 80.0, PLATEAU_Y, grid_h * TILE_SIZE))

	for z in range(grid_h):
		for x in range(grid_w):
			var t: int = tile_grid[z][x]
			var x0 := x * TILE_SIZE
			var z0 := z * TILE_SIZE
			var x1 := x0 + TILE_SIZE
			var z1 := z0 + TILE_SIZE
			if t == TileType.ROAD or t == TileType.SPAWN or t == TileType.CITADEL:
				_add_quad(st_road, Vector3(x0, 0.0, z0), Vector3(x1, 0.0, z1))
			elif t == TileType.GRASS or t == TileType.SCENIC:
				_add_quad(st_grass, Vector3(x0, PLATEAU_Y, z0), Vector3(x1, PLATEAU_Y, z1))
				var skirt_bottom := -0.65
				for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nx: int = x + dir.x
					var nz: int = z + dir.y
					var nt: int = TileType.SCENIC
					if nx >= 0 and nx < grid_w and nz >= 0 and nz < grid_h:
						nt = tile_grid[nz][nx]
					if nt == TileType.ROAD or nt == TileType.RIVER or nt == TileType.BRIDGE or nt == TileType.SPAWN or nt == TileType.CITADEL:
						var bottom := 0.0 if (nt != TileType.RIVER and nt != TileType.BRIDGE) else skirt_bottom
						_add_wall(st_cliff, x0, z0, x1, z1, dir, PLATEAU_Y, bottom)

	var road_mesh := MeshInstance3D.new()
	st_road.generate_normals()
	road_mesh.mesh = st_road.commit()
	road_mesh.material_override = _mat_road
	add_child(road_mesh)

	var grass_mesh := MeshInstance3D.new()
	st_grass.generate_normals()
	grass_mesh.mesh = st_grass.commit()
	grass_mesh.material_override = _mat_grass
	add_child(grass_mesh)

	var cliff_mesh := MeshInstance3D.new()
	st_cliff.generate_normals()
	cliff_mesh.mesh = st_cliff.commit()
	cliff_mesh.material_override = _mat_cliff
	cliff_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(cliff_mesh)

	# Batched MultiMesh corner pegs on buildable tiles (single draw call)
	var peg_transforms: Array[Transform3D] = []
	var off := TILE_SIZE * 0.42
	for z in range(grid_h):
		for x in range(grid_w):
			if buildable_grid[z][x]:
				var center := tile_to_world(x, z, PLATEAU_Y + 0.02)
				for ox in [-off, off]:
					for oz in [-off, off]:
						peg_transforms.append(Transform3D(Basis.IDENTITY, center + Vector3(ox, 0.0, oz)))

	if not peg_transforms.is_empty():
		var peg_mesh := BoxMesh.new()
		peg_mesh.size = Vector3(0.15, 0.06, 0.15)
		var peg_mat := StandardMaterial3D.new()
		peg_mat.albedo_color = Color(0.56, 0.50, 0.38)
		peg_mat.metallic = 0.28
		peg_mat.roughness = 0.72
		peg_mesh.material = peg_mat

		var mm_pegs := MultiMesh.new()
		mm_pegs.transform_format = MultiMesh.TRANSFORM_3D
		mm_pegs.mesh = peg_mesh
		mm_pegs.instance_count = peg_transforms.size()
		for i in range(peg_transforms.size()):
			mm_pegs.set_instance_transform(i, peg_transforms[i])

		var pegs_mmi := MultiMeshInstance3D.new()
		pegs_mmi.name = "BuildCornerPegs"
		pegs_mmi.multimesh = mm_pegs
		pegs_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(pegs_mmi)


func _add_quad(st: SurfaceTool, p0: Vector3, p1: Vector3) -> void:
	var a := Vector3(p0.x, p0.y, p0.z)
	var b := Vector3(p1.x, p0.y, p0.z)
	var c := Vector3(p1.x, p0.y, p1.z)
	var d := Vector3(p0.x, p0.y, p1.z)
	st.set_uv(Vector2(0, 0)); st.add_vertex(a)
	st.set_uv(Vector2(1, 0)); st.add_vertex(b)
	st.set_uv(Vector2(1, 1)); st.add_vertex(c)
	st.set_uv(Vector2(0, 0)); st.add_vertex(a)
	st.set_uv(Vector2(1, 1)); st.add_vertex(c)
	st.set_uv(Vector2(0, 1)); st.add_vertex(d)


func _add_wall(st: SurfaceTool, x0: float, z0: float, x1: float, z1: float, dir: Vector2i, y_top: float, y_bot: float) -> void:
	var a: Vector3
	var b: Vector3
	if dir == Vector2i(1, 0):
		a = Vector3(x1, y_top, z0); b = Vector3(x1, y_top, z1)
	elif dir == Vector2i(-1, 0):
		a = Vector3(x0, y_top, z1); b = Vector3(x0, y_top, z0)
	elif dir == Vector2i(0, 1):
		a = Vector3(x1, y_top, z1); b = Vector3(x0, y_top, z1)
	else:
		a = Vector3(x0, y_top, z0); b = Vector3(x1, y_top, z0)
	var c := Vector3(b.x, y_bot, b.z)
	var d := Vector3(a.x, y_bot, a.z)
	st.set_uv(Vector2(0, 0)); st.add_vertex(a)
	st.set_uv(Vector2(1, 0)); st.add_vertex(b)
	st.set_uv(Vector2(1, 1)); st.add_vertex(c)
	st.set_uv(Vector2(0, 0)); st.add_vertex(a)
	st.set_uv(Vector2(1, 1)); st.add_vertex(c)
	st.set_uv(Vector2(0, 1)); st.add_vertex(d)


func _build_river_and_bridges() -> void:
	var water_shader := load("res://shaders/water.gdshader")
	var bridge_scene := load("res://assets/models/env/bridge.glb") as PackedScene
	var bridged := {}

	for rcol in river_cols:
		var water_mesh := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(TILE_SIZE * 1.06, grid_h * TILE_SIZE + 160.0)
		plane.subdivide_width = 6
		plane.subdivide_depth = 48
		water_mesh.mesh = plane
		var water_mat := ShaderMaterial.new()
		water_mat.shader = water_shader
		water_mat.set_shader_parameter("shallow_color", _biome.get("water_shallow", Color(0.10, 0.44, 0.54, 0.86)))
		water_mat.set_shader_parameter("deep_color", _biome.get("water_deep", Color(0.04, 0.19, 0.35, 0.95)))
		water_mat.set_shader_parameter("foam_color", _biome.get("water_foam", Color(0.84, 0.94, 0.98, 0.88)))
		water_mat.set_shader_parameter("wave_speed", float(_biome.get("water_speed", 0.72)))
		water_mesh.material_override = water_mat
		water_mesh.position = Vector3((float(rcol) + 0.5) * TILE_SIZE, -0.22, grid_h * TILE_SIZE * 0.5)
		add_child(water_mesh)

		for z in range(grid_h):
			if tile_grid[z][rcol] == TileType.BRIDGE:
				var bridge := bridge_scene.instantiate()
				bridge.position = tile_to_world(rcol, z, 0.08)
				bridge.scale = Vector3(0.62, 0.72, 1.05)
				add_child(bridge)
				bridged[Vector2i(rcol, z)] = true

	for rrow in river_rows:
		var h_water := MeshInstance3D.new()
		var h_plane := PlaneMesh.new()
		h_plane.size = Vector2(TILE_SIZE * 1.06, grid_w * TILE_SIZE + 160.0)
		h_plane.subdivide_width = 6
		h_plane.subdivide_depth = 48
		h_water.mesh = h_plane
		var h_mat := ShaderMaterial.new()
		h_mat.shader = water_shader
		h_mat.set_shader_parameter("shallow_color", _biome.get("water_shallow", Color(0.10, 0.44, 0.54, 0.86)))
		h_mat.set_shader_parameter("deep_color", _biome.get("water_deep", Color(0.04, 0.19, 0.35, 0.95)))
		h_mat.set_shader_parameter("foam_color", _biome.get("water_foam", Color(0.84, 0.94, 0.98, 0.88)))
		h_mat.set_shader_parameter("wave_speed", float(_biome.get("water_speed", 0.72)))
		h_water.material_override = h_mat
		h_water.rotation.y = PI * 0.5
		h_water.position = Vector3(grid_w * TILE_SIZE * 0.5, -0.22, (float(rrow) + 0.5) * TILE_SIZE)
		add_child(h_water)

		for x in range(grid_w):
			var bkey := Vector2i(x, rrow)
			if tile_grid[rrow][x] == TileType.BRIDGE and not bridged.has(bkey):
				var bridge := bridge_scene.instantiate()
				bridge.position = tile_to_world(x, rrow, 0.08)
				bridge.rotation.y = PI * 0.5
				bridge.scale = Vector3(0.62, 0.72, 1.05)
				add_child(bridge)
				bridged[bkey] = true


func _build_landmarks_and_foliage() -> void:
	var portal_scene := load("res://assets/models/env/dark_portal.glb") as PackedScene
	var castle_scene := load("res://assets/models/env/castle.glb") as PackedScene
	var pine1_scene := load("res://assets/models/env/pine_1.glb") as PackedScene
	var pine2_scene := load("res://assets/models/env/pine_2.glb") as PackedScene
	var cluster_scene := load("res://assets/models/env/pine_cluster.glb") as PackedScene
	var rock1_scene := load("res://assets/models/env/rock_1.glb") as PackedScene
	var rock_lg_scene := load("res://assets/models/env/rock_large.glb") as PackedScene
	var lantern_scene := load("res://assets/models/env/lantern_post.glb") as PackedScene
	var banner_scene := load("res://assets/models/env/alliance_banner.glb") as PackedScene
	var vault_scene := load("res://assets/models/towers/gold_vault_tower.glb") as PackedScene

	# Dark Portal at EVERY path spawn (oriented toward initial path direction, OmniLight capped for WebGL2)
	var fel_ring_mesh := TorusMesh.new()
	fel_ring_mesh.inner_radius = 1.02
	fel_ring_mesh.outer_radius = 1.24
	var fel_ring_mat := StandardMaterial3D.new()
	fel_ring_mat.albedo_color = Color(0.24, 0.98, 0.36)
	fel_ring_mat.emission_enabled = true
	fel_ring_mat.emission = Color(0.20, 0.96, 0.32)
	fel_ring_mat.emission_energy_multiplier = 2.0
	fel_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var portal_lights_left := maxi(1, 5 - citadels_list.size())
	for path_arr in paths:
		var sp: Vector2i = path_arr[0]
		var next_sp: Vector2i = path_arr[1] if path_arr.size() > 1 else sp + Vector2i(1, 0)
		var pdir := Vector2i(signi(next_sp.x - sp.x), signi(next_sp.y - sp.y))
		var rot_y := 0.0
		if pdir.y > 0:
			rot_y = -PI * 0.5
		elif pdir.y < 0:
			rot_y = PI * 0.5
		elif pdir.x < 0:
			rot_y = PI
		var fwd := Vector3(float(pdir.x), 0.0, float(pdir.y))

		var portal := portal_scene.instantiate()
		portal.position = tile_to_world(sp.x, sp.y, 0.0) - fwd * 0.3
		portal.rotation.y = rot_y
		portal.scale = Vector3(0.95, 0.95, 0.95)
		add_child(portal)

		var p_ring_mat := fel_ring_mat.duplicate() as StandardMaterial3D
		var fel_ring := MeshInstance3D.new()
		fel_ring.mesh = fel_ring_mesh
		fel_ring.material_override = p_ring_mat
		fel_ring.position = tile_to_world(sp.x, sp.y, 0.08)
		add_child(fel_ring)
		_portal_rings.append(fel_ring)
		_portal_positions.append(tile_to_world(sp.x, sp.y, 0.0))

		if portal_lights_left > 0:
			portal_lights_left -= 1
			var fel_light := OmniLight3D.new()
			fel_light.light_color = Color(0.18, 0.95, 0.28)
			fel_light.light_energy = 2.0
			fel_light.omni_range = 8.5
			fel_light.position = portal.position + fwd * 1.4 + Vector3(0.0, 2.6, 0.0)
			add_child(fel_light)

	var all_p: Array[int] = []
	for pi in range(paths.size()):
		all_p.append(pi)
	set_active_portals(all_p)

	# Alliance Citadel(s) rotated to face incoming road
	for cit in citadels_list:
		var in_dir := Vector2i(-1, 0)
		for cand_d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			if road_cells.has(cit + cand_d):
				in_dir = cand_d
				break
		var c_rot := -PI * 0.5
		if in_dir == Vector2i(1, 0):
			c_rot = PI * 0.5
		elif in_dir == Vector2i(0, -1):
			c_rot = PI
		elif in_dir == Vector2i(0, 1):
			c_rot = 0.0
		var in_v := Vector3(float(in_dir.x), 0.0, float(in_dir.y))

		var castle := castle_scene.instantiate()
		castle.position = tile_to_world(cit.x, cit.y, 0.0) - in_v * 0.55
		castle.scale = Vector3(3.6, 3.6, 3.6) if citadels_list.size() > 1 else Vector3(3.8, 3.8, 3.8)
		castle.rotation.y = c_rot
		add_child(castle)

		var citadel_light := OmniLight3D.new()
		citadel_light.light_color = Color(1.0, 0.82, 0.42)
		citadel_light.light_energy = 1.35
		citadel_light.omni_range = 9.0
		citadel_light.position = castle.position + in_v * 1.4 + Vector3(0.0, 3.2, 0.0)
		add_child(citadel_light)

		var perp := Vector3(-in_v.z, 0.0, in_v.x)
		for side_sign in [-2.6, 2.6]:
			var b := banner_scene.instantiate()
			b.position = tile_to_world(cit.x, cit.y, PLATEAU_Y) + in_v * 1.6 + perp * side_sign
			b.rotation.y = c_rot + PI * 0.5
			add_child(b)

	# Royal Bank landmark at safe grass tile near primary Citadel
	var bank_landmark := vault_scene.instantiate()
	bank_landmark.position = get_bank_world()
	bank_landmark.scale = Vector3(0.85, 0.85, 0.85)
	add_child(bank_landmark)

	var bank_light := OmniLight3D.new()
	bank_light.light_color = Color(1.0, 0.85, 0.36)
	bank_light.light_energy = 1.25
	bank_light.omni_range = 8.0
	bank_light.position = bank_landmark.position + Vector3(0.0, 2.8, 0.0)
	add_child(bank_light)

	# Rock canyon monolith obstacles
	for oc in obstacle_cells.keys():
		var rk_obs := rock_lg_scene.instantiate()
		var sc_o := 0.56
		rk_obs.scale = Vector3(sc_o, sc_o * 1.15, sc_o)
		rk_obs.position = tile_to_world(oc.x, oc.y, PLATEAU_Y - 0.08)
		rk_obs.rotation.y = float((oc.x * 7 + oc.y * 13) % 6)
		add_child(rk_obs)

	# Power Rune beacons on tactical build tiles
	if not rune_tiles.is_empty():
		var rune_ring_mesh := TorusMesh.new()
		rune_ring_mesh.inner_radius = 0.98
		rune_ring_mesh.outer_radius = 1.16
		var rune_disc_mesh := CylinderMesh.new()
		rune_disc_mesh.top_radius = 0.95
		rune_disc_mesh.bottom_radius = 0.95
		rune_disc_mesh.height = 0.02
		rune_disc_mesh.radial_segments = 24
		var gem_top_mesh := CylinderMesh.new()
		gem_top_mesh.top_radius = 0.0
		gem_top_mesh.bottom_radius = 0.22
		gem_top_mesh.height = 0.36
		gem_top_mesh.radial_segments = 4
		var gem_bot_mesh := CylinderMesh.new()
		gem_bot_mesh.top_radius = 0.22
		gem_bot_mesh.bottom_radius = 0.0
		gem_bot_mesh.height = 0.30
		gem_bot_mesh.radial_segments = 4

		var idx := 0
		for rpos in rune_tiles.keys():
			var rtype: String = rune_tiles[rpos]
			var rcol := _get_rune_color(rtype)
			var rmat := StandardMaterial3D.new()
			rmat.albedo_color = rcol
			rmat.emission_enabled = true
			rmat.emission = rcol
			rmat.emission_energy_multiplier = 2.0
			rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

			var disc_mat := StandardMaterial3D.new()
			disc_mat.albedo_color = Color(rcol.r, rcol.g, rcol.b, 0.16)
			disc_mat.emission_enabled = true
			disc_mat.emission = rcol
			disc_mat.emission_energy_multiplier = 1.1
			disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

			var r_ring := MeshInstance3D.new()
			r_ring.mesh = rune_ring_mesh
			r_ring.material_override = rmat
			r_ring.position = tile_to_world(rpos.x, rpos.y, PLATEAU_Y + 0.06)
			add_child(r_ring)

			var r_disc := MeshInstance3D.new()
			r_disc.mesh = rune_disc_mesh
			r_disc.material_override = disc_mat
			r_disc.position = tile_to_world(rpos.x, rpos.y, PLATEAU_Y + 0.03)
			add_child(r_disc)

			var gem_pivot := Node3D.new()
			var gem_base_y := PLATEAU_Y + 0.66
			gem_pivot.position = tile_to_world(rpos.x, rpos.y, gem_base_y)
			add_child(gem_pivot)

			var g_top := MeshInstance3D.new()
			g_top.mesh = gem_top_mesh
			g_top.material_override = rmat
			g_top.position = Vector3(0.0, 0.18, 0.0)
			gem_pivot.add_child(g_top)

			var g_bot := MeshInstance3D.new()
			g_bot.mesh = gem_bot_mesh
			g_bot.material_override = rmat
			g_bot.position = Vector3(0.0, -0.15, 0.0)
			gem_pivot.add_child(g_bot)

			var lbl := Label3D.new()
			lbl.text = _get_rune_tag(rtype)
			lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			lbl.font_size = 34
			lbl.pixel_size = 0.015
			lbl.modulate = _get_rune_label_color(rtype)
			lbl.outline_size = 10
			lbl.outline_modulate = Color(0.04, 0.05, 0.08, 0.94)
			lbl.shaded = false
			lbl.render_priority = 4
			lbl.outline_render_priority = 3
			var lbl_base_y := PLATEAU_Y + 1.38
			lbl.position = tile_to_world(rpos.x, rpos.y, lbl_base_y)
			add_child(lbl)

			_rune_visuals.append({
				"pos": rpos,
				"color": rcol,
				"ring": r_ring,
				"disc": r_disc,
				"gem": gem_pivot,
				"label": lbl,
				"mat": rmat,
				"gem_base_y": gem_base_y,
				"label_base_y": lbl_base_y,
				"phase": float(idx) * 1.35,
				"claimed": false,
			})
			idx += 1

	# Roadside lanterns at path turns
	var lantern_count := 0
	for path_arr in paths:
		for i in range(1, path_arr.size() - 1):
			var c: Vector2i = path_arr[i]
			var spot := Vector2i(clampi(c.x + 1, 1, grid_w - 2), clampi(c.y + 1, 1, grid_h - 2))
			if tile_grid[spot.y][spot.x] == TileType.GRASS and not buildable_grid[spot.y][spot.x] and lantern_count < 8:
				var lp := lantern_scene.instantiate()
				lp.position = tile_to_world(spot.x, spot.y, PLATEAU_Y)
				add_child(lp)
				lantern_count += 1

	# Scenic trees & boulders (kept light for smooth WebGL2 framerate on large maps)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42077 + grid_w * 31
	for z in range(grid_h):
		for x in range(grid_w):
			var t: int = tile_grid[z][x]
			if t == TileType.SCENIC:
				if (x + z) % 2 == 1 and rng.randf() < 0.45:
					continue
				var base_pos := tile_to_world(x, z, PLATEAU_Y)
				var pick := rng.randi() % 3
				var tree: Node3D
				if pick == 0:
					tree = pine1_scene.instantiate()
					var s := rng.randf_range(0.42, 0.62)
					tree.scale = Vector3(s, s, s)
				elif pick == 1:
					tree = pine2_scene.instantiate()
					var s := rng.randf_range(0.40, 0.58)
					tree.scale = Vector3(s, s, s)
				else:
					tree = cluster_scene.instantiate()
					var s := rng.randf_range(1.6, 2.3)
					tree.scale = Vector3(s, s * 1.4, s)
				tree.position = base_pos + Vector3(rng.randf_range(-0.4, 0.4), 0.0, rng.randf_range(-0.4, 0.4))
				tree.rotation.y = rng.randf_range(0.0, TAU)
				add_child(tree)
			elif t == TileType.RIVER and tile_grid[z][x] != TileType.BRIDGE:
				if rng.randf() < 0.42:
					var rk := rock1_scene.instantiate()
					var rs := rng.randf_range(1.0, 1.8)
					rk.scale = Vector3(rs, rs, rs)
					rk.position = tile_to_world(x, z, -0.40) + Vector3(rng.randf_range(-0.85, 0.85), 0.0, rng.randf_range(-0.6, 0.6))
					rk.rotation.y = rng.randf_range(0.0, TAU)
					add_child(rk)

	var bank_world := get_bank_world()
	var outer_tree_count := clampi(int((grid_w + grid_h) * 1.0), 36, 56)
	for i in range(outer_tree_count):
		var side := i % 4
		var pos := Vector3.ZERO
		if side == 0:
			pos = Vector3(rng.randf_range(-10.0, grid_w * TILE_SIZE + 10.0), PLATEAU_Y, rng.randf_range(-14.0, -2.5))
		elif side == 1:
			pos = Vector3(rng.randf_range(-10.0, grid_w * TILE_SIZE + 10.0), PLATEAU_Y, rng.randf_range(grid_h * TILE_SIZE + 2.5, grid_h * TILE_SIZE + 14.0))
		elif side == 2:
			pos = Vector3(rng.randf_range(-14.0, -3.5), PLATEAU_Y, rng.randf_range(-4.0, grid_h * TILE_SIZE + 4.0))
		else:
			pos = Vector3(rng.randf_range(grid_w * TILE_SIZE + 4.2, grid_w * TILE_SIZE + 14.0), PLATEAU_Y, rng.randf_range(-4.0, grid_h * TILE_SIZE + 4.0))
		var too_close := pos.distance_to(bank_world) < 4.5
		if not too_close:
			for cit in citadels_list:
				if pos.distance_to(tile_to_world(cit.x, cit.y, PLATEAU_Y)) < 6.4:
					too_close = true
					break
		if not too_close:
			for path_arr in paths:
				var ppos := tile_to_world(path_arr[0].x, path_arr[0].y, PLATEAU_Y)
				if pos.distance_to(ppos) < 5.0:
					too_close = true
					break
		if too_close:
			continue
		var tree := (pine1_scene if i % 2 == 0 else pine2_scene).instantiate()
		var s := rng.randf_range(0.55, 0.82)
		tree.scale = Vector3(s, s, s)
		tree.position = pos
		tree.rotation.y = rng.randf_range(0.0, TAU)
		add_child(tree)

	for bp in [Vector3(-6.0, PLATEAU_Y - 0.1, -4.5), Vector3(grid_w * TILE_SIZE * 0.45, PLATEAU_Y - 0.1, -5.5)]:
		var lg := rock_lg_scene.instantiate()
		lg.scale = Vector3(0.65, 0.65, 0.65)
		lg.position = bp
		lg.rotation.y = rng.randf_range(0.0, TAU)
		add_child(lg)

	_build_meadow_foliage(rng)


func _build_meadow_foliage(rng: RandomNumberGenerator) -> void:
	var foliage_transforms: Array[Transform3D] = []
	var foliage_colors: Array[Color] = []
	var g_tint: Color = _biome.get("grass", Color(0.95, 1.0, 0.92))
	var base_leaf := Color(0.24 * g_tint.r, 0.48 * g_tint.g, 0.18 * g_tint.b)
	var accent_petal := Color(0.95, 0.82, 0.32).lerp(g_tint, 0.35)

	var max_foliage := clampi(int(float(grid_w * grid_h) / 2.2), 140, 240)
	for _i in range(max_foliage + 70):
		if foliage_transforms.size() >= max_foliage:
			break
		var gx := rng.randi_range(0, grid_w - 1)
		var gz := rng.randi_range(0, grid_h - 1)
		var t: int = tile_grid[gz][gx]
		if t != TileType.GRASS and t != TileType.SCENIC:
			continue
		if buildable_grid[gz][gx] and rng.randf() < 0.55:
			continue
		var wp := tile_to_world(gx, gz, PLATEAU_Y)
		var jx := rng.randf_range(-1.15, 1.15)
		var jz := rng.randf_range(-1.15, 1.15)
		var rot := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
		var s := rng.randf_range(0.75, 1.35)
		var xf := Transform3D(rot.scaled(Vector3(s, s * rng.randf_range(0.85, 1.35), s)), wp + Vector3(jx, 0.0, jz))
		foliage_transforms.append(xf)
		var is_flower := rng.randf() < 0.24
		foliage_colors.append(accent_petal if is_flower else base_leaf.lightened(rng.randf_range(0.0, 0.22)))

	if foliage_transforms.is_empty():
		return

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_w := 0.20
	var top_h := 0.38
	for ang in [0.0, PI * 0.5]:
		var dir := Vector3(cos(ang), 0.0, sin(ang)) * half_w
		var a := -dir
		var b := dir
		var c := dir * 1.35 + Vector3(0.0, top_h, 0.0)
		var d := -dir * 1.35 + Vector3(0.0, top_h, 0.0)
		st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
		st.add_vertex(a); st.add_vertex(c); st.add_vertex(d)
	st.generate_normals()
	var tuft_mesh := st.commit()

	var fmat := StandardMaterial3D.new()
	fmat.vertex_color_use_as_albedo = true
	fmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	fmat.roughness = 0.85
	tuft_mesh.surface_set_material(0, fmat)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = tuft_mesh
	mm.instance_count = foliage_transforms.size()
	for i in range(foliage_transforms.size()):
		mm.set_instance_transform(i, foliage_transforms[i])
		mm.set_instance_color(i, foliage_colors[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "MeadowFoliage"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-4.0, -1.0, -4.0), Vector3(grid_w * TILE_SIZE + 8.0, 6.0, grid_h * TILE_SIZE + 8.0))
	add_child(mmi)


func _build_tactical_overlay() -> void:
	build_grid_overlay = Node3D.new()
	build_grid_overlay.name = "BuildGridOverlay"
	build_grid_overlay.visible = false
	add_child(build_grid_overlay)

	var mat_ok := StandardMaterial3D.new()
	mat_ok.albedo_color = Color(0.24, 0.92, 0.42, 0.34)
	mat_ok.emission_enabled = true
	mat_ok.emission = Color(0.20, 0.88, 0.36)
	mat_ok.emission_energy_multiplier = 0.65
	mat_ok.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_ok.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var quad := PlaneMesh.new()
	quad.size = Vector2(TILE_SIZE * 0.86, TILE_SIZE * 0.86)

	for z in range(grid_h):
		for x in range(grid_w):
			if buildable_grid[z][x]:
				var mi := MeshInstance3D.new()
				mi.mesh = quad
				mi.material_override = mat_ok
				mi.position = tile_to_world(x, z, PLATEAU_Y + 0.09)
				build_grid_overlay.add_child(mi)
				_tile_overlays[Vector2i(x, z)] = mi


func _get_rune_color(rtype: String) -> Color:
	if rtype == "power":
		return Color(1.0, 0.36, 0.18)
	elif rtype == "haste":
		return Color(0.24, 0.88, 1.0)
	return Color(0.32, 1.0, 0.48)


func _get_rune_label_color(rtype: String) -> Color:
	if rtype == "power":
		return Color(1.0, 0.62, 0.38)
	elif rtype == "haste":
		return Color(0.46, 0.94, 1.0)
	return Color(0.50, 1.0, 0.64)


func _get_rune_tag(rtype: String) -> String:
	if rtype == "power":
		return "+35% DMG"
	elif rtype == "haste":
		return "+30% TEMPO"
	return "+25% WEITE"


func _spawn_rune_claim_vfx(pos: Vector3, col: Color) -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.85
	torus.outer_radius = 1.02
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(col.r, col.g, col.b, 0.90)
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 3.2
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var ring := MeshInstance3D.new()
	ring.mesh = torus
	ring.material_override = mat
	ring.position = pos + Vector3(0.0, 0.10, 0.0)
	add_child(ring)

	_rune_fx.append({
		"node": ring,
		"mat": mat,
		"timer": 0.48,
		"max_timer": 0.48,
		"base_y": ring.position.y,
	})


func _process(delta: float) -> void:
	if _rune_visuals.is_empty() and _rune_fx.is_empty():
		return
	var real_dt := delta / maxf(0.1, Engine.time_scale)
	_rune_anim_time += real_dt

	var gm := get_parent()
	var has_towers_dict := gm != null and "towers_by_tile" in gm
	for entry in _rune_visuals:
		var rpos: Vector2i = entry["pos"]
		var claimed := has_towers_dict and (gm.towers_by_tile as Dictionary).has(rpos)
		var prev_claimed: bool = entry["claimed"]
		var gem: Node3D = entry["gem"]
		var lbl: Label3D = entry["label"]
		var disc: MeshInstance3D = entry["disc"]
		var rmat: StandardMaterial3D = entry["mat"]

		if claimed != prev_claimed:
			entry["claimed"] = claimed
			if is_instance_valid(gem):
				gem.visible = not claimed
			if is_instance_valid(lbl):
				lbl.visible = not claimed
			if is_instance_valid(disc):
				disc.visible = not claimed
			if claimed:
				rmat.emission_energy_multiplier = 2.2
				_spawn_rune_claim_vfx(tile_to_world(rpos.x, rpos.y, PLATEAU_Y), entry["color"])
				if "audio_mgr" in gm and gm.audio_mgr:
					gm.audio_mgr.play("rune_claim", -5.5)

		if not claimed:
			var phase: float = entry["phase"]
			var bob := sin(_rune_anim_time * 2.4 + phase)
			if is_instance_valid(gem):
				gem.position.y = float(entry["gem_base_y"]) + bob * 0.11
				gem.rotate_y(real_dt * 1.45)
			if is_instance_valid(lbl):
				lbl.position.y = float(entry["label_base_y"]) + bob * 0.07
			rmat.emission_energy_multiplier = 1.85 + 0.45 * sin(_rune_anim_time * 2.8 + phase)

	for i in range(_rune_fx.size() - 1, -1, -1):
		var fx: Dictionary = _rune_fx[i]
		fx["timer"] = float(fx["timer"]) - real_dt
		var node: MeshInstance3D = fx["node"]
		if float(fx["timer"]) <= 0.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_rune_fx.remove_at(i)
		else:
			var u := 1.0 - (float(fx["timer"]) / float(fx["max_timer"]))
			var s := lerpf(0.95, 2.55, u)
			node.scale = Vector3(s, 1.0, s)
			node.position.y = float(fx["base_y"]) + u * 1.65
			var mat: StandardMaterial3D = fx["mat"]
			mat.albedo_color.a = clampf((1.0 - u) * 0.90, 0.0, 1.0)
