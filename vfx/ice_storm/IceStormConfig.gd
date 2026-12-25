class_name IceStormConfig
extends Resource

## Configuration resource for MDP-VFX-ICE-001 (Divine Frost Spear Storm).
## Shared across Gate 1 core asset and future Gate 2 timeline orchestration.

@export_group("Skill Parameters")
@export var skill_id: String = "MDP-VFX-ICE-001"
@export var storm_radius: float = 3.5
@export var spear_count: int = 12
@export var duration: float = 4.2
@export var damage: float = 45.0

@export_group("Visual Bounds")
@export var outer_circle_size: Vector2 = Vector2(8.0, 8.0)
@export var inner_circle_size: Vector2 = Vector2(6.0, 6.0)
@export var outer_ground_offset_y: float = 0.05
@export var inner_ground_offset_y: float = 0.06

@export_group("Crystal Spear Geometry")
@export var spear_pivot_y: float = 0.0
@export var spear_height: float = 2.65
@export var side_shard_tilt_deg: float = 22.0

@export_group("Performance Budget (Apple M1)")
@export var target_fps: int = 60
@export var target_resolution: Vector2i = Vector2i(1280, 720)
@export var max_particle_budget: int = 150
