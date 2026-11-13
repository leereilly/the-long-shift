@tool
extends EditorPlugin

class VersionExport extends EditorExportPlugin:
	func _get_name() -> String:
		return "BuildVersion"

	func _export_begin(_features: PackedStringArray, _is_debug: bool,
		_path: String, _flags: int) -> void:
		var version := preload("res://scripts/build_version.gd")
		add_file(version.EMBEDDED_PATH, version.revision().to_utf8_buffer(), false)

var version_export := VersionExport.new()

func _enter_tree() -> void:
	add_export_plugin(version_export)

func _exit_tree() -> void:
	remove_export_plugin(version_export)
