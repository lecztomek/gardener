extends RefCounted
## Wczytywanie plików JSON z katalogu data/.


static func load_dict(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Nie można otworzyć %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Niepoprawny JSON w %s" % path)
		return {}
	return parsed


## Zwraca słownik id -> definicja gatunku.
static func load_species(path: String = "res://data/plants.json") -> Dictionary:
	var out := {}
	for p in load_dict(path).get("plants", []):
		out[p["id"]] = p
	return out
