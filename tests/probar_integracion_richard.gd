extends SceneTree
## Recorre el director real: las bajas simuladas esperan a que nazcan los bots.
## Verifica la arena importada, HUD, camara, rutas y senales, no solo cifras.
var fallos := 0
var completado := false
var rondas: Array[int] = []
var capturadas: Array[int] = []


func _initialize() -> void:
	call_deferred("probar")


func comprobar(condicion: bool, descripcion: String) -> void:
	print(("OK: " if condicion else "FALLO: ") + descripcion)
	if not condicion:
		fallos += 1


func probar() -> void:
	var arena := load("res://escenas/richard/Nivel_Richard_IA.tscn").instantiate() as Node3D
	var director := arena.get_node("Oleadas")
	director.inicio_automatico = false
	director.phishing_habilitado = false # El encuentro educativo tiene su propia prueba integral.
	director.retardo_entre_apariciones = 0.03
	director.pausa_entre_oleadas = 0.05
	root.add_child(arena)
	current_scene = arena
	var jugador := arena.get_node("Jugador")
	jugador.set_physics_process(false)
	jugador.set_process_unhandled_input(false)
	jugador.position = Vector3(0, 1.1, 0)
	jugador.invulnerable = 1000.0
	for i in range(12):
		await physics_frame
	var camara := jugador.get_node("Cabeza/Camara") as Camera3D
	comprobar(camara.current, "Camera3D FPS activa en el nivel de prueba")
	comprobar(arena.get_node("NavegacionPruebas").lista, "arena real tiene NavMesh de prueba")
	var mapa := arena.get_world_3d().get_navigation_map()
	for punto in director.puntos_aparicion:
		var ruta := NavigationServer3D.map_get_path(mapa, punto, jugador.position, true)
		comprobar(not ruta.is_empty() and ruta[-1].distance_to(jugador.position) < 2.0,
			"puerta %s conectada al centro de la arena" % punto)
	var mejoras := jugador.get_node("Cabeza/Camara/Arsenal/MejorasArsenal")
	comprobar(mejoras != null, "economia vinculada al Arsenal real")
	for tipo in ["Killer", "Tanque"]:
		var bot := load("res://escenas/richard/Bot%sV2.tscn" % tipo).instantiate() as Node3D
		bot.position = director.puntos_aparicion[0]
		arena.add_child(bot)
		var llego := false
		for i in range(1200):
			await physics_frame
			if bot.position.distance_to(jugador.position) < 3.4:
				llego = true
				break
		print("[recorrido real] ", tipo, " posicion final ", bot.position)
		comprobar(llego and bot.position.y > 0.5, tipo + ": recorre puerta, salta plataforma y alcanza al jugador con fisica")
		bot.queue_free()
		await physics_frame
	director.oleada_empezo.connect(func(numero: int): rondas.append(numero))
	director.combate_terminado.connect(func(): completado = true)
	director._siguiente_oleada()
	var jefe_visto := false
	for frame in range(900):
		await physics_frame
		for enemigo in director.get_children():
			if enemigo.get("muerto") == true:
				continue
			if enemigo.has_signal("fase_cambiada"):
				jefe_visto = true
				comprobar(arena.get_node("HudRichard").jefe_barra.visible, "HUD muestra barra del jefe al aparecer")
				enemigo.recibir_dano(310)
				comprobar(arena.get_node("HudRichard").fase == 2, "senal de fase actualiza HUD")
			enemigo.recibir_dano(10000)
		if completado:
			break
	comprobar(rondas == [1, 2, 3, 4, 5], "director ejecuta cinco oleadas completas sin saltarse ni duplicar rondas")
	comprobar(jefe_visto and completado and director.vivos == 0, "jefe y fin de combate conectados en arena real")
	print("RESULTADO INTEGRACION: %d fallos" % fallos)
	arena.queue_free()
	await process_frame
	quit(1 if fallos else 0)
