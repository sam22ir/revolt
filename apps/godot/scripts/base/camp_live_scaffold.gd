class_name CampLiveScaffold
extends RefCounted
## The scaffold round a building being upgraded (docs/camp-3d-plan.md, phase 2b): poles at the corners of its box and three
## plank decks, built from boxes so it costs no asset. Dev-free and nameless: nothing here is user-facing text.

const POLE := 0.35
const PLANK_H := 0.22
const PLANK_STEP := 4.0
const OUTSET := 1.2
const WOOD := Color("8a6a45")

## A scaffold node that wraps `box` (world metres), its poles reaching the top of the box and planks every PLANK_STEP metres.
static func build(box: AABB) -> Node3D:
	var root := Node3D.new()
	root.name = "scaffold"
	var mat := StandardMaterial3D.new()
	mat.albedo_color = WOOD
	mat.roughness = 1.0
	var lo := box.position - Vector3(OUTSET, 0.0, OUTSET)
	var hi := box.end + Vector3(OUTSET, 0.0, OUTSET)
	var height := hi.y - lo.y
	for x in [lo.x, hi.x]:
		for z in [lo.z, hi.z]:
			root.add_child(_piece(Vector3(POLE, height, POLE), Vector3(x, lo.y + height * 0.5, z), mat))
	var levels := int(floor(height / PLANK_STEP))
	for i in range(1, levels + 1):
		var y := lo.y + PLANK_STEP * float(i)
		root.add_child(_piece(Vector3(hi.x - lo.x, PLANK_H, POLE), Vector3((lo.x + hi.x) * 0.5, y, lo.z), mat))
		root.add_child(_piece(Vector3(hi.x - lo.x, PLANK_H, POLE), Vector3((lo.x + hi.x) * 0.5, y, hi.z), mat))
		root.add_child(_piece(Vector3(POLE, PLANK_H, hi.z - lo.z), Vector3(lo.x, y, (lo.z + hi.z) * 0.5), mat))
		root.add_child(_piece(Vector3(POLE, PLANK_H, hi.z - lo.z), Vector3(hi.x, y, (lo.z + hi.z) * 0.5), mat))
	return root

static func _piece(size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = mat
	part.position = at
	return part
