extends SceneTree

## godot --headless --path . --script res://tests/probar_tanque_armas.gd

class JugadorPrueba extends CharacterBody3D:
	var golpes := 0
	func recibir_dano(_dano: int, _dir: Vector3 = Vector3.ZERO) -> void:
		golpes += 1

class Blanco extends StaticBody3D:
	var vida := 1000
	var muerto := false
	var impactos := 0
	func recibir_dano(cantidad: int, _dir: Vector3 = Vector3.ZERO) -> void:
		vida -= cantidad
		impactos += 1

var fallos := 0


func comprobar(condicion: bool, descripcion: String) -> void:
	print(("OK: " if condicion else "FALLO: ") + descripcion)
	if not condicion:
		fallos += 1


func crear_caja(pos: Vector3, tam: Vector3) -> StaticBody3D:
	var cuerpo := StaticBody3D.new()
	var colision := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = tam
	colision.shape = forma
	cuerpo.add_child(colision)
	cuerpo.position = pos
	return cuerpo


func _initialize() -> void:
	call_deferred("probar")


func probar() -> void:
	seed(112)
	var mundo := Node3D.new()
	root.add_child(mundo)
	current_scene = mundo
	mundo.add_child(crear_caja(Vector3(0, -0.5, 0), Vector3(50, 1, 50)))
	var jugador := JugadorPrueba.new()
	jugador.add_to_group("jugador")
	jugador.position = Vector3(0, 0, -1.5)
	mundo.add_child(jugador)
	var escena_tanque := load("res://escenas/Enemigo_Tanque.tscn") as PackedScene
	var tanque := escena_tanque.instantiate()
	mundo.add_child(tanque)
	tanque.set_physics_process(false)
	await physics_frame
	await physics_frame
	comprobar(tanque.vida == 220 and tanque.dano == 20 and tanque.velocidad == 3.4,
		"el Tanque carga su vida, dano y velocidad propios")
	comprobar(tanque.get_node("Modelo/Malla").scene_file_path.ends_with("Character_Monster_04.fbx"),
		"el Tanque usa su modelo de enemigos")
	tanque._atacar()
	await create_timer(0.1).timeout
	var version: int = tanque.ataque_version
	tanque.recibir_dano(9, Vector3(10, 0, 0))
	comprobar(tanque.ataque_version == version and tanque.empuje.length() < 5.0,
		"un impacto ligero no interrumpe al Tanque y empuja menos")
	await create_timer(0.55).timeout
	comprobar(jugador.golpes == 1, "el Tanque termina su golpe ante impactos ligeros")
	tanque._atacar()
	await create_timer(0.1).timeout
	tanque.recibir_dano(28, Vector3(10, 0, 0))
	await create_timer(0.55).timeout
	comprobar(jugador.golpes == 1, "un impacto fuerte interrumpe al Tanque")
	tanque.queue_free()
	jugador.remove_from_group("jugador")
	jugador.queue_free()
	await physics_frame

	var jugador_real := (load("res://escenas/JugadorFPS.tscn") as PackedScene).instantiate()
	mundo.add_child(jugador_real)
	jugador_real.position = Vector3.ZERO
	var blanco := Blanco.new()
	var forma := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(2, 2, 0.5)
	forma.shape = caja
	forma.position.y = 1.0
	blanco.add_child(forma)
	blanco.collision_layer = 2
	blanco.position = Vector3(0, 0, -6)
	mundo.add_child(blanco)
	await physics_frame
	await process_frame
	var arsenal: Node = jugador_real.get_node("Cabeza/Camara/Arsenal")
	arsenal._seleccionar(3)
	arsenal.espera = 0.0
	var escopeta: Resource = arsenal.armas[3]
	comprobar(escopeta.tiene_secundario and escopeta.balas_sec == 1 and escopeta.dano_sec == 60,
		"la escopeta dispone de una bala secundaria precisa")
	Input.action_press("atacar_fuerte")
	arsenal._disparar()
	await create_timer(0.05).timeout
	Input.action_release("atacar_fuerte")
	await create_timer(0.05).timeout
	comprobar(blanco.impactos == 1 and blanco.vida >= 940 and blanco.vida < 950,
		"el secundario impacta una vez y aplica caida de dano")
	var vida_tras_disparo := blanco.vida
	Input.action_press("atacar_fuerte")
	arsenal._disparar()
	await create_timer(0.05).timeout
	Input.action_release("atacar_fuerte")
	await create_timer(0.05).timeout
	comprobar(blanco.vida == vida_tras_disparo, "el secundario respeta su cadencia")
	await create_timer(1.15).timeout
	Input.action_press("atacar_fuerte")
	arsenal._disparar()
	await create_timer(0.05).timeout
	Input.action_release("atacar_fuerte")
	await create_timer(0.05).timeout
	comprobar(blanco.impactos == 2, "el secundario vuelve a disparar tras la espera")
	jugador_real.queue_free()
	blanco.queue_free()
	await physics_frame

	var director := Node3D.new()
	director.set_script(load("res://scripts/oleadas.gd"))
	director.set("escena_enemigo", load("res://escenas/Enemigo_Killer.tscn"))
	director.set("escena_tirador", load("res://escenas/Enemigo_Tirador.tscn"))
	director.set("oleada_actual", 3)
	mundo.add_child(director)
	for i in range(7):
		director._aparecer(Vector3(i * 2, 0, 0), i)
	var tanques := 0
	var tiradores := 0
	for enemigo in director.get_children():
		if enemigo.name.begins_with("EnemigoTanque"):
			tanques += 1
			comprobar(enemigo.vida == int(220 * 1.36), "el Tanque recibe el escalado de la oleada")
		elif enemigo.dispara:
			tiradores += 1
	comprobar(tanques == 1 and tiradores > 0 and director.vivos == 7,
		"la tercera oleada mezcla un Tanque con los otros enemigos")
	director.queue_free()
	await physics_frame

	var ondas := Node3D.new()
	ondas.set_script(load("res://scripts/oleadas.gd"))
	ondas.set("escena_enemigo", load("res://escenas/Enemigo_Killer.tscn"))
	ondas.set("enemigos_base", 3)
	ondas.set("enemigos_por_oleada", 0)
	ondas.set("retardo_entre_apariciones", 0.12)
	ondas.set("pausa_entre_oleadas", 0.03)
	mundo.add_child(ondas)
	ondas._siguiente_oleada()
	await process_frame
	var primero: Node = ondas.get_child(0)
	primero.recibir_dano(10000)
	await create_timer(0.06).timeout
	comprobar(ondas.oleada_actual == 1 and ondas.generando,
		"la oleada no avanza si un enemigo muere durante la generacion")
	await create_timer(0.4).timeout
	comprobar(ondas.oleada_actual == 1 and ondas.vivos == 2,
		"los enemigos restantes cuentan para la misma oleada")
	print("Pruebas terminadas. Fallos: %d" % fallos)
	quit(1 if fallos else 0)
