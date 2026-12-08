extends SceneTree
## Evidencia reproducible de una demostración controlada en el motor real.
const SALIDA := "res://docs/evidencias_phishing/"


func _initialize() -> void:
	call_deferred("capturar")


func foto(nombre: String) -> void:
	for i in range(6):
		await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(SALIDA + nombre + ".png") == OK)
	print("CAPTURA: ", nombre)


func capturar() -> void:
	DirAccess.make_dir_recursive_absolute(SALIDA)
	var arena := load("res://escenas/Nivel_Arena.tscn").instantiate() as Node3D
	var director := arena.get_node("Oleadas")
	director.inicio_automatico = false
	director.pausa_entre_oleadas = 60.0
	root.add_child(arena)
	current_scene = arena
	var jugador := arena.get_node("Jugador")
	jugador.set_physics_process(false)
	jugador.set_process_unhandled_input(false)
	jugador.position = Vector3(0, 0.8, 2.0)
	var camara := jugador.get_node("Cabeza/Camara") as Camera3D
	camara.fov = 80
	var arsenal := jugador.get_node("Cabeza/Camara/Arsenal")
	arsenal._seleccionar(5)
	director.oleada_actual = 2
	director._siguiente_oleada()
	var jefe := get_first_node_in_group("encuentro_phishing")
	jefe.casos.assign([0, 1, 2, 3])
	jefe._nuevos_mensajes()
	camara.look_at(Vector3(0, 3.5, -7))
	for i in range(60):
		await process_frame
	await foto("01_copias_flotantes")
	var copia: Area3D = jefe.copias[jefe.indice_malicioso]
	camara.look_at(copia.global_position)
	Input.action_press("atacar_fuerte")
	await foto("02_inspeccion_enlace")
	arsenal._disparo_hitscan(arsenal.armas[5], 0, 1, 0)
	Input.action_release("atacar_fuerte")
	camara.look_at(Vector3(0, 3.8, -7))
	await foto("03_acierto_y_mezcla")
	for i in range(3):
		while jefe.mezclando:
			await process_frame
		camara.look_at(jefe.copias[jefe.indice_malicioso].global_position)
		await physics_frame
		arsenal._disparo_hitscan(arsenal.armas[5], 0, 1, 0)
	await foto("04_amenaza_neutralizada")
	arena.queue_free()
	await process_frame
	quit()
