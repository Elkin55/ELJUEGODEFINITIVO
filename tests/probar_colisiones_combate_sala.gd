extends SceneTree

var fallos: int = 0
var pruebas: int = 0


func comprobar(condicion: bool, mensaje: String) -> void:
	pruebas += 1
	print(("OK: " if condicion else "FALLO: ") + mensaje)
	if not condicion:
		fallos += 1


func _initialize() -> void:
	call_deferred("probar")


func caja(posicion: Vector3, tamano: Vector3) -> StaticBody3D:
	var cuerpo := StaticBody3D.new()
	var colision := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = tamano
	colision.shape = forma
	cuerpo.add_child(colision)
	cuerpo.position = posicion
	return cuerpo


func probar() -> void:
	var mundo := Node3D.new()
	root.add_child(mundo)
	current_scene = mundo
	mundo.add_child(caja(Vector3(0, -0.5, 0), Vector3(40, 1, 40)))
	var jugador := load("res://escenas/Jugador.tscn").instantiate() as CharacterBody3D
	jugador.position.y = 0.05
	mundo.add_child(jugador)
	jugador.set_physics_process(false)
	var paquete := load("res://escenas/Paquete.tscn").instantiate() as CharacterBody3D
	paquete.position = Vector3(1, 1, 0)
	mundo.add_child(paquete)
	paquete.set_physics_process(false)
	await physics_frame
	await physics_frame
	comprobar(paquete != null and paquete.get_node("Colision").shape is BoxShape3D, "el paquete es un cuerpo fisico con caja de colision")
	comprobar(paquete.collision_layer == 8 and paquete.collision_mask == 1, "el paquete tiene capas y mascara propias")
	var area := paquete.get_node("ZonaRecogida") as Area3D
	comprobar(area != null and area.get_node("Forma").shape is SphereShape3D, "el paquete tiene un Area3D de recogida")
	comprobar(not area.body_entered.get_connections().is_empty() and not area.body_exited.get_connections().is_empty(), "las senales de entrada y salida estan conectadas")
	comprobar(paquete.puede_recoger(jugador), "entrar en el Area3D habilita recoger")
	jugador.position.x = 10
	await physics_frame
	await physics_frame
	await physics_frame
	comprobar(not paquete.puede_recoger(jugador), "salir del Area3D deshabilita recoger")
	jugador.position.x = 0
	await physics_frame
	await physics_frame
	jugador._interactuar_paquete()
	await physics_frame
	comprobar(jugador.paquete_cargado == paquete and paquete.collision_layer == 0 and paquete.get_node("Colision").disabled, "al cargar se desactiva el cuerpo para no empujar al jugador")
	paquete.soltar(Vector3(1, 1, 0))
	jugador.paquete_cargado = null
	jugador.interaccion_restante = 0.0
	await physics_frame
	comprobar(paquete.collision_layer == 8 and not paquete.get_node("Colision").disabled, "al soltar recupera su colision")
	jugador.position.x = 10
	for i in range(100):
		paquete._physics_process(1.0 / 60.0)
		await physics_frame
	comprobar(paquete.is_on_floor() and paquete.position.y > 0.19 and paquete.position.y < 0.25, "el paquete soltado cae y se apoya sobre el suelo")
	paquete.position = Vector3(-1, 1, -5)
	paquete.estado = 0
	paquete.velocidad_cinta = 3
	mundo.add_child(caja(Vector3(0, 1, -5), Vector3(0.2, 3, 3)))
	await physics_frame
	await physics_frame
	for i in range(60):
		paquete._physics_process(1.0 / 60.0)
		await physics_frame
	comprobar(paquete.position.x < -0.34, "el paquete en movimiento no atraviesa una pared")
	paquete.queue_free()
	await process_frame
	var enemigo := load("res://escenas/Enemigo.tscn").instantiate() as CharacterBody3D
	enemigo.position = Vector3(0, 0.05, -1.2)
	mundo.add_child(enemigo)
	enemigo.set_physics_process(false)
	jugador.position = Vector3(0, 0.05, 0)
	jugador._mirar_hacia(Vector3.FORWARD, 1.0 / 16.0)
	await physics_frame
	await physics_frame
	var contacto := jugador.move_and_collide(Vector3(0, 0, -2), true)
	comprobar(contacto != null and contacto.get_collider() == enemigo, "el cuerpo del jugador choca con el robot")
	jugador._atacar(0, 18, 0.34)
	await create_timer(0.4).timeout
	comprobar(enemigo.vida == 42, "un ataque valido sigue causando dano")
	enemigo.vida = 60
	jugador._atacar(0, 18, 0.34)
	jugador.recibir_dano(1000)
	await create_timer(0.4).timeout
	comprobar(enemigo.vida == 60, "morir antes del impacto cancela el dano pendiente")
	comprobar(not jugador.atacando and jugador.forma_golpe.disabled, "la muerte desactiva el ataque y su hitbox")
	jugador.vida = 150
	jugador.invulnerable = 0.0
	jugador.impacto_restante = 0.0
	jugador._atacar(0, 18, 0.34)
	jugador.recibir_dano(1)
	await create_timer(0.4).timeout
	comprobar(enemigo.vida == 60, "un impacto no mortal tambien cancela el golpe")
	jugador.impacto_restante = 0.0
	jugador._atacar(0, 18, 0.34)
	jugador._iniciar_dash(Vector3.RIGHT)
	await create_timer(0.4).timeout
	comprobar(enemigo.vida == 60, "el dash cancela los golpes pendientes")
	jugador.dash_restante = 0.0
	jugador._mirar_hacia(Vector3.FORWARD, 1.0 / 16.0)
	jugador.invulnerable = 0.0
	jugador._atacar(0, 18, 0.34)
	jugador._aplicar_dano(18, jugador._version_ataque)
	jugador.recibir_dano(1000)
	await create_timer(0.4).timeout
	comprobar(enemigo.vida == 60 and jugador.forma_golpe.disabled, "morir mientras la hitbox espera fisica tampoco causa dano")
	mundo.queue_free()
	await process_frame
	await process_frame
	# Integracion con la malla real de la cinta, sin frenar la produccion de paquetes.
	var sala := load("res://escenas/Nivel_Sala.tscn").instantiate() as Node3D
	root.add_child(sala)
	current_scene = sala
	sala.get_node("Jugador").set_physics_process(false)
	var gestor := sala.get_node("GestorPaquetes") as Node3D
	gestor.set_process(false)
	for peligro in sala.get_node("PeligrosSala").get_children():
		peligro.set_physics_process(false)
	await process_frame
	await process_frame
	gestor._generar_paquete()
	paquete = get_first_node_in_group("paquetes") as CharacterBody3D
	paquete.set_physics_process(false)
	for i in range(550):
		if not is_instance_valid(paquete):
			break
		paquete._physics_process(1.0 / 60.0)
		await physics_frame
	comprobar(gestor.perdidos == 1, "el paquete fisico recorre la cinta real hasta emitir llego_al_final")
	sala.queue_free()
	await process_frame
	await process_frame
	print("COLISIONES Y COMBATE: %d pruebas, %d fallos" % [pruebas, fallos])
	quit(1 if fallos else 0)
