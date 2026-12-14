class_name Tower
extends Node3D

static var mutator_dmg_mult := 1.0
static var mutator_speed_mult := 1.0
static var mutator_range_mult := 1.0
static var mutator_magic_bonus := 1.0

var tower_id := "scout"
var grid_pos := Vector2i.ZERO
var overcharge_rank := 0
var target_mode: int = TowerData.TargetMode.FIRST
var total_invested := 50
var kills := 0
var total_damage := 0.0

var rune_type := ""
var rune_dmg_mult := 1.0
var rune_speed_mult := 1.0
var rune_range_mult := 1.0

var elevation_tier := 0
var elev_dmg_mult := 1.0
var elev_range_mult := 1.0

var buff_speed_mult := 1.0
var buff_dmg_mult := 1.0

var _cooldown := 0.0
var _aura_check_cd := 0.25
var _model_holder: Node3D
var _flair_nodes: Array[Node3D] = []
var _flair_base_y: Array[float] = []
var _rank_orbs: Node3D
var _tier_ring: MeshInstance3D
var _tier_ring_mat: StandardMaterial3D
var _selection_ring: MeshInstance3D
var _buff_ring: MeshInstance3D
var _range_disc: MeshInstance3D
var _muzzle_height := 3.8
var _time_acc := 0.0

var _enemy_container: Node3D
var _proj_manager: Node
var _audio: AudioManager


func setup(t_id: String, g_pos: Vector2i, enemy_container: Node3D, proj_mgr: Node, audio_mgr: AudioManager) -> void:
	grid_pos = g_pos
	_enemy_container = enemy_container
	_proj_manager = proj_mgr
	_audio = audio_mgr
	var def := TowerData.get_def(t_id)
	total_invested = int(def["direct_cost"])

	_model_holder = Node3D.new()
	_model_holder.name = "ModelHolder"
	add_child(_model_holder)

	_build_selection_visuals()
	_load_tower_model(t_id)
	_play_pop_animation(false)


func evolve_to(new_id: String) -> void:
	var new_def := TowerData.get_def(new_id)
	total_invested += int(new_def["cost"])
	tower_id = new_id
	_load_tower_model(new_id)
	_update_range_visual()
	_play_pop_animation(true)
	if _proj_manager and _proj_manager.has_method("spawn_evolution_vfx"):
		_proj_manager.spawn_evolution_vfx(global_position, new_def["accent"])
	if _audio:
		_audio.play("evolve", -5.0)


func upgrade_overcharge() -> bool:
	if not can_overcharge():
		return false
	total_invested += get_next_overcharge_cost()
	overcharge_rank += 1
	_rebuild_rank_orbs()
	_update_range_visual()
	_play_pop_animation(true)
	if _proj_manager and _proj_manager.has_method("spawn_evolution_vfx"):
		_proj_manager.spawn_evolution_vfx(global_position, Color(1.0, 0.85, 0.25))
	if _audio:
		_audio.play("evolve", -6.0, 1.15)
	return true


func can_overcharge() -> bool:
	var def := TowerData.get_def(tower_id)
	return int(def["tier"]) == 3 and overcharge_rank < TowerData.OVERCHARGE_COSTS.size()


func get_next_overcharge_cost() -> int:
	if not can_overcharge():
		return 0
	return TowerData.OVERCHARGE_COSTS[overcharge_rank]


func get_sell_value() -> int:
	return int(round(float(total_invested) * 0.75))


func set_rune_bonus(rtype: String) -> void:
	rune_type = rtype
	rune_dmg_mult = 1.35 if rtype == "power" else 1.0
	rune_speed_mult = 1.30 if rtype == "haste" else 1.0
	rune_range_mult = 1.25 if rtype == "range" else 1.0
	_update_range_visual()


func set_elevation_tier(tier: int) -> void:
	elevation_tier = maxi(0, tier)
	elev_dmg_mult = 1.0 + 0.10 * float(elevation_tier)
	elev_range_mult = 1.0 + 0.12 * float(elevation_tier)
	_update_range_visual()


func get_damage() -> float:
	var def := TowerData.get_def(tower_id)
	var base := float(def["damage"])
	var pt := str(def.get("proj_type", ""))
	var is_magic := float(def.get("armor_pierce", 0.0)) >= 0.85 or pt in ["arcane_orb", "chain_lightning", "frost_nova", "banish_beam", "holy_bolt", "fire_bomb"]
	var mag_mult := mutator_magic_bonus if is_magic else 1.0
	return base * (1.0 + 0.22 * float(overcharge_rank)) * buff_dmg_mult * rune_dmg_mult * elev_dmg_mult * mutator_dmg_mult * mag_mult


func get_attack_rate() -> float:
	var base := float(TowerData.get_def(tower_id)["attack_rate"])
	return base * (1.0 + 0.10 * float(overcharge_rank)) * buff_speed_mult * rune_speed_mult * mutator_speed_mult


func get_range() -> float:
	var base := float(TowerData.get_def(tower_id)["range"])
	return (base + 0.65 * float(overcharge_rank)) * rune_range_mult * elev_range_mult * mutator_range_mult


func is_buffed() -> bool:
	return buff_speed_mult > 1.01 or buff_dmg_mult > 1.01


func cycle_target_mode() -> void:
	target_mode = (target_mode + 1) % 3


func record_damage(amount: float) -> void:
	total_damage += amount


func record_kill() -> void:
	kills += 1


func set_selected(selected: bool) -> void:
	if _selection_ring:
		_selection_ring.visible = selected
	if _range_disc:
		_range_disc.visible = selected


func _load_tower_model(t_id: String) -> void:
	tower_id = t_id
	for c in _model_holder.get_children():
		c.queue_free()
	_flair_nodes.clear()
	_flair_base_y.clear()

	var def := TowerData.get_def(t_id)
	var scene := load(def["model"]) as PackedScene
	var inst := scene.instantiate()
	_model_holder.add_child(inst)
	_collect_flair(inst)

	match int(def["tier"]):
		1:
			_muzzle_height = 3.5
		2:
			_muzzle_height = 4.4
		_:
			_muzzle_height = 5.4
	_update_tier_ring(def)


func _collect_flair(node: Node) -> void:
	if node is Node3D:
		var n3 := node as Node3D
		var nm := n3.name
		if nm.begins_with("Crystal") or nm.begins_with("Orb") or nm.begins_with("Ring") or nm.begins_with("Flame") or nm.begins_with("Turret"):
			_flair_nodes.append(n3)
			_flair_base_y.append(n3.position.y)
	for c in node.get_children():
		_collect_flair(c)


func _build_selection_visuals() -> void:
	_tier_ring = MeshInstance3D.new()
	var ttorus := TorusMesh.new()
	ttorus.inner_radius = 1.02
	ttorus.outer_radius = 1.13
	_tier_ring.mesh = ttorus
	_tier_ring.position.y = 0.08
	_tier_ring_mat = StandardMaterial3D.new()
	_tier_ring_mat.metallic = 0.45
	_tier_ring_mat.roughness = 0.55
	_tier_ring.material_override = _tier_ring_mat
	add_child(_tier_ring)

	_selection_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.28
	torus.outer_radius = 1.44
	_selection_ring.mesh = torus
	_selection_ring.position.y = 0.14
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.25, 1.0, 0.45)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(0.25, 1.0, 0.45)
	ring_mat.emission_energy_multiplier = 2.0
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_selection_ring.material_override = ring_mat
	_selection_ring.visible = false
	add_child(_selection_ring)

	_buff_ring = MeshInstance3D.new()
	var btorus := TorusMesh.new()
	btorus.inner_radius = 1.15
	btorus.outer_radius = 1.24
	_buff_ring.mesh = btorus
	_buff_ring.position.y = 0.12
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(1.0, 0.86, 0.28)
	bmat.emission_enabled = true
	bmat.emission = Color(1.0, 0.80, 0.22)
	bmat.emission_energy_multiplier = 1.6
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_buff_ring.material_override = bmat
	_buff_ring.visible = false
	add_child(_buff_ring)

	_range_disc = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.height = 0.04
	cyl.radial_segments = 48
	_range_disc.mesh = cyl
	_range_disc.position.y = 0.08
	var disc_mat := StandardMaterial3D.new()
	disc_mat.albedo_color = Color(0.32, 0.76, 1.0, 0.15)
	disc_mat.emission_enabled = true
	disc_mat.emission = Color(0.32, 0.76, 1.0)
	disc_mat.emission_energy_multiplier = 0.45
	disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_range_disc.material_override = disc_mat
	_range_disc.visible = false
	add_child(_range_disc)


func _update_tier_ring(def: Dictionary) -> void:
	if not _tier_ring_mat:
		return
	var tier := int(def.get("tier", 1))
	var accent: Color = def.get("accent", Color(0.55, 0.72, 0.96))
	if tier <= 1:
		_tier_ring_mat.albedo_color = Color(0.56, 0.44, 0.28)
		_tier_ring_mat.metallic = 0.45
		_tier_ring_mat.roughness = 0.55
		_tier_ring_mat.emission_enabled = false
	elif tier == 2:
		_tier_ring_mat.albedo_color = accent.lerp(Color(0.82, 0.88, 0.96), 0.35)
		_tier_ring_mat.metallic = 0.55
		_tier_ring_mat.roughness = 0.35
		_tier_ring_mat.emission_enabled = true
		_tier_ring_mat.emission = accent
		_tier_ring_mat.emission_energy_multiplier = 0.55
	else:
		_tier_ring_mat.albedo_color = accent.lerp(Color(1.0, 0.86, 0.35), 0.40)
		_tier_ring_mat.metallic = 0.65
		_tier_ring_mat.roughness = 0.22
		_tier_ring_mat.emission_enabled = true
		_tier_ring_mat.emission = accent.lerp(Color(1.0, 0.86, 0.35), 0.30)
		_tier_ring_mat.emission_energy_multiplier = 1.35
	_update_range_visual()


func _update_range_visual() -> void:
	if _range_disc and _range_disc.mesh is CylinderMesh:
		var r := get_range()
		(_range_disc.mesh as CylinderMesh).top_radius = r
		(_range_disc.mesh as CylinderMesh).bottom_radius = r


func _rebuild_rank_orbs() -> void:
	if _rank_orbs:
		_rank_orbs.queue_free()
	_rank_orbs = Node3D.new()
	_rank_orbs.position.y = _muzzle_height - 1.2
	add_child(_rank_orbs)

	var orb_mesh := SphereMesh.new()
	orb_mesh.radius = 0.18
	orb_mesh.height = 0.36
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.85, 0.25)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.78, 0.18)
	mat.emission_energy_multiplier = 2.6
	for i in range(overcharge_rank):
		var orb := MeshInstance3D.new()
		orb.mesh = orb_mesh
		orb.material_override = mat
		var ang := (TAU * float(i)) / float(maxi(1, overcharge_rank))
		orb.position = Vector3(cos(ang) * 1.45, 0.0, sin(ang) * 1.45)
		_rank_orbs.add_child(orb)


func _play_pop_animation(is_evolve: bool) -> void:
	_model_holder.scale = Vector3(0.45, 0.25, 0.45) if not is_evolve else Vector3(0.75, 1.35, 0.75)
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_model_holder, "scale", Vector3.ONE, 0.34)


func _process(delta: float) -> void:
	_time_acc += delta
	for i in range(_flair_nodes.size()):
		var fn := _flair_nodes[i]
		if is_instance_valid(fn):
			fn.rotate_y(delta * 1.4)
			fn.position.y = _flair_base_y[i] + sin(_time_acc * 2.8 + float(i)) * 0.08
	if _rank_orbs:
		_rank_orbs.rotate_y(delta * 1.8)
	if _selection_ring and _selection_ring.visible:
		var pulse := 1.0 + sin(_time_acc * 4.5) * 0.04
		_selection_ring.scale = Vector3(pulse, 1.0, pulse)

	_aura_check_cd -= delta
	if _aura_check_cd <= 0.0:
		_aura_check_cd = 0.28
		_recalculate_aura_buffs()

	_cooldown = maxf(0.0, _cooldown - delta)
	if _cooldown <= 0.0:
		var targets := _find_targets()
		if targets.size() > 0:
			_fire_at(targets)
			_cooldown = 1.0 / maxf(0.1, get_attack_rate())


func _recalculate_aura_buffs() -> void:
	var best_spd := 0.0
	var best_dmg := 0.0
	var parent_node := get_parent()
	if is_instance_valid(parent_node):
		for c in parent_node.get_children():
			if c is Tower and c != self:
				var other := c as Tower
				var odef := TowerData.get_def(other.tower_id)
				var ar := float(odef["aura_radius"])
				if ar > 0.0 and global_position.distance_to(other.global_position) <= ar:
					best_spd = maxf(best_spd, float(odef["aura_speed_bonus"]))
					best_dmg = maxf(best_dmg, float(odef["aura_dmg_bonus"]))
	buff_speed_mult = 1.0 + best_spd
	buff_dmg_mult = 1.0 + best_dmg
	if _buff_ring:
		_buff_ring.visible = is_buffed()

	var my_def := TowerData.get_def(tower_id)
	var rev_r := float(my_def.get("reveal_aura_radius", 0.0))
	if rev_r > 0.0 and is_instance_valid(_enemy_container):
		var rev_r_sq := rev_r * rev_r
		var my_pos := Vector3(global_position.x, 0.0, global_position.z)
		for ec in _enemy_container.get_children():
			if ec is Enemy:
				var e := ec as Enemy
				if not e.is_dead and e.is_stealthed:
					var ep := Vector3(e.global_position.x, 0.0, e.global_position.z)
					if my_pos.distance_squared_to(ep) <= rev_r_sq:
						e.reveal_stealth(0.85)


func _find_targets() -> Array[Enemy]:
	var out: Array[Enemy] = []
	if not is_instance_valid(_enemy_container):
		return out
	var def := TowerData.get_def(tower_id)
	var hit_ground := bool(def["can_hit_ground"])
	var hit_air := bool(def["can_hit_air"])
	var can_detect := bool(def.get("can_detect_stealth", false))
	var max_r := get_range()
	var max_r_sq := max_r * max_r
	var my_pos := Vector3(global_position.x, 0.0, global_position.z)

	var candidates: Array[Enemy] = []
	for c in _enemy_container.get_children():
		if c is Enemy:
			var e := c as Enemy
			if e.is_dead:
				continue
			if e.is_currently_stealthed() and not can_detect:
				continue
			if e.is_flying and not hit_air:
				continue
			if not e.is_flying and not hit_ground:
				continue
			var ep := Vector3(e.global_position.x, 0.0, e.global_position.z)
			if my_pos.distance_squared_to(ep) <= max_r_sq:
				candidates.append(e)

	if candidates.is_empty():
		return out

	var prefer_air := float(def["vs_air_mult"]) >= 1.8
	candidates.sort_custom(func(a: Enemy, b: Enemy) -> bool:
		if prefer_air and a.is_flying != b.is_flying:
			return a.is_flying
		match target_mode:
			TowerData.TargetMode.STRONGEST:
				if not is_equal_approx(a.hp, b.hp):
					return a.hp > b.hp
				return a.path_distance > b.path_distance
			TowerData.TargetMode.CLOSEST:
				var da := my_pos.distance_squared_to(Vector3(a.global_position.x, 0.0, a.global_position.z))
				var db := my_pos.distance_squared_to(Vector3(b.global_position.x, 0.0, b.global_position.z))
				return da < db
			_:
				return a.path_distance > b.path_distance
	)

	var count := mini(int(def["multi_shot"]), candidates.size())
	for i in range(count):
		out.append(candidates[i])
	return out


func _fire_at(targets: Array[Enemy]) -> void:
	var def := TowerData.get_def(tower_id)
	var muzzle := global_position + Vector3(0.0, _muzzle_height, 0.0)
	var dmg := get_damage()
	var proj_type: String = def["proj_type"]

	var tw := create_tween()
	tw.tween_property(_model_holder, "scale", Vector3(1.06, 0.94, 1.06), 0.06)
	tw.tween_property(_model_holder, "scale", Vector3.ONE, 0.12)

	if proj_type == "chain_lightning":
		_proj_manager.spawn_chain_lightning(muzzle, targets[0], dmg, def, self)
		if _audio:
			_audio.play("lightning", -9.0)
		return

	for t in targets:
		_proj_manager.spawn_projectile(muzzle, t, dmg, def, self)

	if _audio:
		match proj_type:
			"sniper_bolt":
				_audio.play("sniper", -9.0)
			"sky_bolt", "flak_shell":
				_audio.play("flak", -9.0)
			"cannonball", "siege_shell":
				_audio.play("cannon", -9.0)
			"fire_bomb":
				_audio.play("fire", -9.0)
			"frost_nova":
				_audio.play("frost", -10.0)
			"banish_beam":
				_audio.play("banish", -10.0)
			"holy_bolt":
				_audio.play("holy", -11.0)
			"arcane_orb":
				_audio.play("arcane", -11.0)
			_:
				_audio.play("arrow", -12.0)
