extends SceneTree
## Evidencia visual del mapa desde la camara FPS y desde una vista general.
const SALIDA := "res://docs/evidencias_richard/"


func _initialize() -> void:
	call_deferred("capturar")


func foto(nombre: String) -> void:
	for i in range(12):
		await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(SALIDA + nombre + ".png") == OK)
	print("CAPTURA: ", nombre)


func capturar() -> void:
	var arena := load("res://escenas/richard/Nivel_Richard_IA.tscn").instantiate() as Node3D
	arena.get_node("Oleadas").inicio_automatico = false
	root.add_child(arena)
	current_scene = arena
	var jugador := arena.get_node("Jugador")
	jugador.set_physics_process(false)
	jugador.set_process_unhandled_input(false)
	jugador.position = Vector3(0, 0.77, 3)
	jugador.get_node("Cabeza/Camara").fov = 85
	jugador.get_node("Cabeza/Camara/Arsenal")._seleccionar(3)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await create_timer(3.5).timeout
	await foto("07_arena_colores_naturales_fps")
	arena.get_node("Hud").visible = false
	arena.get_node("HudRichard").visible = false
	jugador.visible = false
	var camara := Camera3D.new()
	arena.add_child(camara)
	camara.position = Vector3(10, 10, 12)
	camara.look_at(Vector3(0, 0.8, -2))
	camara.fov = 75
	camara.current = true
	await foto("08_arena_colores_naturales_general")
	quit()
