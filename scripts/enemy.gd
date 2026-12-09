class_name Enemy
extends Node3D

static var mutator_reveal_mult := 1.0

signal died(enemy: Enemy, killer_tower: Node)
signal leaked(enemy: Enemy)
signal healed_pulse(world_pos: Vector3, radius: float)
signal summoned_units(enemy: Enemy, unit_type: String, count: int)

var enemy_id := "goblin"
var display_name := "Goblin-Späher"
var class_tag := "SCHWARM"
var path_idx := 0
var max_hp := 60.0
var hp := 60.0
var base_speed := 4.5
var armor := 0.0
var bounty := 14
var lives_cost := 1
var is_boss := false
var is_flying := false
var is_mechanical := false
var is_ethereal := false
var is_stealthed := false
var slow_resist := 0.0
var heal_radius := 0.0
var heal_amount := 0.0
var heal_interval := 0.0
var drops_on_death := ""
var drops_count := 0
var max_shield := 0.0
var shield_hp := 0.0
var shield_regen_delay := 3.6
var shield_regen_rate := 0.0
var _shield_delay_timer := 0.0
var _shield_mesh: MeshInstance3D
var summon_type := ""
var summon_count := 0
var summon_interval := 0.0
var _summon_cd := 3.2

var path_distance := 0.0
var is_dead := false

# Status effects
var slow_factor := 0.0
var slow_timer := 0.0
var brittle_bonus := 0.0
var brittle_timer := 0.0
var burn_dps := 0.0
var burn_timer := 0.0
var burn_source: Node = null
var stun_timer := 0.0
var anti_heal_timer := 0.0
var armor_shred_factor := 0.0
var armor_shred_timer := 0.0
var revealed_timer := 0.0
var _hit_flash_timer := 0.0
var _heal_cd := 1.4
var _reveal_ring: MeshInstance3D

var _map: MapBuilder
var _enemies_parent: Node3D
var _model_root: Node3D
var _shadow_disc: MeshInstance3D
var _anim_player: AnimationPlayer
var _unique_mats: Array[StandardMaterial3D] = []
var _orig_colors: Array[Color] = []
var _base_tint := Color.WHITE

# Custom Blender animated subparts
var _wing_l: Node3D
var _wing_r: Node3D
var _propeller: Node3D
var _saw_blade: Node3D
var _heal_orb: Node3D
var _anim_phase := 0.0
var _y_offset := 0.5


func setup(e_id: String, hp_mult: float, map_ref: MapBuilder, p_idx: int = 0, start_dist: float = 0.0, speed_mult: float = 1.0, armor_mult: float = 1.0) -> void:
	enemy_id = e_id
	_map = map_ref
	path_idx = p_idx
	path_distance = start_dist
	_enemies_parent = get_parent() as Node3D

	var def := WaveData.get_enemy_def(e_id)
	display_name = def["name"]
	class_tag = def["class_tag"]
	max_hp = float(def["hp"]) * hp_mult
	hp = max_hp
	base_speed = float(def["speed"]) * speed_mult
	armor = float(def["armor"]) * armor_mult
	bounty = int(def["bounty"])
	lives_cost = int(def["lives_cost"])
	is_boss = bool(def["is_boss"])
	is_flying = bool(def["is_flying"])
	is_mechanical = bool(def["is_mechanical"])
	is_ethereal = bool(def["is_ethereal"])
	is_stealthed = bool(def.get("is_stealthed", false))
	slow_resist = float(def["slow_resist"])
	heal_radius = float(def["heal_radius"])
	heal_amount = float(def["heal_amount"])
	heal_interval = float(def["heal_interval"])
	drops_on_death = def["drops_on_death"]
	drops_count = int(def["drops_count"])
	var shield_ratio := float(def.get("shield_ratio", 0.0))
	max_shield = max_hp * shield_ratio
	shield_hp = max_shield
	shield_regen_delay = float(def.get("shield_regen_delay", 3.6))
	shield_regen_rate = float(def.get("shield_regen_rate", 0.0))
	summon_type = str(def.get("summon_type", ""))
	summon_count = int(def.get("summon_count", 0))
	summon_interval = float(def.get("summon_interval", 0.0))
	_summon_cd = summon_interval * 0.65 if summon_interval > 0.0 else 3.2
	_base_tint = def["tint"]
	_y_offset = float(def["y_offset"])

	var scene := load(def["model"]) as PackedScene
	_model_root = scene.instantiate()
	var sc := float(def["scale"])
	_model_root.scale = Vector3(sc, sc, sc)
	_model_root.position.y = _y_offset
	add_child(_model_root)

	_collect_meshes_and_parts(_model_root)
	_anim_player = _find_anim_player(_model_root)
	if _anim_player:
		var chosen := _pick_move_anim(_anim_player)
		if chosen != "":
			var anim := _anim_player.get_animation(chosen)
			if anim:
				anim.loop_mode = Animation.LOOP_LINEAR
			_anim_player.play(chosen)
			_anim_player.speed_scale = 1.25 if base_speed > 4.5 else 1.0

	# Ground shadow marker for flying units so players read exact ground position
	if is_flying:
		_shadow_disc = MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 1.05 * sc
		cyl.bottom_radius = 1.05 * sc
		cyl.height = 0.04
		_shadow_disc.mesh = cyl
		_shadow_disc.position.y = 0.06
		var smat := StandardMaterial3D.new()
		smat.albedo_color = Color(0.04, 0.05, 0.08, 0.55)
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shadow_disc.material_override = smat
		add_child(_shadow_disc)
	else:
		_shadow_disc = MeshInstance3D.new()
		var g_cyl := CylinderMesh.new()
		g_cyl.top_radius = 0.72 * sc
		g_cyl.bottom_radius = 0.72 * sc
		g_cyl.height = 0.03
		_shadow_disc.mesh = g_cyl
		_shadow_disc.position.y = 0.04
		var g_smat := StandardMaterial3D.new()
		g_smat.albedo_color = Color(0.03, 0.04, 0.06, 0.34)
		g_smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		g_smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shadow_disc.material_override = g_smat
		add_child(_shadow_disc)

	# Boss golden/crimson aura ring
	if is_boss:
		var aura := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 1.15 * sc
		torus.outer_radius = 1.38 * sc
		aura.mesh = torus
		aura.position.y = _y_offset if is_flying else 0.08
		var mat := StandardMaterial3D.new()
		var acol := Color(0.28, 0.85, 1.0) if is_flying else Color(1.0, 0.25, 0.15)
		mat.albedo_color = acol
		mat.emission_enabled = true
		mat.emission = acol
		mat.emission_energy_multiplier = 2.0
		aura.material_override = mat
		add_child(aura)

	if is_stealthed:
		_reveal_ring = MeshInstance3D.new()
		var rtorus := TorusMesh.new()
		rtorus.inner_radius = 0.85 * sc
		rtorus.outer_radius = 1.02 * sc
		_reveal_ring.mesh = rtorus
		_reveal_ring.position.y = 0.14
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color(1.0, 0.88, 0.25)
		rmat.emission_enabled = true
		rmat.emission = Color(1.0, 0.84, 0.20)
		rmat.emission_energy_multiplier = 2.2
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_reveal_ring.material_override = rmat
		_reveal_ring.visible = false
		add_child(_reveal_ring)

	if max_shield > 0.0:
		_shield_mesh = MeshInstance3D.new()
		var smesh := SphereMesh.new()
		smesh.radius = 1.18 * sc
		smesh.height = 2.25 * sc
		smesh.radial_segments = 16
		smesh.rings = 10
		_shield_mesh.mesh = smesh
		_shield_mesh.position.y = _y_offset + 0.45 * sc
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(0.28, 0.82, 1.0, 0.24)
		sm.emission_enabled = true
		sm.emission = Color(0.22, 0.78, 1.0)
		sm.emission_energy_multiplier = 0.85
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shield_mesh.material_override = sm
		add_child(_shield_mesh)

	_update_visual_tint()
	_update_path_transform(0.0)


func _collect_meshes_and_parts(node: Node) -> void:
	if node is Node3D:
		var nm := node.name
		if nm == "WingL":
			_wing_l = node as Node3D
		elif nm == "WingR":
			_wing_r = node as Node3D
		elif nm == "Propeller":
			_propeller = node as Node3D
		elif nm == "SawBlade":
			_saw_blade = node as Node3D
		elif nm == "HealOrb":
			_heal_orb = node as Node3D
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var mat := mi.get_active_material(s)
				if mat is StandardMaterial3D:
					var dup := mat.duplicate() as StandardMaterial3D
					if is_stealthed:
						dup.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					mi.set_surface_override_material(s, dup)
					_unique_mats.append(dup)
					_orig_colors.append(dup.albedo_color)
	for c in node.get_children():
		_collect_meshes_and_parts(c)


func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var found := _find_anim_player(c)
		if found:
			return found
	return null


func _pick_move_anim(ap: AnimationPlayer) -> String:
	var list := ap.get_animation_list()
	for keyword in ["Run", "Fast_Flying", "Walk", "Flying_Idle", "Idle"]:
		for anim_name in list:
			if anim_name.to_lower().find(keyword.to_lower()) != -1:
				return anim_name
	return list[0] if list.size() > 0 else ""


func _process(delta: float) -> void:
	if is_dead:
		return

	_anim_phase += delta
	if stun_timer > 0.0:
		stun_timer = maxf(0.0, stun_timer - delta)
	if slow_timer > 0.0:
		slow_timer = maxf(0.0, slow_timer - delta)
		if slow_timer <= 0.0:
			slow_factor = 0.0
	if brittle_timer > 0.0:
		brittle_timer = maxf(0.0, brittle_timer - delta)
		if brittle_timer <= 0.0:
			brittle_bonus = 0.0
	if anti_heal_timer > 0.0:
		anti_heal_timer = maxf(0.0, anti_heal_timer - delta)
	if armor_shred_timer > 0.0:
		armor_shred_timer = maxf(0.0, armor_shred_timer - delta)
		if armor_shred_timer <= 0.0:
			armor_shred_factor = 0.0
	if revealed_timer > 0.0:
		revealed_timer = maxf(0.0, revealed_timer - delta)
	if _reveal_ring:
		_reveal_ring.visible = is_stealthed and revealed_timer > 0.0
	if burn_timer > 0.0:
		burn_timer = maxf(0.0, burn_timer - delta)
		take_damage(burn_dps * delta, 1.0, burn_source, 1.0, true)
		if is_dead:
			return
	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)

	# Shield regeneration after delay without damage
	if max_shield > 0.0:
		if _shield_delay_timer > 0.0:
			_shield_delay_timer = maxf(0.0, _shield_delay_timer - delta)
		elif shield_hp < max_shield and shield_regen_rate > 0.0:
			shield_hp = minf(max_shield, shield_hp + max_shield * shield_regen_rate * delta)
		if _shield_mesh:
			_shield_mesh.visible = shield_hp > 0.5

	# Healer Shaman aura pulse
	if heal_radius > 0.0 and stun_timer <= 0.0:
		_heal_cd -= delta
		if _heal_cd <= 0.0:
			_heal_cd = heal_interval
			_perform_heal_pulse()

	# Necromancer summoner pulse
	if summon_type != "" and summon_count > 0 and stun_timer <= 0.0:
		_summon_cd -= delta
		if _summon_cd <= 0.0:
			_summon_cd = summon_interval
			summoned_units.emit(self, summon_type, summon_count)

	# Custom Blender part animations
	if _wing_l and _wing_r:
		var flap := sin(_anim_phase * 7.5) * 0.35
		_wing_l.rotation.z = -0.2 + flap
		_wing_r.rotation.z = 0.2 - flap
	if _propeller:
		_propeller.rotate_y(delta * 18.0)
	if _saw_blade:
		_saw_blade.rotate_x(delta * 16.0)
	if _heal_orb:
		_heal_orb.position.y = 1.98 + sin(_anim_phase * 4.0) * 0.12
	if is_flying:
		_model_root.position.y = _y_offset + sin(_anim_phase * 3.2) * 0.18

	_update_visual_tint()

	if stun_timer <= 0.0:
		var eff_slow := clampf(slow_factor * (1.0 - slow_resist), 0.0, 0.7)
		var effective_speed := base_speed * (1.0 - eff_slow)
		_update_path_transform(effective_speed * delta)
		if _anim_player:
			_anim_player.speed_scale = maxf(0.35, (1.0 - eff_slow) * (1.2 if base_speed > 4.5 else 1.0))
	else:
		if _anim_player:
			_anim_player.speed_scale = 0.05


func _perform_heal_pulse() -> void:
	if not is_instance_valid(_enemies_parent):
		return
	var did_heal := false
	for c in _enemies_parent.get_children():
		if c is Enemy:
			var e := c as Enemy
			if e.is_dead or e.hp >= e.max_hp:
				continue
			if global_position.distance_to(e.global_position) <= heal_radius:
				e.receive_heal(heal_amount)
				did_heal = true
	if did_heal:
		healed_pulse.emit(global_position + Vector3(0.0, 0.4, 0.0), heal_radius)


func receive_heal(amount: float) -> void:
	if is_dead:
		return
	var mult := 0.25 if anti_heal_timer > 0.0 else 1.0
	hp = minf(max_hp, hp + amount * mult)


func _update_path_transform(advance: float) -> void:
	path_distance += advance
	if path_distance >= _map.get_total_path_length(path_idx):
		is_dead = true
		leaked.emit(self)
		queue_free()
		return
	var info := _map.get_path_position(path_idx, path_distance)
	var pos: Vector3 = info["pos"]
	var dir: Vector3 = info["dir"]
	global_position = pos
	if dir.length_squared() > 0.001:
		look_at(pos + dir, Vector3.UP, true)


func apply_slow(factor: float, duration: float) -> void:
	if factor >= slow_factor:
		slow_factor = factor
		slow_timer = maxf(slow_timer, duration)
	elif slow_timer <= 0.15:
		slow_factor = factor
		slow_timer = duration


func apply_brittle(bonus: float, duration: float) -> void:
	brittle_bonus = maxf(brittle_bonus, bonus)
	brittle_timer = maxf(brittle_timer, duration)


func apply_burn(dps: float, duration: float, source: Node) -> void:
	if dps >= burn_dps:
		burn_dps = dps
		burn_timer = maxf(burn_timer, duration)
		burn_source = source
	elif burn_timer <= 0.15:
		burn_dps = dps
		burn_timer = duration
		burn_source = source


func apply_stun(duration: float) -> void:
	if is_boss:
		duration *= 0.45
	stun_timer = maxf(stun_timer, duration)


func apply_anti_heal(duration: float) -> void:
	anti_heal_timer = maxf(anti_heal_timer, duration)


func apply_armor_shred(factor: float, duration: float) -> void:
	armor_shred_factor = maxf(armor_shred_factor, factor)
	armor_shred_timer = maxf(armor_shred_timer, duration)


func is_currently_stealthed() -> bool:
	return is_stealthed and revealed_timer <= 0.0


func reveal_stealth(duration: float) -> void:
	if is_stealthed:
		revealed_timer = maxf(revealed_timer, duration * mutator_reveal_mult)


func take_damage(raw_dmg: float, armor_pierce: float, source_tower: Node, class_mult: float = 1.0, is_dot: bool = false) -> float:
	if is_dead:
		return 0.0
	var cur_armor := armor * (1.0 - clampf(armor_shred_factor, 0.0, 0.85))
	var eff_armor := cur_armor * (1.0 - clampf(armor_pierce, 0.0, 1.0))
	var armor_mult := 100.0 / (100.0 + eff_armor * 14.0)
	var final_dmg := raw_dmg * class_mult * armor_mult * (1.0 + brittle_bonus)
	if not is_dot:
		_hit_flash_timer = 0.09
	if max_shield > 0.0:
		_shield_delay_timer = shield_regen_delay
	var dealt := final_dmg
	if shield_hp > 0.0:
		var shield_mult := 1.6 if armor_pierce >= 0.8 else 1.0
		var sdmg := final_dmg * shield_mult
		if sdmg <= shield_hp:
			shield_hp -= sdmg
			if _shield_mesh:
				_shield_mesh.visible = shield_hp > 0.5
			if is_instance_valid(source_tower) and source_tower.has_method("record_damage"):
				source_tower.record_damage(sdmg)
			return sdmg
		var absorbed := shield_hp
		var rem_ratio := clampf(1.0 - (shield_hp / maxf(0.01, sdmg)), 0.0, 1.0)
		shield_hp = 0.0
		if _shield_mesh:
			_shield_mesh.visible = false
		var hp_dmg := final_dmg * rem_ratio
		hp -= hp_dmg
		dealt = absorbed + hp_dmg
	else:
		hp -= final_dmg
	if is_instance_valid(source_tower) and source_tower.has_method("record_damage"):
		source_tower.record_damage(dealt)
	if hp <= 0.0:
		hp = 0.0
		is_dead = true
		died.emit(self, source_tower)
		queue_free()
	return dealt


func get_center_world() -> Vector3:
	return global_position + Vector3(0.0, _y_offset + (0.6 if is_flying else 0.7), 0.0)


func get_head_world() -> Vector3:
	return global_position + Vector3(0.0, _y_offset + (1.7 if is_flying else 1.85), 0.0)


func _update_visual_tint() -> void:
	var c := _base_tint
	var em := Color.BLACK
	var em_str := 0.0
	if _hit_flash_timer > 0.0:
		c = Color(1.0, 0.96, 0.85)
		em = Color(1.0, 0.88, 0.55)
		em_str = 0.75
	elif stun_timer > 0.0:
		c = _base_tint.lerp(Color(1.0, 0.92, 0.35), 0.55)
		em = Color(1.0, 0.85, 0.25)
		em_str = 0.35
	elif burn_timer > 0.0:
		c = _base_tint.lerp(Color(1.0, 0.45, 0.18), 0.55)
		em = Color(1.0, 0.32, 0.05)
		em_str = 0.55
	elif slow_timer > 0.0:
		c = _base_tint.lerp(Color(0.38, 0.85, 1.0), 0.58)
		em = Color(0.28, 0.78, 1.0)
		em_str = 0.45
	elif anti_heal_timer > 0.0:
		c = _base_tint.lerp(Color(0.86, 0.34, 1.0), 0.42)
		em = Color(0.75, 0.20, 0.95)
		em_str = 0.35

	var alpha_mult := 1.0
	if is_stealthed:
		alpha_mult = 0.28 if revealed_timer <= 0.0 else 0.94

	for i in range(_unique_mats.size()):
		var mat := _unique_mats[i]
		var oc := _orig_colors[i]
		mat.albedo_color = Color(oc.r * c.r, oc.g * c.g, oc.b * c.b, oc.a * alpha_mult)
		if em_str > 0.0:
			mat.emission_enabled = true
			mat.emission = em
			mat.emission_energy_multiplier = em_str
		else:
			mat.emission_enabled = false
