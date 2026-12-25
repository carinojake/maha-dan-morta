extends SceneTree
## Headless QA test for Q-CH09-SUNLESS-GATE + SaveManager integration + VFX anchors.

const SaveManager = preload("res://scripts/save_manager.gd")
const QUEST_SCENE := preload("res://scenes/levels/ch09_tower_base_pending.tscn")
const TEMP_SAVE_PATH := "user://test_q_ch09_sunless_gate.json"

var _failures: Array[String] = []


func _assert_true(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)


func _init() -> void:
	var q = QUEST_SCENE.instantiate()
	root.add_child(q)

	# 1. Step 1: Blossom calms backlash but keeps FrostRecoil
	_assert_true(q.current_step == q.Step.USE_BLOSSOM, "Initial step must be USE_BLOSSOM")
	_assert_true(not q.inspect_sun_stone(1.0), "Must not skip Step 1")
	_assert_true(q.use_frost_ember_blossom(), "Blossom use should succeed")
	_assert_true(q.frost_recoil == true, "FrostRecoil must remain active after blossom")

	# 2. Combat guard: forms 7-9 blocked solo, allowed with Xiao Huo linked
	var solo_cast: Dictionary = q.try_cast_sword_form(8, false)
	_assert_true(not bool(solo_cast.get("allowed", true)), "Form 8 solo must be blocked during FrostRecoil")
	_assert_true(int(solo_cast.get("executed_form", 0)) == 6, "Blocked form 8 must fall back to form 6")
	var linked_cast: Dictionary = q.try_cast_sword_form(8, true)
	_assert_true(bool(linked_cast.get("allowed", false)), "Form 8 must be allowed when Xiao Huo linked")

	# 3. Step 2: Sun Stone requires Xiao Huo <= 2.0m
	_assert_true(not q.inspect_sun_stone(2.5), "Sun Stone must reject Xiao Huo > 2.0m")
	_assert_true(q.inspect_sun_stone(1.5), "Sun Stone should unlock when Xiao Huo <= 2.0m")
	_assert_true(q.reveal_triad_seal and q.ink_rift_open, "Triad seal and ink rift must open")

	# 4. Step 3 & 4: Rift + Broken Iron Crest clue
	_assert_true(q.cross_ink_rift(), "Crossing open ink rift should succeed")
	_assert_true(q.inspect_broken_iron_crest(), "Inspecting Broken Iron Crest should succeed")
	_assert_true(q.clues.has("broken_iron_crest"), "Clue array must contain broken_iron_crest")

	# 5. Save & reload roundtrip through SaveManager preserves existing save fields
	var base_save := SaveManager.load_data(TEMP_SAVE_PATH)
	base_save["spirit_jade"] = 321
	SaveManager.save_data(base_save, TEMP_SAVE_PATH)
	_assert_true(q.save_quest_state(TEMP_SAVE_PATH), "Quest save via SaveManager should succeed")
	var reloaded_base := SaveManager.load_data(TEMP_SAVE_PATH)
	_assert_true(int(reloaded_base.get("spirit_jade", 0)) == 321, "SaveManager must preserve existing spirit_jade")
	_assert_true(reloaded_base.get("quest_states", {}).has("Q-CH09-SUNLESS-GATE"), "SaveManager must store quest_states entry")
	var q2 = QUEST_SCENE.instantiate()
	root.add_child(q2)
	_assert_true(q2.load_quest_state(TEMP_SAVE_PATH), "Quest load via SaveManager should succeed")
	_assert_true(q2.clues.has("broken_iron_crest"), "Reloaded quest must retain broken_iron_crest")
	_assert_true(q2.frost_recoil == true, "Reloaded quest must retain FrostRecoil")
	_assert_true(q2.current_step == q2.Step.ENTER_SUNLESS_TEMPLE, "Reloaded quest step must match")

	# 6. VFX/Art anchors and 3D SubViewport bridges for MDP-VFX-ICE-001
	_assert_true(q2.get_node_or_null("BG_TowerRuins/Art_S01_TowerBackdrop_Slot") != null, "Missing S01 backdrop slot")
	_assert_true(q2.get_node_or_null("BG_TowerRuins/Art_S06_SunlessGate_Slot") != null, "Missing S06 sunless gate slot")
	_assert_true(q2.vfx_frost_recoil != null and q2.vfx_frost_recoil.visible, "FrostRecoil VFX anchor must be active")
	_assert_true(q2.vfx_sun_stone_seal != null and q2.vfx_sun_stone_seal.visible, "TriadSeal VFX anchor must be visible")
	_assert_true(q2.vfx_ink_rift_storm != null and q2.vfx_ink_rift_storm.visible, "InkRift IceStorm VFX anchor must be visible")

	var spear_bridge = q2.get_node_or_null("VFX_Hooks/VFX_FrostRecoil_Anchor/IceSpearBridge")
	var seal_bridge = q2.get_node_or_null("VFX_Hooks/VFX_SunStone_TriadSeal_Anchor/TriadSealBridge")
	var storm_bridge = q2.get_node_or_null("VFX_Hooks/VFX_InkRift_IceStorm_Anchor/IceStormBridge")
	_assert_true(spear_bridge != null and spear_bridge.is_bridge_ready(), "IceSpear SubViewport bridge must be ready")
	_assert_true(seal_bridge != null and seal_bridge.is_bridge_ready(), "TriadSeal SubViewport bridge must be ready")
	_assert_true(storm_bridge != null and storm_bridge.is_bridge_ready(), "IceStorm SubViewport bridge must be ready")
	_assert_true(storm_bridge.viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "Visible IceStorm bridge must update")
	storm_bridge.set_bridge_active(false)
	_assert_true(storm_bridge.viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED, "Hidden IceStorm bridge must pause viewport")
	storm_bridge.set_bridge_active(true)

	# 7. Step 5: Enter Sunless Temple
	_assert_true(q2.confirm_enter_sunless_temple(), "Entering Sunless Temple should succeed")
	_assert_true(q2.current_step == q2.Step.COMPLETED, "Final step must be COMPLETED")

	if FileAccess.file_exists(TEMP_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_SAVE_PATH))

	if _failures.is_empty():
		print("PASS: test_q_ch09_sunless_gate (all assertions passed)")
		quit(0)
	else:
		for f in _failures:
			printerr("FAIL: " + f)
		quit(1)
