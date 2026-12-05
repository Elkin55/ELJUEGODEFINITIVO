extends Node3D

## Escena de prueba manual: arena sin oleadas con un Tanque al frente.
func _ready() -> void:
	var arena := (load("res://escenas/Nivel_Arena.tscn") as PackedScene).instantiate()
	add_child(arena)
	arena.get_node("Oleadas").queue_free()
	var jugador := arena.get_node("Jugador")
	jugador.global_position = Vector3(0, 1.0, 0)
	var tanque := (load("res://escenas/Enemigo_Tanque.tscn") as PackedScene).instantiate()
	arena.add_child(tanque)
	tanque.global_position = Vector3(0, 1.0, -7.0)
