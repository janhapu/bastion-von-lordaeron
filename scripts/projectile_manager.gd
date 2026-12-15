class_name ProjectileManager
extends Node3D

signal floating_text_requested(world_pos: Vector3, text: String, color: Color, big: bool)

class ActiveProj:
	var node: Node3D
	var target: Enemy
	var target_pos: Vector3
	var start_pos: Vector3
	var progress := 0.0
	var duration := 0.3
	var arc_height := 0.0
	var dmg := 10.0
	var def: Dictionary
	var source: Tower

class FirePatch:
	var node: Node3D
	var pos: Vector3
	var radius := 3.5
	var dps := 24.0
	var timer := 4.0
	var tick_acc := 0.0
	var source: Tower

class TempVfx:
	var node: Node3D
	var timer := 0.35
	var max_timer := 0.35
	var start_scale := Vector3.ONE
	var end_scale := Vector3.ONE

var _enemy_container: Node3D
var _projs: Array[ActiveProj] = []
var _patches: Array[FirePatch] = []
var _vfx: Array[TempVfx] = []

var _arrow_mesh: CylinderMesh
var _sphere_mesh: SphereMesh
var _ring_mesh: TorusMesh
var _disc_mesh: CylinderMesh
var _flash_mesh: SphereMesh

const MAX_TEMP_VFX := 96


func setup(enemy_container: Node3D) -> void:
	_enemy_container = enemy_container
	_arrow_mesh = CylinderMesh.new()
	_arrow_mesh.top_radius = 0.03
	_arrow_mesh.bottom_radius = 0.07
	_arrow_mesh.height = 0.95
	_sphere_mesh = SphereMesh.new()
	_sphere_mesh.radius = 0.24
	_sphere_mesh.height = 0.48
	_ring_mesh = TorusMesh.new()
	_ring_mesh.inner_radius = 0.85
	_ring_mesh.outer_radius = 1.0
	_disc_mesh = CylinderMesh.new()
	_disc_mesh.top_radius = 1.0
	_disc_mesh.bottom_radius = 1.0
	_disc_mesh.height = 0.06
	_flash_mesh = SphereMesh.new()
	_flash_mesh.radius = 0.48
	_flash_mesh.height = 0.96
	_flash_mesh.radial_segments = 10
	_flash_mesh.rings = 6


func clear_all() -> void:
	for p in _projs:
		if is_instance_valid(p.node):
			p.node.queue_free()
	_projs.clear()
	for fp in _patches:
		if is_instance_valid(fp.node):
			fp.node.queue_free()
	_patches.clear()
	for tv in _vfx:
		if is_instance_valid(tv.node):
			tv.node.queue_free()
	_vfx.clear()


func spawn_projectile(start_pos: Vector3, target: Enemy, dmg: float, def: Dictionary, source: Tower) -> void:
	var p := ActiveProj.new()
	p.start_pos = start_pos
	p.target = target
	p.target_pos = target.get_center_world()
	var dist := start_pos.distance_to(p.target_pos)
	p.duration = maxf(0.08, dist / maxf(1.0, float(def["proj_speed"])))
	p.dmg = dmg
	p.def = def
	p.source = source

	var proj_type: String = def["proj_type"]
	var mi := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.emission_enabled = true

	match proj_type:
		"cannonball", "siege_shell":
			mi.mesh = _sphere_mesh
			mi.scale = Vector3(1.15, 1.15, 1.15) if proj_type == "cannonball" else Vector3(1.55, 1.55, 1.55)
			mat.albedo_color = Color(0.18, 0.18, 0.20)
			mat.emission = Color(1.0, 0.45, 0.10)
			mat.emission_energy_multiplier = 1.2
			p.arc_height = clampf(dist * 0.28, 2.2, 5.5)
		"flak_shell":
			mi.mesh = _sphere_mesh
			mi.scale = Vector3(1.1, 1.1, 1.1)
			mat.albedo_color = Color(1.0, 0.72, 0.22)
			mat.emission = Color(1.0, 0.62, 0.14)
			mat.emission_energy_multiplier = 2.4
			p.arc_height = 0.6
		"fire_bomb":
			mi.mesh = _sphere_mesh
			mi.scale = Vector3(1.35, 1.35, 1.35)
			mat.albedo_color = Color(1.0, 0.40, 0.08)
			mat.emission = Color(1.0, 0.36, 0.04)
			mat.emission_energy_multiplier = 3.0
			p.arc_height = clampf(dist * 0.26, 2.0, 4.8)
		"arcane_orb":
			mi.mesh = _sphere_mesh
			mat.albedo_color = Color(0.45, 0.78, 1.0)
			mat.emission = Color(0.38, 0.72, 1.0)
			mat.emission_energy_multiplier = 2.8
		"banish_beam":
			mi.mesh = _sphere_mesh
			mi.scale = Vector3(1.15, 1.15, 1.15)
			mat.albedo_color = Color(0.92, 0.34, 1.0)
			mat.emission = Color(0.86, 0.26, 1.0)
			mat.emission_energy_multiplier = 3.0
		"holy_bolt":
			mi.mesh = _sphere_mesh
			mat.albedo_color = Color(1.0, 0.88, 0.35)
			mat.emission = Color(1.0, 0.82, 0.24)
			mat.emission_energy_multiplier = 2.8
		"frost_nova":
			mi.mesh = _sphere_mesh
			mi.scale = Vector3(1.25, 1.25, 1.25)
			mat.albedo_color = Color(0.55, 0.94, 1.0)
			mat.emission = Color(0.38, 0.88, 1.0)
			mat.emission_energy_multiplier = 2.8
		"sky_bolt":
			mi.mesh = _arrow_mesh
			mi.scale = Vector3(1.25, 1.35, 1.25)
			mat.albedo_color = Color(0.42, 0.90, 1.0)
			mat.emission = Color(0.35, 0.85, 1.0)
			mat.emission_energy_multiplier = 2.8
		"sniper_bolt":
			mi.mesh = _arrow_mesh
			mi.scale = Vector3(1.2, 1.35, 1.2)
			mat.albedo_color = Color(1.0, 0.85, 0.30)
			mat.emission = Color(1.0, 0.75, 0.20)
			mat.emission_energy_multiplier = 2.6
		"ranger_arrow":
			mi.mesh = _arrow_mesh
			mat.albedo_color = Color(0.35, 1.0, 0.55)
			mat.emission = Color(0.25, 0.95, 0.45)
			mat.emission_energy_multiplier = 2.2
		_:
			mi.mesh = _arrow_mesh
			mat.albedo_color = Color(0.95, 0.82, 0.50)
			mat.emission = Color(0.85, 0.65, 0.25)
			mat.emission_energy_multiplier = 1.1

	mi.material_override = mat
	mi.position = start_pos
	add_child(mi)
	p.node = mi
	_projs.append(p)


func spawn_chain_lightning(muzzle: Vector3, first_target: Enemy, dmg: float, def: Dictionary, source: Tower) -> void:
	var max_bounces := int(def["chain_count"])
	var hit_set := {}
	var prev_pos := muzzle
	var current_target := first_target
	var cur_dmg := dmg
	var pierce := float(def["armor_pierce"])
	var slow := float(def["slow"])
	var slow_dur := float(def["slow_dur"])
	var stun_dur := float(def["stun_dur"])
	var reveal_dur := float(def.get("reveal_on_hit_dur", 0.0))
	var can_detect := bool(def.get("can_detect_stealth", false))

	for jump in range(max_bounces):
		if not is_instance_valid(current_target) or current_target.is_dead:
			break
		hit_set[current_target.get_instance_id()] = true
		var next_pos := current_target.get_center_world()
		_spawn_lightning_arc(prev_pos, next_pos)
		_spawn_impact_flash(next_pos, Color(0.48, 0.94, 1.0), 0.72, 0.16)
		var cmult := _compute_class_mult(current_target, def)
		var was_mech := current_target.is_mechanical
		current_target.take_damage(cur_dmg, pierce, source, cmult)
		if not current_target.is_dead:
			if slow > 0.0:
				current_target.apply_slow(slow, slow_dur)
			if was_mech and stun_dur > 0.0:
				current_target.apply_stun(stun_dur)
			if reveal_dur > 0.0 and current_target.is_stealthed:
				current_target.reveal_stealth(reveal_dur)

		prev_pos = next_pos
		cur_dmg *= 0.84

		var best: Enemy = null
		var best_d := 7.2 * 7.2
		for c in _enemy_container.get_children():
			if c is Enemy:
				var e := c as Enemy
				if e.is_dead or hit_set.has(e.get_instance_id()):
					continue
				if e.is_currently_stealthed() and not can_detect:
					continue
				var d := prev_pos.distance_squared_to(e.get_center_world())
				if d < best_d:
					best_d = d
					best = e
		current_target = best


func spawn_heal_vfx(world_pos: Vector3, radius: float) -> void:
	_spawn_ring_burst(world_pos, radius * 0.72, Color(0.25, 1.0, 0.45), 0.45)


func spawn_evolution_vfx(world_pos: Vector3, accent: Color) -> void:
	_spawn_ring_burst(world_pos + Vector3(0.0, 0.2, 0.0), 3.6, accent, 0.55)
	var pillar := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.25
	cyl.bottom_radius = 1.45
	cyl.height = 9.0
	pillar.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(accent.r, accent.g, accent.b, 0.40)
	mat.emission_enabled = true
	mat.emission = accent
	mat.emission_energy_multiplier = 2.6
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pillar.material_override = mat
	pillar.position = world_pos + Vector3(0.0, 4.5, 0.0)
	add_child(pillar)

	var tv := TempVfx.new()
	tv.node = pillar
	tv.timer = 0.55
	tv.max_timer = 0.55
	tv.start_scale = Vector3(1.1, 1.0, 1.1)
	tv.end_scale = Vector3(0.15, 1.25, 0.15)
	_vfx.append(tv)


func _compute_class_mult(e: Enemy, def: Dictionary) -> float:
	var m := 1.0
	if e.is_flying:
		m *= float(def["vs_air_mult"])
	if e.is_mechanical:
		m *= float(def["vs_mech_mult"])
	if e.is_ethereal:
		var ev := float(def["vs_ethereal_mult"])
		if ev > 1.05:
			m *= ev
		elif float(def["armor_pierce"]) < 0.45:
			m *= 0.52
	return m


func _process(delta: float) -> void:
	for i in range(_projs.size() - 1, -1, -1):
		var p := _projs[i]
		if is_instance_valid(p.target) and not p.target.is_dead:
			p.target_pos = p.target.get_center_world()
		p.progress += delta / p.duration
		if p.progress >= 1.0:
			_on_projectile_hit(p)
			if is_instance_valid(p.node):
				p.node.queue_free()
			_projs.remove_at(i)
		else:
			var t := p.progress
			var pos := p.start_pos.lerp(p.target_pos, t)
			pos.y += sin(t * PI) * p.arc_height
			var next_t := minf(1.0, t + 0.05)
			var next_pos := p.start_pos.lerp(p.target_pos, next_t)
			next_pos.y += sin(next_t * PI) * p.arc_height
			p.node.position = pos
			var dir := next_pos - pos
			if dir.length_squared() > 0.0001 and p.node is MeshInstance3D and (p.node as MeshInstance3D).mesh == _arrow_mesh:
				p.node.look_at(pos + dir, Vector3.UP)
				p.node.rotate_object_local(Vector3.RIGHT, PI * 0.5)

	for i in range(_patches.size() - 1, -1, -1):
		var fp := _patches[i]
		fp.timer -= delta
		fp.tick_acc += delta
		if is_instance_valid(fp.node):
			var flicker := 1.0 + 0.05 * sin(fp.timer * 13.0)
			fp.node.scale = Vector3(fp.radius * flicker, 1.0, fp.radius * flicker)
			if fp.node is MeshInstance3D:
				var fmat := (fp.node as MeshInstance3D).material_override as StandardMaterial3D
				if fmat:
					fmat.albedo_color.a = clampf(fp.timer / 0.65, 0.0, 1.0) * 0.56
		if fp.tick_acc >= 0.25:
			var tick_dt := fp.tick_acc
			fp.tick_acc = 0.0
			for c in _enemy_container.get_children():
				if c is Enemy:
					var e := c as Enemy
					if e.is_dead or e.is_flying:
						continue
					var d := Vector2(e.global_position.x - fp.pos.x, e.global_position.z - fp.pos.z).length()
					if d <= fp.radius:
						var fsrc: Node = fp.source if is_instance_valid(fp.source) else null
						e.take_damage(fp.dps * tick_dt, 0.45, fsrc, 1.0, true)
		if fp.timer <= 0.0:
			if is_instance_valid(fp.node):
				fp.node.queue_free()
			_patches.remove_at(i)

	for i in range(_vfx.size() - 1, -1, -1):
		var tv := _vfx[i]
		tv.timer -= delta
		if tv.timer <= 0.0 or not is_instance_valid(tv.node):
			if is_instance_valid(tv.node):
				tv.node.queue_free()
			_vfx.remove_at(i)
		else:
			var u := 1.0 - (tv.timer / tv.max_timer)
			tv.node.scale = tv.start_scale.lerp(tv.end_scale, u)
			if tv.node is MeshInstance3D:
				var mat := (tv.node as MeshInstance3D).material_override
				if mat is StandardMaterial3D:
					(mat as StandardMaterial3D).albedo_color.a = clampf((1.0 - u) * 0.85, 0.0, 1.0)


func _on_projectile_hit(p: ActiveProj) -> void:
	var src: Tower = p.source if is_instance_valid(p.source) else null
	var hit_pos := p.target_pos
	var splash := float(p.def["splash"])
	var pierce := float(p.def["armor_pierce"])
	var shred := float(p.def["armor_shred"])
	var anti_heal := float(p.def["anti_heal_dur"])
	var slow := float(p.def["slow"])
	var slow_dur := float(p.def["slow_dur"])
	var brittle := float(p.def["brittle"])
	var stun_dur := float(p.def["stun_dur"])
	var burn_dps := float(p.def["burn_dps"])
	var burn_dur := float(p.def["burn_dur"])
	var crit_chance := float(p.def["crit_chance"])
	var crit_mult := float(p.def["crit_mult"])
	var hit_air := bool(p.def["can_hit_air"])
	var reveal_dur := float(p.def.get("reveal_on_hit_dur", 0.0))

	var final_dmg := p.dmg
	var is_crit := false
	if crit_chance > 0.0 and randf() < crit_chance:
		final_dmg *= crit_mult
		is_crit = true

	if splash > 0.0:
		for c in _enemy_container.get_children():
			if c is Enemy:
				var e := c as Enemy
				if e.is_dead or (e.is_flying and not hit_air):
					continue
				var dist := Vector2(e.global_position.x - hit_pos.x, e.global_position.z - hit_pos.z).length()
				if dist <= splash:
					var falloff := lerpf(1.0, 0.58, dist / splash)
					var cmult := _compute_class_mult(e, p.def)
					e.take_damage(final_dmg * falloff, pierce, src, cmult)
					if not e.is_dead:
						if slow > 0.0:
							e.apply_slow(slow, slow_dur)
						if brittle > 0.0:
							e.apply_brittle(brittle, slow_dur)
						if stun_dur > 0.0:
							e.apply_stun(stun_dur)
						if anti_heal > 0.0:
							e.apply_anti_heal(anti_heal)
						if shred > 0.0:
							e.apply_armor_shred(shred, 4.0)
						if reveal_dur > 0.0 and e.is_stealthed:
							e.reveal_stealth(reveal_dur)
						if burn_dps > 0.0:
							e.apply_burn(burn_dps * 0.55, 3.0, src)

		var pt: String = p.def["proj_type"]
		if pt == "frost_nova":
			_spawn_ring_burst(hit_pos, splash, Color(0.45, 0.94, 1.0), 0.42)
			_spawn_impact_flash(hit_pos, Color(0.62, 0.96, 1.0), splash * 0.68, 0.30)
		elif pt == "banish_beam":
			_spawn_ring_burst(hit_pos, splash, Color(0.84, 0.42, 1.0), 0.38)
			_spawn_impact_flash(hit_pos, Color(0.90, 0.46, 1.0), splash * 0.62, 0.26)
		elif pt == "flak_shell" or pt == "sky_bolt":
			_spawn_ring_burst(hit_pos, splash, Color(1.0, 0.78, 0.30), 0.34)
			_spawn_impact_flash(hit_pos, Color(1.0, 0.82, 0.34), splash * 0.55, 0.22)
		elif pt == "fire_bomb":
			_spawn_ring_burst(Vector3(hit_pos.x, 0.25, hit_pos.z), splash, Color(1.0, 0.42, 0.08), 0.38)
			_spawn_impact_flash(Vector3(hit_pos.x, 0.35, hit_pos.z), Color(1.0, 0.48, 0.10), splash * 0.72, 0.30)
			_spawn_fire_patch(Vector3(hit_pos.x, 0.08, hit_pos.z), splash * 0.78, burn_dps, burn_dur, src)
			_play_audio("impact_boom", -13.5)
		else:
			_spawn_ring_burst(Vector3(hit_pos.x, 0.25, hit_pos.z), splash, Color(1.0, 0.62, 0.18), 0.36)
			_spawn_impact_flash(Vector3(hit_pos.x, 0.35, hit_pos.z), Color(1.0, 0.58, 0.16), splash * 0.66, 0.28)
			_play_audio("impact_boom", -14.0)
	else:
		if is_instance_valid(p.target) and not p.target.is_dead:
			var cmult := _compute_class_mult(p.target, p.def)
			var dealt := p.target.take_damage(final_dmg, pierce, src, cmult)
			if not p.target.is_dead:
				if slow > 0.0:
					p.target.apply_slow(slow, slow_dur)
				if shred > 0.0:
					p.target.apply_armor_shred(shred, 4.0)
				if reveal_dur > 0.0 and p.target.is_stealthed:
					p.target.reveal_stealth(reveal_dur)
				if anti_heal > 0.0:
					p.target.apply_anti_heal(anti_heal)
			var pt_single: String = p.def["proj_type"]
			var hit_col := _get_single_hit_color(pt_single)
			_spawn_impact_flash(hit_pos, hit_col, 0.78 if pt_single in ["holy_bolt", "arcane_orb", "sniper_bolt"] else 0.52, 0.18)
			if is_crit:
				_spawn_ring_burst(hit_pos, 1.45, Color(1.0, 0.88, 0.25), 0.26)
				_play_audio("crit", -11.0)
				floating_text_requested.emit(hit_pos + Vector3(0.0, 1.1, 0.0), "KRIT %d!" % int(round(dealt)), Color(1.0, 0.85, 0.25), true)


func _get_single_hit_color(proj_type: String) -> Color:
	match proj_type:
		"arcane_orb":
			return Color(0.45, 0.82, 1.0)
		"holy_bolt":
			return Color(1.0, 0.90, 0.36)
		"sniper_bolt":
			return Color(1.0, 0.84, 0.28)
		"ranger_arrow":
			return Color(0.38, 1.0, 0.58)
		_:
			return Color(1.0, 0.86, 0.56)


func _play_audio(sfx_name: String, vol_db: float) -> void:
	var gm := get_parent()
	if gm and "audio_mgr" in gm and gm.audio_mgr:
		gm.audio_mgr.play(sfx_name, vol_db)


func _spawn_impact_flash(pos: Vector3, col: Color, max_scale: float, dur: float) -> void:
	if _vfx.size() >= MAX_TEMP_VFX or not _flash_mesh:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = _flash_mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(col.r, col.g, col.b, 0.75)
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.8
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	mi.position = pos
	add_child(mi)

	var tv := TempVfx.new()
	tv.node = mi
	tv.timer = dur
	tv.max_timer = dur
	tv.start_scale = Vector3.ONE * 0.22
	tv.end_scale = Vector3.ONE * max_scale
	_vfx.append(tv)


func _spawn_ring_burst(pos: Vector3, max_radius: float, col: Color, dur: float) -> void:
	if _vfx.size() >= MAX_TEMP_VFX:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = _ring_mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(col.r, col.g, col.b, 0.85)
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.6
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	mi.position = pos
	add_child(mi)

	var tv := TempVfx.new()
	tv.node = mi
	tv.timer = dur
	tv.max_timer = dur
	tv.start_scale = Vector3(0.3, 0.8, 0.3)
	tv.end_scale = Vector3(max_radius, 0.8, max_radius)
	_vfx.append(tv)


func _spawn_fire_patch(pos: Vector3, radius: float, dps: float, dur: float, source: Tower) -> void:
	if _patches.size() > 14:
		var oldest := _patches[0]
		if is_instance_valid(oldest.node):
			oldest.node.queue_free()
		_patches.remove_at(0)

	var mi := MeshInstance3D.new()
	mi.mesh = _disc_mesh
	mi.scale = Vector3(radius, 1.0, radius)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.38, 0.06, 0.56)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.34, 0.04)
	mat.emission_energy_multiplier = 2.3
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	mi.position = pos
	add_child(mi)

	var fp := FirePatch.new()
	fp.node = mi
	fp.pos = pos
	fp.radius = radius
	fp.dps = dps
	fp.timer = dur
	fp.source = source
	_patches.append(fp)


func _spawn_lightning_arc(a: Vector3, b: Vector3) -> void:
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	var segments := 6
	var prev := a
	for s in range(1, segments + 1):
		var t := float(s) / float(segments)
		var pt := a.lerp(b, t)
		if s < segments:
			pt += Vector3(randf_range(-0.45, 0.45), randf_range(-0.35, 0.45), randf_range(-0.45, 0.45))
		im.surface_add_vertex(prev)
		im.surface_add_vertex(pt)
		prev = pt
	im.surface_end()

	var mi := MeshInstance3D.new()
	mi.mesh = im
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.96, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.45, 0.92, 1.0)
	mat.emission_energy_multiplier = 3.8
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	add_child(mi)

	var tv := TempVfx.new()
	tv.node = mi
	tv.timer = 0.18
	tv.max_timer = 0.18
	tv.start_scale = Vector3.ONE
	tv.end_scale = Vector3.ONE
	_vfx.append(tv)
