extends Node3D
## Entrada rápida con F6; reutiliza el nivel oficial y sus colisiones.
func _ready() -> void:
	var arena := load("res://escenas/Nivel_Arena.tscn").instantiate() as Node3D
	arena.get_node("Oleadas").oleada_actual = 2
	add_child(arena)
