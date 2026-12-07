extends SceneTree
## Capturas reproducibles de una partida de demostracion, no de una sesion de aula.
const SALIDA := "res://docs/evidencias_richard/"


func _initialize() -> void:
	call_deferred("capturar")


func foto(nombre: String) -> void:
	for i in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var imagen := root.get_texture().get_image()
	assert(imagen.save_png(SALIDA + nombre + ".png") == OK)
	print("CAPTURA: ", nombre)


func capturar() -> void:
	DirAccess.make_dir_recursive_absolute(SALIDA)
	debug_collisions_hint = true
	var arena := load("res://escenas/richard/Nivel_Richard_IA.tscn").instantiate() as Node3D
	var director := arena.get_node("Oleadas")
	director.inicio_automatico = false
	root.add_child(arena)
	current_scene = arena
	var jugador := arena.get_node("Jugador")
	jugador.set_physics_process(false)
	jugador.set_process_unhandled_input(false)
	jugador.position = Vector3(0, 0.77, 5.5)
	jugador.invulnerable = 1000.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for i in range(20):
		await physics_frame
	var camara := Camera3D.new()
	arena.add_child(camara)
	camara.position = Vector3(4.5, 3.1, 7)
	camara.look_at(Vector3(0, 1.9, 0))
	camara.current = true
	camara.fov = 48
	arena.get_node("Hud").visible = false
	arena.get_node("HudRichard").visible = false
	var tanque := load("res://escenas/richard/BotTanqueV2.tscn").instantiate() as Node3D
	tanque.position = Vector3(0, 0.77, 0)
	director.add_child(tanque)
	tanque.set_physics_process(false)
	tanque.murio.connect(director._on_enemigo_murio)
	var capa := CanvasLayer.new()
	arena.add_child(capa)
	var panel := Panel.new()
	panel.position = Vector2(24, 24)
	panel.size = Vector2(470, 520)
	capa.add_child(panel)
	var texto := Label.new()
	texto.position = Vector2(18, 18)
	texto.add_theme_font_size_override("font_size", 21)
	panel.add_child(texto)
	texto.text = "RICHARD / BOT TANQUE V2\nEvidencia de ejecucion en Godot 4.7.2\n\nArbol real de nodos:\n"
	for hijo in tanque.get_children():
		texto.text += "  %s (%s)\n" % [hijo.name, hijo.get_class()]
		if hijo.name == "Cabeza":
			texto.text += "    Forma (SphereShape3D)\n"
	var capsula := tanque.get_node("Colision").shape as CapsuleShape3D
	texto.text += "\nTorso: radio %.2f / altura %.3f\nCapa 2 / mascara 3\nCabeza: capa 2 / mascara 0\n\nmurio -> Director: %s\nlink_reached -> IA: %s\n\nColisiones visibles activadas" % [capsula.radius, capsula.height,
		str(tanque.murio.is_connected(director._on_enemigo_murio)), str(tanque.agente.link_reached.is_connected(tanque._on_enlace))]
	await foto("01_tanque_colisiones_senales")
	tanque.queue_free()
	capa.queue_free()
	await process_frame
	camara.position = Vector3(8, 6, 10)
	camara.look_at(Vector3(0, 1.1, 0))
	camara.fov = 65
	arena.get_node("HudRichard").visible = true
	director.oleada_actual = 5
	director._siguiente_oleada()
	var jefe := director.get_child(0)
	jefe.position = Vector3(0, 0.77, 0)
	jefe.set_physics_process(false)
	jefe.recibir_dano(610)
	jugador.position = Vector3(0, 0.77, 3)
	for i in range(4):
		await physics_frame
	jefe.objetivo = jugador
	jefe._atacar()
	await foto("02_jefe_fase3_pulso")
	jefe.queue_free()
	camara.queue_free()
	await process_frame
	jugador.get_node("Cabeza/Camara").current = true
	jugador.get_node("Cabeza/Camara").fov = 85
	jugador.rotation.y = 0
	jugador.get_node("Cabeza").rotation.x = 0
	arena.get_node("Hud").visible = true
	arena.get_node("HudRichard").jefe_barra.visible = false
	arena.get_node("HudRichard").jefe_texto.text = "DEMOSTRACION DE MEJORAS / CREDITOS DE PRUEBA"
	var mejoras := jugador.get_node("Cabeza/Camara/Arsenal/MejorasArsenal")
	root.get_node("Creditos").sumar(200)
	mejoras.arsenal._seleccionar(3)
	mejoras.comprar_mejora()
	mejoras.activar_sobrecarga()
	await foto("03_armas_creditos")
	quit()
