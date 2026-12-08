extends RefCounted
## Jedna roślina do pielęgnacji: gatunek + liczba wykonanych cięć.

enum Result { PERFECT, UNDER, OVER }

var species: Dictionary
var cuts := 0
## Pierwsza / ostatnia roślina na danym balkonie (do bonusu za idealny balkon).
var first_on_balcony := true
var last_on_balcony := true


func _init(p_species: Dictionary = {}) -> void:
	species = p_species


func required_cuts() -> int:
	return int(species.get("cuts", 0))


func cut() -> void:
	cuts += 1


func is_perfect_now() -> bool:
	return cuts == required_cuts()


func is_damaged() -> bool:
	return cuts > required_cuts()


func evaluate() -> Result:
	var req := required_cuts()
	if cuts == req:
		return Result.PERFECT
	if cuts < req:
		return Result.UNDER
	return Result.OVER
