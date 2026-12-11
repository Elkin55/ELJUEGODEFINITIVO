extends Node

var fallos := 0
var pruebas := 0

func _ready() -> void:
	probar.call_deferred()

func comprobar(valor: bool, mensaje: String) -> void:
	pruebas += 1
	if not valor:
		fallos += 1
	print(("OK: " if valor else "FALLO: ") + mensaje)

func probar() -> void:
	var sala: Node = load("res://escenas/Nivel_Sala.tscn").instantiate()
	get_tree().root.add_child(sala)
	get_tree().current_scene = sala
	var mapa_original: RID = sala.get_world_3d().get_navigation_map()
	var celda_original := NavigationServer3D.map_get_cell_size(mapa_original)
	var altura_original := NavigationServer3D.map_get_cell_height(mapa_original)
	var gestor: Node = sala.get_node("GestorPaquetes")
	gestor.set_process(false)
	var jugador: Node = sala.get_node("Jugador")
	jugador.set_physics_process(false)
	jugador.invulnerable = 100000.0
	for i in range(240):
		await get_tree().physics_frame
		if is_instance_valid(gestor._navegacion) and gestor._navegacion.lista:
			break
	var nav: Node = gestor._navegacion
	comprobar(nav.lista, "la sala genera navegacion con sus colisiones reales")
	if not nav.lista:
		get_tree().quit(1)
		return
	jugador.position = Vector3(0, 0.05, 3.0)
	gestor._desplegar_enemigo_alerta()
	gestor._desplegar_enemigo_alerta()
	var bots := get_tree().get_nodes_in_group("enemigos")
	print("APARICIONES: ", bots.map(func(b): return b.global_position))
	comprobar(bots.size() == 2, "aparecen dos bots en lugares libres")
	if bots.size() != 2:
		get_tree().quit(1)
		return
	comprobar(bots[0].position.z * bots[1].position.z < 0, "las apariciones alternan ambos lados de la cinta")
	bots[1].queue_free()
	await get_tree().process_frame
	var bot: Node = bots[0]
	for direccion in [-1.0, 1.0]:
		bot.position = Vector3(-5.0, 0.05, 3.0 * direccion)
		bot.velocity = Vector3.ZERO
		jugador.position = Vector3(-5.0, 0.05, -3.0 * direccion)
		var mapa: RID = nav.get_world_3d().get_navigation_map()
		var ruta := NavigationServer3D.map_get_path(mapa, bot.position, jugador.position, true)
		print("RUTA ", direccion, ": ", ruta.size(), " puntos")
		comprobar(ruta.size() > 2 and ruta[-1].distance_to(jugador.position) < 0.8, "hay un camino que rodea la cinta hacia el lado " + str(-direccion))
		var llego := false
		var maximo_lateral: float = bot.position.x
		for i in range(900):
			await get_tree().physics_frame
			maximo_lateral = minf(maximo_lateral, bot.position.x)
			if bot.position.distance_to(jugador.position) < 2.2 and bot._alcance_despejado():
				llego = true
				break
		print("POSICION FINAL ", direccion, ": ", bot.position, " extremo_x=", maximo_lateral)
		comprobar(llego, "el bot persigue fisicamente al jugador al otro lado " + str(-direccion))
	jugador.position = Vector3(-5.0, 0.05, 3.0)
	var siguio := false
	for i in range(900):
		await get_tree().physics_frame
		if bot.position.distance_to(jugador.position) < 2.2 and bot._alcance_despejado():
			siguio = true
			break
	comprobar(siguio, "recalcula la ruta cuando el jugador cambia al otro lado durante la persecucion")
	bot.set_physics_process(false)
	bot.position = Vector3(-5, 0.05, -0.8)
	jugador.position = Vector3(-5, 0.05, 0.8)
	jugador.invulnerable = 0.0
	await get_tree().physics_frame
	await get_tree().physics_frame
	comprobar(not bot._alcance_despejado(), "la cinta bloquea el alcance cuerpo a cuerpo")
	var vida_antes: int = jugador.vida
	bot._atacar()
	await get_tree().create_timer(0.45).timeout
	comprobar(jugador.vida == vida_antes, "el bot no golpea a traves de la cinta")
	bot.recibir_dano(1000)
	await get_tree().create_timer(2.7).timeout
	get_tree().current_scene = self
	sala.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	comprobar(is_equal_approx(NavigationServer3D.map_get_cell_size(mapa_original), celda_original) and is_equal_approx(NavigationServer3D.map_get_cell_height(mapa_original), altura_original), "al salir de Sala se restaura la navegacion para los otros modos")
	print("NAVEGACION SALA: %d pruebas, %d fallos" % [pruebas, fallos])
	get_tree().quit(1 if fallos else 0)
