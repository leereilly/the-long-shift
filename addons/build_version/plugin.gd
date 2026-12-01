@tool
extends EditorPlugin

class VersionExport extends EditorExportPlugin:
	const HTML_MARKER := "__SHIFT_BUILD_REVISION__"
	var _html_path := ""
	var _revision := ""

	func _get_name() -> String:
		return "BuildVersion"

	func _export_begin(_features: PackedStringArray, _is_debug: bool,
		_path: String, _flags: int) -> void:
		var version := preload("res://scripts/build_version.gd")
		_revision = version.revision()
		_html_path = _path if _path.get_extension().to_lower() == "html" else ""
		add_file(version.EMBEDDED_PATH, _revision.to_utf8_buffer(), false)

	func _export_end() -> void:
		if _html_path.is_empty():
			return
		var html := FileAccess.get_file_as_string(_html_path)
		if not html.contains(HTML_MARKER):
			push_error("Web export is missing the build revision marker: " + _html_path)
			return
		var file := FileAccess.open(_html_path, FileAccess.WRITE)
		if file == null:
			push_error("Cannot write the build revision into: " + _html_path)
			return
		file.store_string(html.replace(HTML_MARKER, _revision.xml_escape(true)))

var version_export := VersionExport.new()

func _enter_tree() -> void:
	add_export_plugin(version_export)

func _exit_tree() -> void:
	remove_export_plugin(version_export)
