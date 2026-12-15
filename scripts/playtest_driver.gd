class_name PlaytestDriver
extends Node

const SAVE_SUBDIR := "user://playtest_out"

var _game: GameManager
var _iter := 6
var _start_level := 0
var _end_level := -1
var _artifact_dir := ""
var _fps_samples: Array[float] = []


func start_playtest(game: GameManager) -> void:
	_game = game
	_artifact_dir = ProjectSettings.globalize_path(SAVE_SUBDIR)
	var env_dir := OS.get_environment("PLAYTEST_OUT_DIR")
	if env_dir != "":
		_artifact_dir = env_dir
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--iter="):
			_iter = int(arg.substr(7))
		elif arg.begins_with("--start-level="):
			_start_level = int(arg.substr(14))
		elif arg.begins_with("--end-level="):
			_end_level = int(arg.substr(12))
		elif arg.begins_with("--out-dir="):
			_artifact_dir = arg.substr(10)
	DirAccess.make_dir_recursive_absolute(_artifact_dir)
	_run_full_campaign_audit()


func _process(_delta: float) -> void:
	_fps_samples.append(Engine.get_frames_per_second())


func _capture(shot_name: String) -> void:
	var prev_scale := Engine.time_scale
	Engine.time_scale = 1.0
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := "%s/audit_pass%d_%s.png" % [_artifact_dir, _iter, shot_name]
	img.save_png(path)
	print("[AUDIT] Saved screenshot: ", path)
	Engine.time_scale = prev_scale


func _wait_sim(sim_seconds: float, speed: float = 10.0) -> void:
	Engine.time_scale = speed
	var elapsed := 0.0
	while elapsed < sim_seconds and not _game.game_over:
		await get_tree().process_frame
		elapsed += get_process_delta_time()


func _wait_until_wave_clear() -> void:
	Engine.time_scale = 14.0
	var guard_frames := 0
	while _game.wave_active and not _game.game_over and guard_frames < 10000:
		await get_tree().process_frame
		guard_frames += 1


func _run_full_campaign_audit() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

	# 1. Capture updated 15-enemy Gegner-Lexikon
	_game.open_main_menu()
	await get_tree().process_frame
	_game.hud.select_main_menu_tab(2)
	await _capture("01_lexikon_15")

	# 2. Functional Stealth Detection Assertion:
	# Guard tower alone CANNOT hit stealthed phantom; adding Sanctum reveals it for ALL towers!
	_game.load_level(3, 1, false)
	await get_tree().process_frame
	_game.gold = 500
	var ranked_l4 := _rank_build_tiles()
	var t_tile := ranked_l4[0]
	var s_tile := ranked_l4[1]
	_game.build_tower("scout", t_tile)
	_game.select_tower(_game.towers_by_tile[t_tile])
	_game.evolve_selected_tower("guard")
	var guard_tower: Tower = _game.towers_by_tile[t_tile]

	# Spawn test phantom near that guard tower
	var test_phantom := Enemy.new()
	_game.enemies_node.add_child(test_phantom)
	test_phantom.setup("phantom", 2.0, _game.map_builder, 0, 8.0)
	guard_tower.global_position = test_phantom.global_position + Vector3(0.0, 0.36, 4.0)

	await _wait_sim(1.0, 4.0)
	var guard_alone_dmg := guard_tower.total_damage
	var phantom_ignored := (guard_alone_dmg == 0.0 and is_instance_valid(test_phantom) and test_phantom.is_currently_stealthed())

	# Now place Sanctum (DETEKTOR-AURA 10m) near phantom & guard
	_game.build_tower("sanctum", s_tile, true)
	var sanctum_tower: Tower = _game.towers_by_tile[s_tile]
	sanctum_tower.global_position = test_phantom.global_position + Vector3(2.5, 0.36, 4.0)

	await _wait_sim(1.4, 4.0)
	var after_sanctum_revealed := is_instance_valid(test_phantom) and test_phantom.revealed_timer > 0.0
	var guard_now_hits := guard_tower.total_damage > 0.0
	var stealth_check := {
		"guard_alone_dmg": guard_alone_dmg,
		"phantom_ignored_without_detector": phantom_ignored,
		"after_sanctum_revealed": after_sanctum_revealed,
		"guard_hits_after_sanctum_reveal": guard_now_hits,
	}
	print("[AUDIT] Stealth check: ", stealth_check)

	# 3. Play Campaign Levels in configured range on Kommandant
	var level_results := []
	var ui_checks := {
		"rune_tooltip_tested": false,
		"rune_tooltip_visible_on_hover": false,
		"rune_tooltip_text": "",
		"max_omni_lights": 0,
	}
	var start_l := clampi(_start_level, 0, CampaignData.get_level_count() - 1)
	var end_l := CampaignData.get_level_count() if _end_level < 0 else clampi(_end_level, start_l + 1, CampaignData.get_level_count())
	for lvl_idx in range(start_l, end_l):
		_game.load_level(lvl_idx, 1, false)
		await get_tree().process_frame

		var omni_cnt := _count_omni_lights(get_tree().root)
		ui_checks["max_omni_lights"] = maxi(int(ui_checks["max_omni_lights"]), omni_cnt)

		# Targeted Cycle 1 UI/Visual checks on L5 (index 4: mutator + 3 runes)
		if lvl_idx == 4:
			await _run_l5_ui_visual_checks(ui_checks)

		var ranked_tiles := _rank_build_tiles()
		var roles := _roles_for_level(lvl_idx)
		var plan := []
		for i in range(mini(ranked_tiles.size(), roles.size())):
			plan.append({"tile": ranked_tiles[i], "path": roles[i]})

		var l3_deposited := false
		var l5_deposited := false
		var l10_deposited := false
		var l12_deposited := false
		var max_lives_seen := _game.lives

		var total_waves := _game._get_total_waves()
		for w in range(1, total_waves + 1):
			if _game.game_over:
				break
			if lvl_idx == 2 and not l3_deposited and w == 2 and _game.gold >= 100:
				l3_deposited = _game.deposit_in_bank(100, 1)
			elif lvl_idx == 4 and not l5_deposited and w >= 2 and w <= total_waves - 3 and _game.gold >= 250:
				l5_deposited = _game.deposit_in_bank(250, 3)
			elif lvl_idx == 9 and not l10_deposited and w == 4 and _game.gold >= 300:
				l10_deposited = _game.deposit_in_bank(300, 4)
			elif lvl_idx == 11 and not l12_deposited and w == 4 and _game.gold >= 300:
				l12_deposited = _game.deposit_in_bank(300, 4)

			_advance_plan(plan, lvl_idx)
			_game.call_next_wave()

			if lvl_idx == 4 and w == total_waves:
				await _wait_sim(7.5, 8.0)
				await _capture("02_l5_island_center")
			elif lvl_idx == 6 and w == total_waves:
				await _wait_sim(7.5, 8.0)
				await _capture("03_l7_north_south_ice")
			elif lvl_idx == 13 and w == total_waves:
				await _wait_sim(8.5, 8.0)
				await _capture("04_l14_horiz_rivers_hyjal")
			elif lvl_idx == 15 and w == total_waves:
				await _wait_sim(8.5, 8.0)
				await _capture("05_l16_compass_360")
			elif lvl_idx == 18 and w == total_waves:
				await _wait_sim(8.5, 8.0)
				await _capture("06_l19_5p_cross_river")
			elif lvl_idx == 19 and w == total_waves:
				await _wait_sim(9.5, 8.0)
				await _capture("07_l20_6p_dual_gate_finale")
			elif lvl_idx == 20 and w == 6:
				await _wait_sim(6.5, 8.0)
				await _capture("08_l21_3d_elevations")
			elif lvl_idx == 21 and w == 4:
				await _wait_sim(4.5, 8.0)
				await _capture("09_l22_dyn_announced")
			elif lvl_idx == 21 and w == 5:
				await _wait_sim(5.5, 8.0)
				await _capture("10_l22_dyn_opened")
			elif lvl_idx == 25 and w == 9:
				await _wait_sim(7.5, 8.0)
				await _capture("11_l26_cataclysm_breach")
			elif lvl_idx == 26 and w == 7:
				await _wait_sim(6.5, 8.0)
				await _capture("12_l27_gruft_aufbruch")
			elif lvl_idx == 30 and w == 7:
				await _wait_sim(6.5, 8.0)
				await _capture("13_l31_surprise_wave")
			elif lvl_idx == 31 and w == total_waves:
				await _wait_sim(10.0, 8.0)
				await _capture("14_l32_finale")

			await _wait_until_wave_clear()
			max_lives_seen = maxi(max_lives_seen, _game.lives)

		var mstat := _game.get_mission_status()
		var victory := _game.lives > 0 and _game.current_wave_idx >= total_waves and not _game.wave_active
		var life_cap := _game.get_boss_bounty_life_cap()
		var cap_ok := (_game.active_mutator != "boss_bounty") or (max_lives_seen <= life_cap and _game.lives <= life_cap)
		level_results.append({
			"level": lvl_idx + 1,
			"name": _game.level_def["name"],
			"portals": _game.map_builder.get_path_count(),
			"gates": _game.map_builder.citadels_list.size(),
			"max_elev_tier": _game.map_builder.max_elevation_tier,
			"high_ground_towers": _game._count_high_ground_towers(),
			"dynamic_breaches_survived": _game.dynamic_breaches_survived,
			"mutator": _game.active_mutator,
			"grid": "%dx%d" % [_game.map_builder.grid_w, _game.map_builder.grid_h],
			"victory": victory,
			"waves_cleared": _game.current_wave_idx if victory else maxi(0, _game.current_wave_idx - 1),
			"total_waves": total_waves,
			"lives_remaining": _game.lives,
			"max_lives_seen": max_lives_seen,
			"boss_bounty_cap": life_cap,
			"boss_bounty_cap_ok": cap_ok,
			"gold_remaining": _game.gold,
			"gold_earned": _game.total_gold_earned,
			"bank_interest": _game.bank_mgr.total_interest_earned,
			"mission_done": mstat["done"],
			"mission_progress": mstat["progress"],
			"stars": int(_game.campaign_stars.get(lvl_idx, 0)),
			"kills": _game.total_kills,
			"leaked": _game.total_leaked,
			"air_leaks": _game.air_leaks,
			"mech_kills": _game.mech_kills,
			"ethereal_kills": _game.ethereal_kills,
			"towers_built": _game.towers_built_count,
			"evolutions_done": _game.evolutions_done_count,
		})
		print("[AUDIT] L%d (%dP, %dW, E%d, D%d) %s -> victory=%s lives=%d mission=%s" % [
			lvl_idx + 1, _game.map_builder.get_path_count(), total_waves,
			_game.map_builder.max_elevation_tier, _game.dynamic_breaches_survived,
			_game.level_def["name"], str(victory), _game.lives, str(mstat["done"])
		])

	var avg_fps := 0.0
	if not _fps_samples.is_empty():
		var s := 0.0
		for v in _fps_samples:
			s += v
		avg_fps = s / float(_fps_samples.size())

	var report := {
		"pass": _iter,
		"stealth_check": stealth_check,
		"ui_checks": ui_checks,
		"levels": level_results,
		"avg_fps": round(avg_fps * 10.0) / 10.0,
	}
	var out_path := "%s/campaign_audit_pass%d.json" % [_artifact_dir, _iter]
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(report, "\t"))
		f.close()
	print("[AUDIT] Report written to: ", out_path)
	await get_tree().process_frame
	get_tree().quit(0)


func _rank_build_tiles() -> Array[Vector2i]:
	var mb := _game.map_builder
	var scored := []
	for z in range(mb.grid_h):
		for x in range(mb.grid_w):
			var g := Vector2i(x, z)
			if not mb.is_buildable(g):
				continue
			var wp := mb.tile_to_world(x, z, 0.0)
			var road_hits := 0
			for rc in mb.road_cells.keys():
				var rpos := mb.tile_to_world(rc.x, rc.y, 0.0)
				if wp.distance_to(rpos) <= 13.0:
					road_hits += 1
			var rune_bonus := 6.0 if mb.get_rune_at(g) != "" else 0.0
			var elev_bonus := 4.5 * float(mb.get_tile_elevation(g))
			var best_cit_prox := 0.0
			for cit in mb.citadels_list:
				var cwp := mb.tile_to_world(cit.x, cit.y, 0.0)
				var prox := maxf(0.0, 4.5 - wp.distance_to(cwp) * 0.08)
				best_cit_prox = maxf(best_cit_prox, prox)
			scored.append({"tile": g, "score": float(road_hits) + rune_bonus + elev_bonus + best_cit_prox})
	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["score"]) > float(b["score"])
	)
	var out: Array[Vector2i] = []
	for item in scored:
		out.append(item["tile"])
	if mb.citadels_list.size() > 1 and out.size() >= 8:
		# Ensure balanced coverage near EVERY citadel gate by interleaving tiles closest to each gate
		var by_gate := []
		for cit in mb.citadels_list:
			var cwp := mb.tile_to_world(cit.x, cit.y, 0.0)
			var gate_list := scored.duplicate()
			gate_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				var wa := mb.tile_to_world(a["tile"].x, a["tile"].y, 0.0).distance_to(cwp) - float(a["score"]) * 0.6
				var wb := mb.tile_to_world(b["tile"].x, b["tile"].y, 0.0).distance_to(cwp) - float(b["score"]) * 0.6
				return wa < wb
			)
			by_gate.append(gate_list)
		var balanced: Array[Vector2i] = []
		var seen := {}
		for k in range(out.size()):
			var g_idx := k % by_gate.size()
			var arr: Array = by_gate[g_idx]
			for item in arr:
				var gt: Vector2i = item["tile"]
				if not seen.has(gt):
					seen[gt] = true
					balanced.append(gt)
					break
		return balanced
	return out


func _roles_for_level(lvl_idx: int) -> Array:
	match lvl_idx:
		0: # L1: Meadow 8W + Boss (Scout + Cannon unlocked)
			return [
				["scout", "guard", "marksman"],
				["cannon", "siege"],
				["scout", "guard", "ranger"],
				["cannon", "dragonfire"],
				["scout", "guard", "marksman"],
			]
		1: # L2: Elven Air 9W + Boss (Scout + Cannon + Skyguard unlocked)
			return [
				["skyguard", "flak_battery"],
				["skyguard", "flak_battery"],
				["scout", "guard", "marksman"],
				["cannon", "siege"],
				["skyguard", "flak_battery"],
				["scout", "guard", "ranger"],
			]
		2: # L3: Dwarven Mechs + Shield + Mech-Boss (Arcane + Frost unlocked)
			return [
				["arcane", "storm"],
				["frost_obelisk", "glacier_citadel"],
				["cannon", "siege"],
				["skyguard", "flak_battery"],
				["arcane", "storm"],
				["cannon", "siege"],
			]
		3: # L4: Swamp Stealth + Necromancer + Tarn-Boss 10W (Sanctum unlocked!)
			return [
				["arcane", "banisher"],
				["sanctum", "war_banner"],
				["cannon", "dragonfire"],
				["frost_obelisk", "glacier_citadel"],
				["arcane", "storm"],
				["skyguard", "flak_battery"],
				["arcane", "banisher"],
				["scout", "guard", "marksman"],
			]
		4: # L5: Coast Zeppelins + Splitter + Shield + Gold-Vault 10W
			return [
				["scout", "guard", "marksman"],
				["skyguard", "flak_battery"],
				["arcane", "banisher"],
				["skyguard", "flak_battery"],
				["sanctum", "war_banner"],
				["frost_obelisk", "glacier_citadel"],
				["cannon", "dragonfire"],
				["sanctum", "gold_vault"],
				["arcane", "storm"],
				["scout", "guard", "ranger"],
				["cannon", "siege"],
				["scout", "guard", "marksman"],
			]
		13: # L14: Hyjal 0 Air Leaks -> Skyguard + Sanctum + Arcane right away!
			return [
				["skyguard", "flak_battery"],
				["skyguard", "flak_battery"],
				["arcane", "banisher"],
				["sanctum", "war_banner"],
				["scout", "guard", "marksman"],
				["skyguard", "flak_battery"],
				["cannon", "siege"],
				["arcane", "storm"],
				["skyguard", "flak_battery"],
				["sanctum", "war_banner"],
				["cannon", "dragonfire"],
				["scout", "guard", "ranger"],
				["arcane", "banisher"],
				["cannon", "siege"],
				["arcane", "storm"],
				["scout", "guard", "marksman"],
				["skyguard", "flak_battery"],
				["sanctum", "war_banner"],
			]
		_: # L6..L20: Symmetric multi-gate pairs (covers Stealth, Air, Mech & Bosses on both flanks)
			var arr := [
				["arcane", "banisher"],
				["arcane", "banisher"],
				["skyguard", "flak_battery"],
				["skyguard", "flak_battery"],
				["scout", "guard", "marksman"],
				["scout", "guard", "marksman"],
				["sanctum", "war_banner"],
				["sanctum", "war_banner"],
				["cannon", "dragonfire"],
				["cannon", "dragonfire"],
				["arcane", "storm"],
				["arcane", "storm"],
				["cannon", "siege"],
				["cannon", "siege"],
				["skyguard", "flak_battery"],
				["skyguard", "flak_battery"],
				["scout", "guard", "ranger"],
				["scout", "guard", "ranger"],
				["arcane", "banisher"],
				["arcane", "banisher"],
				["sanctum", "war_banner"],
				["cannon", "dragonfire"],
				["scout", "guard", "marksman"],
				["skyguard", "flak_battery"],
				["scout", "guard", "marksman"],
				["skyguard", "flak_battery"],
				["arcane", "banisher"],
				["arcane", "banisher"],
				["cannon", "siege"],
				["cannon", "siege"],
				["sanctum", "war_banner"],
				["sanctum", "war_banner"],
				["skyguard", "flak_battery"],
				["scout", "guard", "marksman"],
			]
			return arr


func _advance_plan(plan: Array, lvl_idx: int = 0) -> void:
	var max_towers := 34 if lvl_idx >= 16 else (24 if lvl_idx >= 9 else 16)
	# Pass A: establish initial core coverage (first 4 slots = both gates / center ring) before upgrading
	var front_limit := mini(plan.size(), 4 if lvl_idx >= 5 else 3)
	for i in range(front_limit):
		var tile: Vector2i = plan[i]["tile"]
		var path: Array = plan[i]["path"]
		if not _game.towers_by_tile.has(tile) and _game.towers_node.get_child_count() < max_towers:
			_game.build_tower(path[0], tile)
	# Pass B: build remaining slots, evolve existing towers, and overcharge Tier-3 towers
	for entry in plan:
		var tile: Vector2i = entry["tile"]
		var path: Array = entry["path"]
		if not _game.towers_by_tile.has(tile):
			if _game.towers_node.get_child_count() < max_towers:
				_game.build_tower(path[0], tile)
		if _game.towers_by_tile.has(tile):
			var t: Tower = _game.towers_by_tile[tile]
			if is_instance_valid(t):
				_game.select_tower(t)
				for step_idx in range(1, path.size()):
					var cur_idx := path.find(t.tower_id)
					if cur_idx != -1 and cur_idx < step_idx:
						_game.evolve_selected_tower(path[step_idx])
				if int(TowerData.get_def(t.tower_id)["tier"]) == 3 and t.can_overcharge() and _game.gold >= t.get_next_overcharge_cost() + 120:
					_game.overcharge_selected_tower()
	_game.select_tower(null)


func _count_omni_lights(node: Node) -> int:
	var cnt := 1 if node is OmniLight3D else 0
	for c in node.get_children():
		cnt += _count_omni_lights(c)
	return cnt


func _run_l5_ui_visual_checks(ui_checks: Dictionary) -> void:
	await get_tree().process_frame
	await get_tree().process_frame

	# 1. Capture L5 initial view showing Mission + Mutator pills, Zoom bar, Wave Intel, and unclaimed Rune Label3Ds + crystals
	await _capture("01b_l5_mutator_and_runes")

	# 2. Hide wave intel briefly, build one Scout on a rune tile to check claimed rune + upgrade preview, and hover another unclaimed rune
	if _game.hud._wave_intel_panel:
		_game.hud._wave_intel_panel.visible = false
	var runes: Array = _game.map_builder.rune_tiles.keys()
	var hover_rune: Vector2i = runes[0] if runes.size() > 0 else Vector2i.ZERO
	if runes.size() >= 2:
		var claim_rune: Vector2i = runes[0]
		hover_rune = runes[1]
		_game.build_tower("scout", claim_rune)
		_game.select_tower(_game.towers_by_tile[claim_rune])

	if runes.size() > 0:
		var cam3d := _game.rts_cam.get_camera()
		var wp := _game.map_builder.tile_to_world(hover_rune.x, hover_rune.y, MapBuilder.PLATEAU_Y)
		var sp := cam3d.unproject_position(wp)
		get_viewport().warp_mouse(sp)
		await get_tree().process_frame
		await get_tree().process_frame
		ui_checks["rune_tooltip_tested"] = true
		ui_checks["rune_tooltip_visible_on_hover"] = _game.hud._rune_tooltip_panel.visible
		if _game.hud._rune_tooltip_panel.visible:
			ui_checks["rune_tooltip_text"] = "%s | %s" % [_game.hud._rune_tip_title.text, _game.hud._rune_tip_bonus.text]
	await _capture("01c_l5_rune_hover_and_upgrade")

	# 3. Open '?' help modal to inspect compact 3-Rune Legend
	_game.hud.close_all_modals()
	_game.hud._help_panel.visible = true
	await _capture("01d_help_rune_legend")
	_game.hud.close_all_modals()

	# 4. Reload L5 cleanly for normal campaign audit playtest
	_game.load_level(4, 1, false)
	await get_tree().process_frame
