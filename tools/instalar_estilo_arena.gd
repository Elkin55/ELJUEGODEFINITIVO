extends SceneTree
## Instala el componente visual con la API de escenas de Godot.
const RUTA_ESTILO := "res://escenas/ambiente/EstiloArena.tscn"


func _initialize() -> void:
	var estilo := Node.new()
	estilo.name = "EstiloArena"
	estilo.set_script(load("res://scripts/ambiente/estilo_arena.gd"))
	DirAccess.make_dir_recursive_absolute("res://escenas/ambiente")
	_guardar(estilo, RUTA_ESTILO)
	estilo.free()
	for ruta in ["res://escenas/Nivel_Arena.tscn", "res://escenas/richard/Nivel_Richard_IA.tscn"]:
		var nivel := load(ruta).instantiate() as Node3D
		if not nivel.has_node("EstiloArena"):
			var componente: Node = load(RUTA_ESTILO).instantiate()
			nivel.add_child(componente)
			componente.owner = nivel
		_guardar(nivel, ruta)
		if ruta == "res://escenas/Nivel_Arena.tscn":
			# Mantener la identidad de la escena oficial al volver a empaquetarla.
			assert(ResourceSaver.set_uid(ruta, ResourceUID.text_to_id("uid://c6qr54ep1v3nn")) == OK)
		nivel.free()
	print("Estilo industrial instalado en ambas arenas")
	quit()


func _guardar(nodo: Node, ruta: String) -> void:
	var escena := PackedScene.new()
	assert(escena.pack(nodo) == OK)
	assert(ResourceSaver.save(escena, ruta) == OK)
