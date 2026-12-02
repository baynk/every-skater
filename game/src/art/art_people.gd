extends Resource
## Other people as tools/art/gd/build.gd made them: a mesh each, its colours and bumps, and the one picture their bones' matrices are rows of.

@export var meshes: Array[ArrayMesh] = []
@export var colours: Array[Image] = []
@export var bumps: Array[Image] = []
@export var bones: Image
@export var info: Array = []
@export var fps := 15.0
