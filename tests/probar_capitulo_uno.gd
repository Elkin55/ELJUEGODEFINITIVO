extends SceneTree
## godot --headless --path . --script res://tests/probar_capitulo_uno.gd
class JugadorPrueba extends CharacterBody3D:
	var golpes: int = 0
	func recibir_dano(_dano: int, _dir: Vector3 = Vector3.ZERO) -> void:
		golpes += 1

var fallos: int = 0
var pruebas: int = 0


func comprobar(condicion: bool, descripcion: String) -> void:
	pruebas += 1
	print(("OK: " if condicion else "FALLO: ") + descripcion)
	if not condicion:
		fallos += 1


func _initialize() -> void:
	call_deferred("probar")


func probar() -> void:
	var saldo := root.get_node("Creditos")
	saldo.nueva_partida()
	saldo.sumar(75)
	comprobar(not saldo.gastar(100) and saldo.total == 75, "no permite gastar mas del saldo")
	comprobar(saldo.sumar(-10) == 0 and saldo.total == 75, "rechaza ingresos negativos")
	comprobar(saldo.penalizar(100) == 75 and saldo.total == 0, "la penalizacion se limita al saldo real")
	saldo.sumar(50)
	var sala := load("res://escenas/Nivel_Sala.tscn").instantiate() as Node3D
	root.add_child(sala)
	current_scene = sala
	await process_frame
	await process_frame
	comprobar(sala.get_node("GestorPaquetes").creditos == 50, "el gestor de 3ra persona lee el autoload")
	var servidor := sala.get_node("Escenario").find_child("Servidor_Principal", true, false)
	comprobar(servidor != null, "el servidor principal existe en el GLB importado")
	comprobar(servidor != null and servidor.find_child("*col", true, false) != null, "el servidor tiene colision importada")
	var camara := sala.get_node("Jugador/PivoteCamara")
	camara.set_process(false)
	var antes: float = camara.rotation.y
	camara.mirar(Vector2(100, 0))
	comprobar(is_equal_approx(camara.rotation.y, antes), "el raton fija un objetivo sin saltar la camara")
	camara._process(0.02)
	comprobar(camara.rotation.y < antes and camara.rotation.y > camara.yaw_objetivo, "el giro converge suavemente al objetivo")
	camara.mirar(Vector2(0, 100000))
	comprobar(camara.pitch_objetivo >= camara.pitch_min, "limita el angulo vertical")
	var jugador_real := sala.get_node("Jugador")
	jugador_real.remove_from_group("jugador")
	jugador_real.set_physics_process(false)
	var jugador := JugadorPrueba.new()
	var forma := CollisionShape3D.new()
	forma.shape = CapsuleShape3D.new()
	jugador.add_child(forma)
	jugador.add_to_group("jugador")
	sala.add_child(jugador)
	jugador.position = Vector3(0, 1.6, 0)
	var cinta := sala.get_node("PeligrosSala/CintaElectrica")
	cinta.ciclico = false
	await physics_frame
	await physics_frame
	comprobar(jugador.golpes == 0, "la cinta apagada no hace dano")
	cinta.sobrecargar(2.0)
	await physics_frame
	await physics_frame
	comprobar(jugador.golpes == 1, "la sobrecarga causa dano al cuerpo que esta dentro")
	for i in range(5):
		await physics_frame
	comprobar(jugador.golpes == 1, "respeta el intervalo de dano")
	jugador.position = Vector3(0, 1.6, 4)
	await physics_frame
	await physics_frame
	var golpes_fuera := jugador.golpes
	await create_timer(0.9).timeout
	comprobar(jugador.golpes == golpes_fuera, "deja de hacer dano al salir del area")
	var enemigo := load("res://escenas/Enemigo.tscn").instantiate() as CharacterBody3D
	sala.add_child(enemigo)
	enemigo.set_physics_process(false)
	enemigo.position = Vector3(0, 0, 4)
	jugador.position = Vector3(0, 0, 4.8)
	enemigo.objetivo = jugador
	comprobar(enemigo.get_node("AnimationTree").active, "AnimationTree activo en el enemigo")
	enemigo._atacar()
	comprobar(enemigo.estado == &"Atacar", "entra en el estado de ataque")
	enemigo.recibir_dano(1)
	comprobar(enemigo.estado == &"Impacto", "el impacto interrumpe el ataque")
	await create_timer(0.15).timeout
	comprobar(enemigo.reproduccion.get_current_node() == &"Impacto", "AnimationTree reproduce realmente el estado de impacto")
	await create_timer(0.4).timeout
	comprobar(jugador.golpes == golpes_fuera, "el ataque interrumpido no aplica dano fantasma")
	enemigo.recibir_dano(1000)
	comprobar(enemigo.estado == &"Muerte" and enemigo.muerto, "transicion terminal de muerte")
	enemigo._cambiar_estado(&"Correr")
	comprobar(enemigo.estado == &"Muerte", "no puede abandonar el estado de muerte")
	sala.get_node("GestorPaquetes")._on_paquete_perdido(null)
	await physics_frame
	await physics_frame
	comprobar(sala.get_node("PeligrosSala/ServidorSobrecarga").activo, "perder un paquete sobrecarga el servidor")
	sala.queue_free()
	await process_frame
	await process_frame
	var arena := load("res://escenas/Nivel_Arena.tscn").instantiate() as Node3D
	root.add_child(arena)
	current_scene = arena
	await process_frame
	await process_frame
	comprobar(saldo.total == 50, "el saldo sobrevive al cambio de 3ra a 1ra persona")
	comprobar(arena.get_node("Hud/Creditos").text == "CREDITOS: 50", "HUD FPS muestra el saldo compartido")
	var director := arena.find_child("Oleadas", true, false)
	director.generando = true
	director._on_enemigo_murio(null)
	comprobar(saldo.total == 70, "una baja FPS recompensa el mismo saldo")
	comprobar(arena.get_node("Hud/Creditos").text == "CREDITOS: 70", "HUD FPS actualiza al recibir creditos")
	arena.queue_free()
	await process_frame
	await process_frame
	print("CAPITULO I: %d pruebas, %d fallos" % [pruebas, fallos])
	quit(0 if fallos == 0 else 1)
