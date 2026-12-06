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


func avanzar(jugador: CharacterBody3D, pasos: int) -> void:
	for i in range(pasos):
		jugador._physics_process(1.0 / 60.0)
		await physics_frame


func probar() -> void:
	var mundo := Node3D.new()
	root.add_child(mundo)
	current_scene = mundo
	var piso := StaticBody3D.new()
	var forma := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(40, 1, 40)
	forma.shape = caja
	piso.add_child(forma)
	piso.position.y = -0.5
	mundo.add_child(piso)
	var jugador := load("res://escenas/Jugador.tscn").instantiate() as CharacterBody3D
	mundo.add_child(jugador)
	jugador.set_physics_process(false)
	var paquete := load("res://escenas/Paquete.tscn").instantiate() as PaqueteDatos
	paquete.position = Vector3(0.5, 1.1, 0)
	mundo.add_child(paquete)
	paquete.set_physics_process(false)
	await physics_frame
	await physics_frame
	var origen := paquete.global_position
	jugador._interactuar_paquete()
	comprobar(jugador.anim.current_animation == "Agarrar", "comienza el gesto de recoger")
	comprobar(paquete.global_position.is_equal_approx(origen), "recoger no teletransporta el paquete")
	paquete._physics_process(0.05)
	comprobar(paquete.global_position.distance_to(origen) > 0.01 and paquete.global_position.distance_to(jugador.obtener_posicion_carga()) > 0.01, "el paquete recorre posiciones intermedias hasta las manos")
	jugador.velocity.x = 4.0
	jugador._animar()
	comprobar(jugador.anim.current_animation == "Agarrar", "el movimiento no interrumpe recoger")
	jugador._interactuar_paquete()
	comprobar(jugador.paquete_cargado == paquete, "pulsar E repetidamente no suelta durante recoger")
	var cargas: float = jugador.dash_cargas
	jugador._iniciar_dash(Vector3.FORWARD)
	jugador._atacar(0, 18, 0.34)
	comprobar(jugador.dash_cargas == cargas and not jugador.atacando, "dash y ataque no cortan el gesto")
	await avanzar(jugador, 34)
	jugador.velocity = Vector3.ZERO
	jugador._animar()
	comprobar(jugador.anim.current_animation == "CargarIdle", "al terminar recoger pasa a reposo con carga")
	jugador.velocity.x = 3.0
	jugador._animar()
	comprobar(jugador.anim.current_animation == "CorrerCargando", "al moverse utiliza carrera con carga")
	comprobar(jugador.anim.get_animation("CargarIdle").loop_mode == Animation.LOOP_LINEAR and jugador.anim.get_animation("CorrerCargando").loop_mode == Animation.LOOP_LINEAR, "los estados de carga son bucles continuos")
	paquete._physics_process(0.3)
	comprobar(paquete.global_position.is_equal_approx(jugador.obtener_posicion_carga()), "completa la llegada a las manos")
	origen = paquete.global_position
	jugador._interactuar_paquete()
	comprobar(jugador.anim.current_animation == "Soltar" and jugador.paquete_cargado == null, "soltar inicia su gesto y libera la referencia")
	comprobar(paquete.global_position.is_equal_approx(origen), "soltar no teletransporta el paquete al suelo")
	paquete._physics_process(0.05)
	comprobar(not paquete.global_position.is_equal_approx(origen), "el paquete desciende suavemente al soltarlo")
	jugador._animar()
	comprobar(jugador.anim.current_animation == "Soltar", "locomocion respeta el gesto de soltar")
	await avanzar(jugador, 28)
	paquete._physics_process(0.3)
	paquete.global_position = jugador.global_position + Vector3(0.5, 0.6, 0)
	var compuerta := load("res://escenas/CompuertaPaquetes.tscn").instantiate() as CompuertaPaquetes
	compuerta.position = Vector3(12, 0, 0)
	mundo.add_child(compuerta)
	var gestor := load("res://scripts/gestor_paquetes.gd").new() as Node3D
	mundo.add_child(gestor)
	gestor.set_process(false)
	var saldo := root.get_node("Creditos")
	saldo.nueva_partida()
	await process_frame
	await process_frame
	jugador._interactuar_paquete()
	compuerta.global_position = jugador.global_position
	await physics_frame
	await physics_frame
	comprobar(jugador.entregar_paquete_cargado() == null and jugador.paquete_cargado == paquete, "la entrega espera a que termine recoger")
	await avanzar(jugador, 34)
	comprobar(jugador.paquete_cargado == null and jugador.anim.current_animation == "Soltar", "entrega automaticamente al terminar recoger dentro de la compuerta")
	comprobar(saldo.total == 25, "la entrega recompensa una sola vez")
	comprobar(is_instance_valid(paquete) and paquete.estado == PaqueteDatos.Estado.ENTREGADO and not paquete.is_in_group("paquetes"), "la entrega anima el paquete y evita recogerlo otra vez")
	await create_timer(0.3).timeout
	comprobar(not is_instance_valid(paquete), "el paquete se elimina despues de la transicion visual")
	await avanzar(jugador, 28)
	comprobar(jugador.anim.current_animation == "Idle", "la entrega vuelve al reposo normal")
	comprobar(saldo.total == 25, "no duplica los creditos al terminar la animacion")
	# El dano tiene prioridad sobre la interaccion y la muerte deja caer la carga.
	paquete = load("res://escenas/Paquete.tscn").instantiate() as PaqueteDatos
	paquete.position = jugador.position + Vector3(0.5, 1, 0)
	mundo.add_child(paquete)
	await physics_frame
	await physics_frame
	jugador._interactuar_paquete()
	jugador.recibir_dano(1)
	jugador._animar()
	comprobar(jugador.anim.current_animation == "Aturdido" and jugador.interaccion_restante == 0.0, "recibir dano interrumpe el gesto sin borrar el impacto")
	jugador.invulnerable = 0.0
	jugador.recibir_dano(1000)
	comprobar(jugador.paquete_cargado == null and paquete.estado == PaqueteDatos.Estado.SUELTO, "al morir deja caer el paquete")
	jugador._interactuar_paquete()
	comprobar(jugador.paquete_cargado == null, "un jugador muerto no puede volver a recoger")
	mundo.queue_free()
	await process_frame
	await process_frame
	print("TRANSICIONES: %d pruebas, %d fallos" % [pruebas, fallos])
	quit(1 if fallos else 0)
