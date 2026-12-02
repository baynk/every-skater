extends Resource
## Layers of a texture array or slices of a 3D texture, kept as images (the headless builder cannot save array textures).

@export var layers: Array[Image] = []


func array() -> Texture2DArray:
	var t := Texture2DArray.new()
	t.create_from_images(layers)
	return t


func volume(format: Image.Format) -> ImageTexture3D:
	var t := ImageTexture3D.new()
	t.create(format, layers[0].get_width(), layers[0].get_height(), layers.size(), false, layers)
	return t
