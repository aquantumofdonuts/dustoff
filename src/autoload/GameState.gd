extends Node

var input_locked := false
var _textures: Dictionary[String, Texture2D] = {}
var _bounds: Dictionary[Texture2D, Rect2i] = {}

func modern_tex(path: String) -> Texture2D:
	if not _textures.has(path):
		_textures[path] = load("res://assets/graphics/modern/" + path)
	return _textures[path]

func used_rect(texture: Texture2D) -> Rect2i:
	if not _bounds.has(texture):
		_bounds[texture] = texture.get_image().get_used_rect()
	return _bounds[texture]
