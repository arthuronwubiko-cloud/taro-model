class_name ReleaseDiagnostics
extends Node

signal diagnostic_recorded(category: String, message: String)

const LOG_PATH := "user://taros_diagnostics.log"

var enabled: bool = false
var build_channel: String = "development"
var build_version: String = "0.9.0"

func configure(is_enabled: bool, channel: String = "development", version: String = "0.9.0") -> void:
	enabled = is_enabled
	build_channel = channel
	build_version = version

func record(category: String, message: String) -> void:
	if not enabled:
		return
	var entry := {
		"timestamp": Time.get_datetime_string_from_system(true),
		"build": build_version,
		"channel": build_channel,
		"os": OS.get_name(),
		"category": category.strip_edges().left(32),
		"message": message.strip_edges().left(500)
	}
	diagnostic_recorded.emit(String(entry["category"]), String(entry["message"]))
	var file := FileAccess.open(LOG_PATH, FileAccess.READ_WRITE) if FileAccess.file_exists(LOG_PATH) else FileAccess.open(LOG_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.seek_end()
	file.store_line(JSON.stringify(entry))
	file.close()

func clear_log() -> bool:
	if not FileAccess.file_exists(LOG_PATH):
		return true
	return DirAccess.remove_absolute(LOG_PATH) == OK
