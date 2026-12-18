extends GutTest
## Tests for MeshBounds: bounding box of all meshes below a node, in that node's space.


func _box(size: Vector3, at: Vector3) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	return instance


func test_empty_node_has_empty_bounds() -> void:
	var root := Node3D.new()
	assert_eq(MeshBounds.of(root), AABB())
	root.free()


func test_merges_meshes_and_applies_child_transforms() -> void:
	var root := Node3D.new()
	var scaled := Node3D.new()
	scaled.scale = Vector3.ONE * 2.0
	root.add_child(scaled)
	scaled.add_child(_box(Vector3.ONE, Vector3(0, 0.5, 0)))  # y 0..1, doubled -> 0..2
	root.add_child(_box(Vector3.ONE, Vector3(3, 0, 0)))  # x 2.5..3.5
	var bounds := MeshBounds.of(root)
	assert_almost_eq(bounds.position.x, -1.0, 0.001)
	assert_almost_eq(bounds.end.x, 3.5, 0.001)
	assert_almost_eq(bounds.end.y, 2.0, 0.001)
	root.free()


func test_ignores_root_transform() -> void:
	var root := Node3D.new()
	root.position = Vector3(10, 10, 10)
	root.add_child(_box(Vector3.ONE, Vector3.ZERO))
	assert_almost_eq(MeshBounds.of(root).get_center().x, 0.0, 0.001)
	root.free()
