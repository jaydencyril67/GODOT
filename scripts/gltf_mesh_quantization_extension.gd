@tool
extends GLTFDocumentExtension
## Declares KHR_mesh_quantization support to Godot's glTF importer.
## Godot already understands normalized integer vertex accessors; this extension
## advertises the required specification extension so those accessors can load.

func _get_supported_extensions() -> PackedStringArray:
	return PackedStringArray(["KHR_mesh_quantization"])
