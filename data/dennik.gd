extends Node

signal entries_changed

var entries = []


func add_entry(text: String, timestamp: int = -1) -> Dictionary:
	var clean_text = text.strip_edges()
	if clean_text == "":
		return {}
	var entry_timestamp = Datum.get_timestamp() if timestamp < 0 else timestamp
	var entry = {
		"timestamp": entry_timestamp,
		"date": format_date(entry_timestamp),
		"text": clean_text
	}
	entries.append(entry)
	entries_changed.emit()
	print("dennik: ", entry["date"], " - ", clean_text)
	return entry


func get_entries() -> Array:
	return entries.duplicate(true)


func get_plain_text() -> String:
	if entries.is_empty():
		return "Denník je zatiaľ prázdny."
	var lines = []
	for entry in entries:
		lines.append(str(entry.get("date", "")) + " - " + str(entry.get("text", "")))
	return "\n".join(lines)


func clear_entries():
	entries.clear()
	entries_changed.emit()


func format_date(timestamp: int) -> String:
	var d = Time.get_datetime_dict_from_unix_time(timestamp)
	return "%02d.%02d.%04d" % [int(d["day"]), int(d["month"]), int(d["year"])]
