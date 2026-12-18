class_name MeshBounds
extends RefCounted
## Bounding box helpers for imported models (sizes differ a lot between packs).


## Merged AABB of every VisualInstance3D below [param root], expressed in [param root]'s own
## space (the root's transform is ignored). Works outside the scene tree. Empty AABB if none.
static func of(root: Node3D) -> AABB:
	var result := {"bounds": AABB(), "found": false}
	for child in root.get_children():
		_collect(child, Transform3D.IDENTITY, result)
	return result.bounds


static func _collect(node: Node, parent_xform: Transform3D, result: Dictionary) -> void:
	var xform := parent_xform
	if node is Node3D:
		xform = parent_xform * (node as Node3D).transform
	if node is VisualInstance3D:
		var box: AABB = xform * (node as VisualInstance3D).get_aabb()
		result.bounds = box if not result.found else (result.bounds as AABB).merge(box)
		result.found = true
	for child in node.get_children():
		_collect(child, xform, result)
