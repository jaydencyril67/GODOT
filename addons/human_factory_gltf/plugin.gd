@tool
extends EditorPlugin

var _quantization_extension: GLTFDocumentExtension


func _enter_tree() -> void:
	_quantization_extension = preload("res://scripts/gltf_mesh_quantization_extension.gd").new()
	GLTFDocument.register_gltf_document_extension(_quantization_extension, true)


func _exit_tree() -> void:
	if is_instance_valid(_quantization_extension):
		GLTFDocument.unregister_gltf_document_extension(_quantization_extension)
		_quantization_extension = null
