extends SceneTree

## Generates true flat-shaded faceted crystal ArrayMesh resources (.tres)
## with unshared vertices, hard outward face normals, and strict Y = 0.0 base pivot.

func _add_flat_tri(st: SurfaceTool, v0: Vector3, v1: Vector3, v2: Vector3, outward_hint: Vector3) -> void:
	# Compute outward face normal. Godot 4 uses clockwise front-face winding:
	# (v2 - v0).cross(v1 - v0) points outward for CW triangles viewed from outside.
	var n := (v2 - v0).cross(v1 - v0).normalized()
	if n.dot(outward_hint) < 0.0:
		var tmp := v1
		v1 = v2
		v2 = tmp
		n = (v2 - v0).cross(v1 - v0).normalized()

	var uv0 := Vector2(0.0, 0.0)
	var uv1 := Vector2(1.0, 0.0)
	var uv2 := Vector2(0.5, 1.0)

	st.set_normal(n)
	st.set_uv(uv0)
	st.add_vertex(v0)

	st.set_normal(n)
	st.set_uv(uv1)
	st.add_vertex(v1)

	st.set_normal(n)
	st.set_uv(uv2)
	st.add_vertex(v2)


func _build_crystal_mesh(
	sides: int,
	rings: Array,
	tip_pos: Vector3,
	asymmetry_factors: Array
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# rings: array of Vector2(y_height, base_radius)
	var ring_verts: Array = []
	for r_idx in rings.size():
		var ry: float = rings[r_idx].x
		var rad: float = rings[r_idx].y
		var twist: float = (PI / float(sides)) * 0.14 if r_idx == 2 else 0.0
		var verts: Array[Vector3] = []
		for i in sides:
			var ang := (float(i) / float(sides)) * TAU + twist
			var asym: float = asymmetry_factors[i % asymmetry_factors.size()]
			var rr := rad * asym
			verts.append(Vector3(cos(ang) * rr, ry, sin(ang) * rr))
		ring_verts.append(verts)

	# Bottom cap (outward normal points straight down -Y)
	var base_ring: Array = ring_verts[0]
	var base_center := Vector3(0.0, rings[0].x, 0.0)
	for i in sides:
		var next_i := (i + 1) % sides
		_add_flat_tri(st, base_center, base_ring[i], base_ring[next_i], Vector3.DOWN)

	# Side rings (each quad split into 2 hard-edged flat triangles)
	for r_idx in range(ring_verts.size() - 1):
		var lower: Array = ring_verts[r_idx]
		var upper: Array = ring_verts[r_idx + 1]
		for i in sides:
			var next_i := (i + 1) % sides
			var a: Vector3 = lower[i]
			var b: Vector3 = lower[next_i]
			var c: Vector3 = upper[next_i]
			var d: Vector3 = upper[i]

			var mid1 := (a + b + c) / 3.0
			var out1 := Vector3(mid1.x, 0.0, mid1.z).normalized()
			_add_flat_tri(st, a, b, c, out1)

			var mid2 := (a + c + d) / 3.0
			var out2 := Vector3(mid2.x, 0.0, mid2.z).normalized()
			_add_flat_tri(st, a, c, d, out2)

	# Crown facets leading to the sharp crystal tip
	var top_ring: Array = ring_verts[ring_verts.size() - 1]
	for i in sides:
		var next_i := (i + 1) % sides
		var a: Vector3 = top_ring[i]
		var b: Vector3 = top_ring[next_i]
		var mid := (a + b + tip_pos) / 3.0
		var out_dir := Vector3(mid.x, 0.35, mid.z).normalized()
		_add_flat_tri(st, a, b, tip_pos, out_dir)

	return st.commit()


func _init() -> void:
	# Main heroic hexagonal frost spear (height = 2.65, base pivot strictly Y = 0.0)
	var main_rings := [
		Vector2(0.00, 0.24),
		Vector2(0.45, 0.36),
		Vector2(1.45, 0.29),
		Vector2(2.05, 0.19),
	]
	var main_asym := [1.08, 0.90, 1.05, 0.92, 1.10, 0.94]
	var main_mesh := _build_crystal_mesh(6, main_rings, Vector3(0.02, 2.65, -0.01), main_asym)
	var err_main := ResourceSaver.save(main_mesh, "res://vfx/ice_storm/meshes/ice_spear_main.tres")
	if err_main != OK:
		push_error("Failed to save ice_spear_main.tres: %d" % err_main)
		quit(1)

	# Secondary base crystal shard (height = 1.15, base pivot strictly Y = 0.0)
	var shard_rings := [
		Vector2(0.00, 0.12),
		Vector2(0.28, 0.19),
		Vector2(0.76, 0.13),
	]
	var shard_asym := [1.06, 0.92, 1.04, 0.90, 1.08, 0.95]
	var shard_mesh := _build_crystal_mesh(6, shard_rings, Vector3(0.0, 1.15, 0.0), shard_asym)
	var err_shard := ResourceSaver.save(shard_mesh, "res://vfx/ice_storm/meshes/ice_crystal_shard.tres")
	if err_shard != OK:
		push_error("Failed to save ice_crystal_shard.tres: %d" % err_shard)
		quit(1)

	print("MESH GENERATION OK: main_faces=%d shard_faces=%d" % [
		main_mesh.surface_get_array_len(0) / 3,
		shard_mesh.surface_get_array_len(0) / 3
	])
	quit(0)
