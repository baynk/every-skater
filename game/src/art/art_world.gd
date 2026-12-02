extends Resource
## All static world meshes made by tools/art/gd/build.gd: one ArrayMesh per zone chunk, surfaces named "slot" or "slot~thin".

@export var meshes: Array[ArrayMesh] = []
@export var names := PackedStringArray()
@export var zones := PackedStringArray()
@export var source_hash := ""
