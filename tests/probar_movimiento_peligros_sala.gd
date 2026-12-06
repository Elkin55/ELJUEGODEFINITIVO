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
	var sala := load("res://escenas/Nivel_Sala.tscn").instantiate() as Node3D
	root.add_child(sala)
	current_scene = sala
	var jugador := sala.get_node("Jugador") as CharacterBody3D
	jugador.set_physics_process(false)
	var camara := jugador.get_node("PivoteCamara") as Node3D
	camara.set_process(false)
	sala.get_node("GestorPaquetes").set_process(false)
	var cinta := sala.get_node("PeligrosSala/CintaElectrica") as Area3D
	cinta.ciclico = false
	await physics_frame
	await physics_frame
	camara.rotation.y = 0.0
	Input.action_press("mover_adelante")
	var direccion: Vector3 = jugador._direccion_deseada()
	comprobar(direccion.dot(Vector3.FORWARD) > 0.99, "W avanza en la direccion de la camara")
	Input.action_release("mover_adelante")
	Input.action_press("mover_atras")
	direccion = jugador._direccion_deseada()
	comprobar(direccion.dot(Vector3.BACK) > 0.99, "S retrocede hacia la camara")
	Input.action_release("mover_atras")
	camara.rotation.y = PI * 0.5
	Input.action_press("mover_adelante")
	direccion = jugador._direccion_deseada()
	comprobar(direccion.dot(-camara.global_basis.z) > 0.99, "W conserva el sentido al girar la camara")
	Input.action_release("mover_adelante")
	Input.action_press("mover_der")
	comprobar(jugador._direccion_deseada().dot(camara.global_basis.x) > 0.99, "D conserva su direccion lateral")
	Input.action_release("mover_der")
	camara.rotation.y = 0.0
	jugador.position = Vector3(3.6, 2.5, 3.4)
	jugador.velocity = Vector3.ZERO
	await avanzar(jugador, 100)
	comprobar(jugador.is_on_floor() and jugador.position.y >= 0.07, "la plataforma DATOS sostiene al jugador sobre el foso")
	Input.action_press("mover_izq")
	await avanzar(jugador, 22)
	Input.action_release("mover_izq")
	comprobar(jugador.position.x < 2.3 and jugador.position.y >= -0.1, "puede salir caminando de la plataforma sin quedar atrapado")
	jugador.velocity = Vector3.ZERO
	jugador.position = Vector3(0, 0.02, 1.35)
	jugador.invulnerable = 0.0
	var vida_inicial: int = jugador.vida
	cinta.sobrecargar(3.0)
	for i in range(5):
		await physics_frame
	comprobar(jugador.vida < vida_inicial, "la descarga causa dano desde el suelo al lado sur de la cinta")
	jugador.position = Vector3(0, 0.02, 2.5)
	var vida_fuera: int = jugador.vida
	await create_timer(0.95).timeout
	comprobar(jugador.vida == vida_fuera, "salir del perimetro electrico detiene el dano")
	jugador.position = Vector3(0, 0.02, -1.35)
	jugador.invulnerable = 0.0
	cinta.sobrecargar(2.0)
	for i in range(5):
		await physics_frame
	comprobar(jugador.vida < vida_fuera, "la descarga tambien alcanza el suelo al lado norte")
	var indicador := cinta.get_node("Indicador") as MeshInstance3D
	var forma := cinta.get_node("Forma").shape as BoxShape3D
	var malla := indicador.mesh as BoxMesh
	comprobar(is_equal_approx(malla.size.x, forma.size.x) and is_equal_approx(malla.size.z, forma.size.z), "la marca visible coincide con el alcance horizontal del dano")
	comprobar(indicador.global_position.y < 0.1, "la advertencia visual esta en el suelo")
	sala.queue_free()
	await process_frame
	await process_frame
	print("SALA: %d pruebas, %d fallos" % [pruebas, fallos])
	quit(1 if fallos else 0)
