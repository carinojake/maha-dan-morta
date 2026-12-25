extends Node2D
## Reusable M1-friendly 3D-to-2D SubViewport bridge for MDP-VFX-ICE-001 assets.
## Uses own_world_3d + transparent_bg and disables SubViewport updates while inactive.

@export_file("*.tscn") var vfx_scene_path: String = ""
@export var viewport_size: Vector2i = Vector2i(384, 384)
@export var camera_offset: Vector3 = Vector3(0.0, 5.5, 8.0)
@export var camera_look_at: Vector3 = Vector3(0.0, 0.8, 0.0)
@export var start_active: bool = false

var viewport: SubViewport
var sprite: Sprite2D
var camera: Camera3D
var key_light: DirectionalLight3D
var vfx_root: Node3D
var _loaded_vfx: Node3D
var _initialized: bool = false


func _ready() -> void:
	ensure_initialized()
	set_bridge_active(start_active or visible)


func ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true

	viewport = SubViewport.new()
	viewport.name = "VfxSubViewport"
	viewport.size = viewport_size
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)

	var rig := Node3D.new()
	rig.name = "VfxRig3D"
	viewport.add_child(rig)

	camera = Camera3D.new()
	camera.name = "BridgeCamera3D"
	camera.fov = 40.0
	rig.add_child(camera)
	camera.look_at_from_position(camera_offset, camera_look_at, Vector3.UP)

	key_light = DirectionalLight3D.new()
	key_light.name = "FrostKeyLight3D"
	key_light.light_color = Color(0.75, 0.90, 1.0)
	key_light.light_energy = 1.4
	rig.add_child(key_light)
	key_light.rotation_degrees = Vector3(-42.0, 28.0, 0.0)

	vfx_root = Node3D.new()
	vfx_root.name = "VfxRoot3D"
	rig.add_child(vfx_root)

	sprite = Sprite2D.new()
	sprite.name = "VfxOutputSprite"
	sprite.texture = viewport.get_texture()
	add_child(sprite)

	if vfx_scene_path != "":
		load_vfx_scene(vfx_scene_path)


func load_vfx_scene(path: String) -> bool:
	ensure_initialized()
	if _loaded_vfx != null:
		_loaded_vfx.queue_free()
		_loaded_vfx = null
	if path == "" or not ResourceLoader.exists(path):
		return false
	var packed := load(path) as PackedScene
	if packed == null:
		return false
	var inst := packed.instantiate()
	if inst is Node3D:
		_loaded_vfx = inst as Node3D
		vfx_root.add_child(_loaded_vfx)
		vfx_scene_path = path
		return true
	inst.queue_free()
	return false


func set_bridge_active(active: bool) -> void:
	ensure_initialized()
	visible = active
	if viewport != null:
		viewport.render_target_update_mode = (
			SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
		)


func get_loaded_vfx_node() -> Node3D:
	return _loaded_vfx


func is_bridge_ready() -> bool:
	return _initialized and viewport != null and sprite != null and _loaded_vfx != null
