class_name Edition
extends RefCounted
## What changes between the versions of the app that share this code: name, units, first campaign, credits.
## It all lives in data/app.json.

static var _facts: Dictionary = {}


static func text(key: String) -> String:
	return str(_read().get(key, ""))


static func list(key: String) -> Array:
	return _read().get(key, [])


## The campaign that is open the first time. Its marks have no prefix.
static func get_first() -> String:
	return text("first_campaign")


## "30 pies" or "9 m": characters keep their speed in feet.
static func describe_distance(feet: int) -> String:
	if _read().get("is_metric", false):
		return ("%s m" % str(snappedf(feet * 0.3, 0.1)).trim_suffix(".0")).replace(".", ",")
	return "%d pies" % feet


static func _read() -> Dictionary:
	if _facts.is_empty():
		_facts = JSON.parse_string(FileAccess.get_file_as_string("res://data/app.json"))
	return _facts
