extends SceneTree

## Ejecutar desde la carpeta del proyecto:
## godot --headless --path . --script res://tests/probar_bots_fps.gd

class JugadorPrueba extends CharacterBody3D:
	var golpes := 0
	func recibir_dano(_dano: int, _dir: Vector3 = Vector3.ZERO) -> void:
		golpes += 1

var fallos := 0


func comprobar(condicion: bool, descripcion: String) -> void:
	print(("OK: " if condicion else "FALLO: ") + descripcion)
	if not condicion:
		fallos += 1


func _initialize() -> void:
	call_deferred("probar")


func crear_caja(pos: Vector3, tam: Vector3) -> StaticBody3D:
	var cuerpo := StaticBody3D.new()
	var colision := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = tam
	colision.shape = forma
	cuerpo.add_child(colision)
	cuerpo.position = pos
	return cuerpo


func probar() -> void:
	seed(420)
	var mundo := Node3D.new()
	root.add_child(mundo)
	current_scene = mundo
	var piso := crear_caja(Vector3(0, -0.5, 0), Vector3(50, 1, 50))
	mundo.add_child(piso)
	var jugador := JugadorPrueba.new()
	var forma_jugador := CollisionShape3D.new()
	var capsula := CapsuleShape3D.new()
	capsula.radius = 0.36
	capsula.height = 1.75
	forma_jugador.shape = capsula
	forma_jugador.position.y = 0.875
	jugador.add_child(forma_jugador)
	jugador.collision_layer = 1
	jugador.position = Vector3(0, 0, -6)
	jugador.add_to_group("jugador")
	mundo.add_child(jugador)
	var escena := load("res://escenas/Enemigo_Killer.tscn") as PackedScene
	if escena == null:
		print("FALLO: no se pudo cargar el enemigo")
		quit(1)
		return
	var enemigo := escena.instantiate()
	mundo.add_child(enemigo)
	enemigo.set_physics_process(false)
	# _ready espera process_frame antes de buscar al jugador.
	await process_frame
	await physics_frame
	await physics_frame
	comprobar(enemigo._ve_objetivo(), "ve al jugador en su misma capa sin obstaculo")
	var pared := crear_caja(Vector3(0, 1, -1), Vector3(3, 2, 0.3))
	mundo.add_child(pared)
	await physics_frame
	await physics_frame
	comprobar(not enemigo._ve_objetivo(), "una pared bloquea la vision")
	var desvio: Vector3 = enemigo._evitar_obstaculos(Vector3.FORWARD)
	comprobar(absf(desvio.x) > 0.1, "elige una direccion lateral ante una pared")
	var ultima: Vector3 = enemigo.ultima_posicion
	jugador.position.x = 1.0
	await physics_frame
	enemigo._physics_process(0.016)
	comprobar(enemigo.ultima_posicion == ultima, "no sigue la posicion oculta del jugador quieto")
	pared.queue_free()
	await physics_frame
	await physics_frame
	jugador.position = Vector3(0, 0, -1.5)
	await physics_frame
	comprobar(enemigo._ve_objetivo(), "recupera la vision al salir de cobertura")
	enemigo._atacar()
	await create_timer(0.1).timeout
	enemigo.recibir_dano(1)
	await create_timer(0.35).timeout
	comprobar(jugador.golpes == 0, "un impacto interrumpe el golpe en preparacion")
	enemigo._atacar()
	await create_timer(0.35).timeout
	comprobar(jugador.golpes == 1, "un golpe cercano con linea de vision causa dano")
	jugador.position = Vector3(0, 3, -1.5)
	await physics_frame
	enemigo._atacar()
	await create_timer(0.35).timeout
	comprobar(jugador.golpes == 1, "no golpea al jugador muy por encima")
	enemigo.queue_free()
	jugador.position = Vector3(0, 0, -8)
	var tirador := (load("res://escenas/Enemigo_Tirador.tscn") as PackedScene).instantiate()
	mundo.add_child(tirador)
	tirador.set_physics_process(false)
	await process_frame
	await physics_frame
	await physics_frame
	tirador._atacar()
	await create_timer(0.1).timeout
	pared = crear_caja(Vector3(0, 1, -3), Vector3(4, 2, 0.3))
	mundo.add_child(pared)
	await create_timer(0.35).timeout
	comprobar(get_nodes_in_group("proyectiles").is_empty(), "el tirador cancela el disparo si aparece una pared")
	pared.queue_free()
	await physics_frame
	await physics_frame
	tirador._atacar()
	await create_timer(0.35).timeout
	comprobar(not get_nodes_in_group("proyectiles").is_empty(), "el tirador dispara cuando tiene linea de vision")
	var inicio_tirador: Vector3 = tirador.global_position
	tirador.set_physics_process(true)
	await create_timer(0.7).timeout
	var desplazamiento_tirador: Vector3 = tirador.global_position - inicio_tirador
	comprobar(absf(desplazamiento_tirador.x) > 0.5, "el tirador se mueve de lado en su rango")
	tirador.queue_free()
	for proyectil in get_nodes_in_group("proyectiles"):
		proyectil.queue_free()
	jugador.position = Vector3(0, 0, -7)
	pared = crear_caja(Vector3(0, 1, -3), Vector3(2.4, 2, 0.3))
	mundo.add_child(pared)
	var explorador := escena.instantiate()
	mundo.add_child(explorador)
	await create_timer(3.5).timeout
	comprobar(explorador.global_position.z < -3.3, "rodea una pared sencilla para investigar al jugador")
	print("Pruebas terminadas. Fallos: %d" % fallos)
	quit(1 if fallos else 0)
