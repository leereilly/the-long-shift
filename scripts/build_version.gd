@tool
extends RefCounted

const EMBEDDED_PATH := "res://build_version.txt"

static func revision() -> String:
	if FileAccess.file_exists(EMBEDDED_PATH):
		return FileAccess.get_file_as_string(EMBEDDED_PATH).strip_edges()
	if OS.has_feature("editor"):
		var output: Array = []
		if OS.execute("git", ["-C", ProjectSettings.globalize_path("res://"),
			"rev-parse", "--short", "HEAD"], output, false) == 0:
			return str(output[0]).strip_edges()
	return "unknown"
