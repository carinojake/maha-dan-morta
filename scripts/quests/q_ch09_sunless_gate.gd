extends Node2D
## Quest controller for Q-CH09-SUNLESS-GATE (Ch. 9 / Arc 2 opening).
## Connected to scripts/save_manager.gd under quest_states["Q-CH09-SUNLESS-GATE"].
## Note: World Bible v1.3 / Canon C-001–C-023 files remain untouched.

const SaveManager = preload("res://scripts/save_manager.gd")

signal step_changed(new_step: int, label: String)
signal frost_recoil_warning(requested_form: int, fallback_form: int)
signal triad_seal_revealed()
signal clue_collected(clue_id: String)
signal transition_requested(target_zone: String)
signal vfx_cue_requested(anchor_name: String, vfx_id: String)

const QUEST_ID := "Q-CH09-SUNLESS-GATE"
const CLUE_BROKEN_IRON_CREST := "broken_iron_crest"
const TARGET_ZONE_SUNLESS_TEMPLE := "sunless_temple_ruins_pending"
const XIAO_HUO_LINK_RANGE := 2.0
const DEFAULT_QUEST_SAVE_PATH := "user://save_data.json"

## Mapped to in-project copy of Gate 1 3D VFX rendered via SubViewport bridges.
const VFX_SLOTS := {
	"VFX_FrostRecoil_Anchor": {
		"vfx_id": "MDP-VFX-ICE-001",
		"source": "res://vfx/ice_storm/IceSpear.tscn",
		"shot": "S02",
	},
	"VFX_SunStone_TriadSeal_Anchor": {
		"vfx_id": "MDP-VFX-ICE-001",
		"source": "res://vfx/ice_storm/IceSpear.tscn",
		"shot": "S04-S05",
	},
	"VFX_InkRift_IceStorm_Anchor": {
		"vfx_id": "MDP-VFX-ICE-001",
		"source": "res://vfx/ice_storm/IceStorm.tscn",
		"shot": "S06",
	},
}

enum Step {
	USE_BLOSSOM = 0,
	INSPECT_SUN_STONE = 1,
	CROSS_INK_RIFT = 2,
	INSPECT_CREST = 3,
	ENTER_SUNLESS_TEMPLE = 4,
	COMPLETED = 5,
}

var current_step: int = Step.USE_BLOSSOM
var blossom_used: bool = false
var frost_recoil: bool = true
var reveal_triad_seal: bool = false
var ink_rift_open: bool = false
var clues: Array[String] = []
var entered_sunless_temple: bool = false

var sun_stone_node: Node2D
var ink_rift_portal: Node2D
var crest_pickup: Node2D
var stair_exit: Node2D
var vfx_frost_recoil: Node2D
var vfx_sun_stone_seal: Node2D
var vfx_ink_rift_storm: Node2D


func _resolve_nodes() -> void:
	if sun_stone_node == null:
		sun_stone_node = get_node_or_null("MG_Interactables/SunStone_Node")
	if ink_rift_portal == null:
		ink_rift_portal = get_node_or_null("MG_Interactables/InkRift_Portal")
	if crest_pickup == null:
		crest_pickup = get_node_or_null("MG_Interactables/BrokenIronCrest_Pickup")
	if stair_exit == null:
		stair_exit = get_node_or_null("MG_Interactables/SunlessStair_Exit")
	if vfx_frost_recoil == null:
		vfx_frost_recoil = get_node_or_null("VFX_Hooks/VFX_FrostRecoil_Anchor")
	if vfx_sun_stone_seal == null:
		vfx_sun_stone_seal = get_node_or_null("VFX_Hooks/VFX_SunStone_TriadSeal_Anchor")
	if vfx_ink_rift_storm == null:
		vfx_ink_rift_storm = get_node_or_null("VFX_Hooks/VFX_InkRift_IceStorm_Anchor")


func _ready() -> void:
	_sync_world_nodes()


func get_step_label() -> String:
	match current_step:
		Step.USE_BLOSSOM:
			return "Use the last Frost-Ember Blossom petal"
		Step.INSPECT_SUN_STONE:
			return "Inspect the Eternal Sun Stone with Xiao Huo nearby"
		Step.CROSS_INK_RIFT:
			return "Cross the opened Ink Rift behind the tower"
		Step.INSPECT_CREST:
			return "Inspect the Broken Iron Crest clue"
		Step.ENTER_SUNLESS_TEMPLE:
			return "Descend into the Sunless Temple ruins"
		_:
			return "Quest completed"


func use_frost_ember_blossom() -> bool:
	if current_step != Step.USE_BLOSSOM or blossom_used:
		return false
	blossom_used = true
	# Blossom calms acute Qi backlash only; FrostRecoil remains until healed/linked.
	frost_recoil = true
	current_step = Step.INSPECT_SUN_STONE
	_sync_world_nodes()
	step_changed.emit(current_step, get_step_label())
	return true


func inspect_sun_stone(xiao_huo_distance: float) -> bool:
	if current_step != Step.INSPECT_SUN_STONE:
		return false
	if xiao_huo_distance > XIAO_HUO_LINK_RANGE:
		return false
	reveal_triad_seal = true
	ink_rift_open = true
	current_step = Step.CROSS_INK_RIFT
	_sync_world_nodes()
	vfx_cue_requested.emit("VFX_SunStone_TriadSeal_Anchor", "MDP-VFX-ICE-001")
	vfx_cue_requested.emit("VFX_InkRift_IceStorm_Anchor", "MDP-VFX-ICE-001")
	triad_seal_revealed.emit()
	step_changed.emit(current_step, get_step_label())
	return true


func cross_ink_rift() -> bool:
	if current_step != Step.CROSS_INK_RIFT or not ink_rift_open:
		return false
	current_step = Step.INSPECT_CREST
	_sync_world_nodes()
	step_changed.emit(current_step, get_step_label())
	return true


func inspect_broken_iron_crest() -> bool:
	if current_step != Step.INSPECT_CREST:
		return false
	if not clues.has(CLUE_BROKEN_IRON_CREST):
		clues.append(CLUE_BROKEN_IRON_CREST)
	current_step = Step.ENTER_SUNLESS_TEMPLE
	_sync_world_nodes()
	clue_collected.emit(CLUE_BROKEN_IRON_CREST)
	step_changed.emit(current_step, get_step_label())
	return true


func confirm_enter_sunless_temple() -> bool:
	if current_step != Step.ENTER_SUNLESS_TEMPLE:
		return false
	entered_sunless_temple = true
	current_step = Step.COMPLETED
	_sync_world_nodes()
	transition_requested.emit(TARGET_ZONE_SUNLESS_TEMPLE)
	step_changed.emit(current_step, get_step_label())
	return true


func try_cast_sword_form(form_index: int, xiao_huo_linked: bool) -> Dictionary:
	var clamped_form := clampi(form_index, 1, 9)
	if frost_recoil and clamped_form >= 7 and not xiao_huo_linked:
		var fallback := 6
		frost_recoil_warning.emit(clamped_form, fallback)
		vfx_cue_requested.emit("VFX_FrostRecoil_Anchor", "MDP-VFX-ICE-001")
		return {
			"allowed": false,
			"executed_form": fallback,
			"reason": "frost_recoil_requires_xiao_huo",
		}
	return {
		"allowed": true,
		"executed_form": clamped_form,
		"reason": "ok",
	}


func export_state() -> Dictionary:
	return {
		"quest_id": QUEST_ID,
		"canon_status": "APPROVED-CH09",
		"current_step": current_step,
		"blossom_used": blossom_used,
		"frost_recoil": frost_recoil,
		"reveal_triad_seal": reveal_triad_seal,
		"ink_rift_open": ink_rift_open,
		"clues": clues.duplicate(),
		"entered_sunless_temple": entered_sunless_temple,
	}


func import_state(state: Dictionary) -> void:
	if str(state.get("quest_id", "")) != QUEST_ID:
		return
	current_step = clampi(int(state.get("current_step", Step.USE_BLOSSOM)), Step.USE_BLOSSOM, Step.COMPLETED)
	blossom_used = bool(state.get("blossom_used", false))
	frost_recoil = bool(state.get("frost_recoil", true))
	reveal_triad_seal = bool(state.get("reveal_triad_seal", false))
	ink_rift_open = bool(state.get("ink_rift_open", false))
	entered_sunless_temple = bool(state.get("entered_sunless_temple", false))
	clues.clear()
	var raw_clues: Variant = state.get("clues", [])
	if typeof(raw_clues) == TYPE_ARRAY:
		for item in raw_clues:
			var cid := str(item)
			if cid != "" and not clues.has(cid):
				clues.append(cid)
	_sync_world_nodes()


func save_quest_state(path: String = DEFAULT_QUEST_SAVE_PATH) -> bool:
	SaveManager.set_quest_state(QUEST_ID, export_state(), path)
	return FileAccess.file_exists(path)


func load_quest_state(path: String = DEFAULT_QUEST_SAVE_PATH) -> bool:
	var state := SaveManager.get_quest_state(QUEST_ID, path)
	if state.is_empty():
		return false
	import_state(state)
	return true


func _sync_world_nodes() -> void:
	_resolve_nodes()
	if ink_rift_portal != null:
		ink_rift_portal.visible = ink_rift_open
	if crest_pickup != null:
		crest_pickup.visible = ink_rift_open and not clues.has(CLUE_BROKEN_IRON_CREST)
	if stair_exit != null:
		stair_exit.visible = current_step >= Step.ENTER_SUNLESS_TEMPLE
	if vfx_frost_recoil != null:
		vfx_frost_recoil.visible = frost_recoil
		_set_anchor_bridge_active(vfx_frost_recoil, frost_recoil)
	if vfx_sun_stone_seal != null:
		vfx_sun_stone_seal.visible = reveal_triad_seal
		_set_anchor_bridge_active(vfx_sun_stone_seal, reveal_triad_seal)
	if vfx_ink_rift_storm != null:
		vfx_ink_rift_storm.visible = ink_rift_open
		_set_anchor_bridge_active(vfx_ink_rift_storm, ink_rift_open)


func _set_anchor_bridge_active(anchor: Node2D, active: bool) -> void:
	for child in anchor.get_children():
		if child.has_method("set_bridge_active"):
			child.call("set_bridge_active", active)
