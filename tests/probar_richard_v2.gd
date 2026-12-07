extends SceneTree
## Pruebas de fisica real, navegacion, economia, senales y las cinco oleadas.
class Objetivo extends CharacterBody3D:
	var golpes := 0
	func recibir_dano(_cantidad: int, _direccion := Vector3.ZERO) -> void:
		golpes += 1

var fallos := 0
var pruebas := 0
var mundo: Node3D
var objetivo: Objetivo
var nav: Node3D


func _initialize() -> void:
	call_deferred("probar")


func comprobar(valor: bool, descripcion: String) -> void:
	pruebas += 1
	if not valor:
		fallos += 1
	print(("OK: " if valor else "FALLO: ") + descripcion)


func caja(posicion: Vector3, tamano: Vector3) -> StaticBody3D:
	var cuerpo := StaticBody3D.new()
	var forma := CollisionShape3D.new()
	var cubo := BoxShape3D.new()
	cubo.size = tamano
	forma.shape = cubo
	cuerpo.add_child(forma)
	cuerpo.position = posicion
	return cuerpo


func esperar(cantidad := 3) -> void:
	for i in range(cantidad):
		await physics_frame


func bot(tipo: String, posicion: Vector3) -> Node3D:
	var nuevo := load("res://escenas/richard/%s.tscn" % tipo).instantiate() as Node3D
	nuevo.position = posicion
	mundo.add_child(nuevo)
	nuevo.set_physics_process(false)
	return nuevo


func rayo(origen: Vector3, destino: Vector3) -> Dictionary:
	var consulta := PhysicsRayQueryParameters3D.create(origen, destino, 2)
	consulta.collide_with_areas = true
	return mundo.get_world_3d().direct_space_state.intersect_ray(consulta)


func probar() -> void:
	seed(20261206)
	mundo = Node3D.new()
	root.add_child(mundo)
	current_scene = mundo
	var escenario := Node3D.new()
	escenario.name = "Escenario"
	mundo.add_child(escenario)
	escenario.add_child(caja(Vector3(0, -0.5, 0), Vector3(40, 1, 40)))
	var pared := caja(Vector3(0, 1.5, -3), Vector3(4, 3, 0.6))
	escenario.add_child(pared)
	nav = load("res://scripts/ia/navegacion_pruebas.gd").new()
	mundo.add_child(nav)
	objetivo = Objetivo.new()
	objetivo.position = Vector3(0, 0, -9)
	objetivo.add_to_group("jugador")
	var forma := CollisionShape3D.new()
	var capsula := CapsuleShape3D.new()
	capsula.radius = 0.35
	capsula.height = 1.75
	forma.shape = capsula
	forma.position.y = 0.875
	objetivo.add_child(forma)
	mundo.add_child(objetivo)
	await esperar(5)
	comprobar(nav.lista, "NavMesh de prueba horneado y sincronizado")
	for tipo in ["BotKillerV2", "BotTiradorV2", "BotTanqueV2"]:
		var enemigo := bot(tipo, Vector3(0, 0, 3))
		await esperar()
		if tipo == "BotTanqueV2":
			comprobar(is_equal_approx(enemigo.altura_objetivo, 2.15) and is_equal_approx(enemigo.resistencia_empuje, 0.7), "Tanque mantiene altura y resistencia originales")
		elif tipo == "BotTiradorV2":
			comprobar(enemigo.dispara and enemigo.proyectil != null and enemigo.distancia_minima == 8.0, "Tirador mantiene proyectil y distancia de combate")
		var cabeza := enemigo.get_node("Cabeza/Forma") as CollisionShape3D
		var centro := cabeza.global_position
		var impacto := rayo(centro + Vector3(0, 0, 4), centro)
		comprobar(not impacto.is_empty() and impacto.collider == enemigo.get_node("Cabeza"), tipo + ": cabeza alcanzable sin taparla el torso")
		impacto = rayo(enemigo.position + Vector3(0, 0.8, 4), enemigo.position + Vector3(0, 0.8, 0))
		comprobar(not impacto.is_empty() and impacto.collider == enemigo, tipo + ": torso recibe impactos normales")
		comprobar(enemigo.collision_layer == 2 and enemigo.collision_mask == 3, tipo + ": capa enemigo / mascara mundo y bots")
		enemigo._animar(0.016, true)
		comprobar(enemigo.estado == &"Correr" and enemigo.animaciones.current_animation == "Correr", tipo + ": transicion de locomocion")
		enemigo.modelo.rotation.y = 1.0
		enemigo.animaciones.advance(0.3)
		comprobar(is_equal_approx(enemigo.modelo.rotation.y, 1.0), tipo + ": animacion conserva orientacion")
		enemigo.recibir_dano(10)
		enemigo._animar(0.016, false)
		comprobar(enemigo.estado == &"Impacto", tipo + ": transicion de impacto")
		enemigo.recibir_dano(10000)
		await esperar()
		impacto = rayo(centro + Vector3(0, 0, 4), centro)
		comprobar(impacto.is_empty(), tipo + ": cuerpo y cabeza desactivados al morir")
		enemigo.queue_free()
		await esperar()
	var perseguidor := bot("BotKillerV2", Vector3(0, 0, 2))
	await esperar()
	perseguidor.set_physics_process(true)
	var maximo_x := 0.0
	for i in range(420):
		await physics_frame
		maximo_x = maxf(maximo_x, absf(perseguidor.position.x))
	comprobar(maximo_x > 2.4, "NavigationAgent rodea un muro de cuatro metros")
	comprobar(perseguidor.position.z < -4.0, "el bot alcanza el otro lado sin atravesar el muro")
	comprobar(perseguidor.position.y > -0.1, "bot apoyado sobre el piso durante la ruta")
	perseguidor.queue_free()
	await esperar()
	var tirador := bot("BotTiradorV2", Vector3(3.5, 0, -0.2))
	await esperar()
	comprobar(tirador._buscar_cobertura(), "tirador encuentra cobertura fisica accesible en NavMesh")
	var destino: Vector3 = tirador.destino_tactico
	comprobar(not tirador._linea_despejada(destino + Vector3.UP * 1.2, objetivo.position + Vector3.UP * 1.1), "la cobertura bloquea la vision del jugador")
	tirador.queue_free()
	await esperar()
	await probar_jefe()
	await probar_oleadas()
	objetivo.remove_from_group("jugador")
	objetivo.queue_free()
	await esperar()
	await probar_economia()
	print("RESULTADO RICHARD V2: %d comprobaciones, %d fallos" % [pruebas, fallos])
	mundo.queue_free()
	await esperar()
	quit(1 if fallos else 0)


func probar_jefe() -> void:
	var jefe := bot("JefeMalware", Vector3(10, 0, 0))
	objetivo.position = Vector3(10, 0, 2)
	await esperar()
	comprobar(jefe.zona_pulso.body_entered.is_connected(jefe._on_entra_pulso), "pulso: body_entered conectado")
	comprobar(jefe.zona_pulso.body_exited.is_connected(jefe._on_sale_pulso), "pulso: body_exited conectado")
	comprobar(jefe.victimas.has(objetivo), "Area3D detecta al jugador en el anillo")
	jefe.recibir_dano(301)
	comprobar(jefe.fase == 2, "jefe entra en fase 2 bajo dos tercios de vida")
	jefe.recibir_dano(300)
	comprobar(jefe.fase == 3, "jefe entra en fase 3 bajo un tercio de vida")
	var antes: int = objetivo.golpes
	jefe._atacar()
	comprobar(jefe.aviso_pulso.visible, "ataque de fase 3 anuncia el radio antes del dano")
	await create_timer(1.25).timeout
	comprobar(objetivo.golpes == antes + 1, "pulso aplica un impacto al jugador dentro")
	jefe._atacar()
	objetivo.position = Vector3(10, 0, 6)
	await create_timer(1.25).timeout
	comprobar(objetivo.golpes == antes + 1, "salir del Area3D permite esquivar el pulso")
	objetivo.position = Vector3(10, 0, 2)
	await esperar()
	jefe._atacar()
	jefe.recibir_dano(10000)
	await create_timer(1.25).timeout
	comprobar(objetivo.golpes == antes + 1, "muerte cancela el ataque anunciado")
	jefe.queue_free()
	await esperar()


func probar_oleadas() -> void:
	var director: Node3D = load("res://scripts/ia/director_richard.gd").new()
	director.inicio_automatico = false
	director.escena_enemigo = load("res://escenas/richard/BotKillerV2.tscn")
	director.escena_tirador = load("res://escenas/richard/BotTiradorV2.tscn")
	director.escena_tanque = load("res://escenas/richard/BotTanqueV2.tscn")
	director.escena_jefe = load("res://escenas/richard/JefeMalware.tscn")
	mundo.add_child(director)
	var saldo := root.get_node("Creditos")
	saldo.nueva_partida()
	for ronda in range(1, 6):
		director.oleada_actual = ronda
		director.generando = true
		var cantidad: int = director.enemigos_base + (ronda - 1) * director.enemigos_por_oleada
		for i in range(cantidad):
			director._aparecer(Vector3(i * 1.5 - 9, 0, 12), i)
		await esperar()
		comprobar(director.vivos == cantidad, "oleada %d: %d bots contabilizados" % [ronda, cantidad])
		var tanques := 0
		for enemigo in director.get_children():
			enemigo.set_physics_process(false)
			if enemigo.scene_file_path.ends_with("BotTanqueV2.tscn"):
				tanques += 1
			comprobar(enemigo.vida == enemigo.vida_maxima and enemigo.velocidad <= 6.0 and enemigo.dano <= 23,
				"oleada %d: %s vida=%d dano=%d velocidad=%.2f" % [ronda, enemigo.name, enemigo.vida, enemigo.dano, enemigo.velocidad])
			var previo: int = saldo.total
			enemigo.recibir_dano(10000)
			director._on_enemigo_murio(enemigo)
			comprobar(saldo.total == previo + enemigo.recompensa, "baja recompensa una sola vez")
			enemigo.queue_free()
		comprobar(tanques == (1 if ronda >= 3 else 0), "tanque presente solo desde oleada 3")
		comprobar(director.vivos == 0, "oleada %d terminada sin contador negativo" % ronda)
		await esperar()
	director.generando = false
	director.siguiente_programada = true
	director._siguiente_oleada()
	await esperar()
	comprobar(director.jefe_generado and director.vivos == 1 and not director.terminado, "despues de cinco oleadas aparece jefe y no hay victoria prematura")
	var jefe: Node = director.get_child(0)
	jefe.recibir_dano(10000)
	director._siguiente_oleada()
	comprobar(director.terminado and director.vivos == 0, "victoria solo tras morir el jefe")
	director._siguiente_oleada()
	comprobar(director.vivos == 0, "fin de combate idempotente")
	director.queue_free()
	await esperar()


func probar_economia() -> void:
	var jugador := load("res://escenas/JugadorFPS.tscn").instantiate() as Node3D
	mundo.add_child(jugador)
	jugador.set_physics_process(false)
	var arsenal := jugador.get_node("Cabeza/Camara/Arsenal")
	arsenal.set_process(false)
	var mejoras: Node = load("res://scripts/armas/mejoras_arsenal.gd").new()
	arsenal.add_child(mejoras)
	mejoras.vincular(arsenal)
	mejoras.set_process(false)
	var saldo := root.get_node("Creditos")
	saldo.nueva_partida()
	arsenal.actual = 3
	comprobar(not mejoras.comprar_mejora() and saldo.total == 0, "compra sin fondos rechazada sin modificar saldo")
	saldo.sumar(1000)
	var base: int = arsenal.armas[3].dano
	for i in range(3):
		comprobar(mejoras.comprar_mejora(), "compra nivel %d" % (i + 1))
	comprobar(saldo.total == 650 and arsenal.armas[3].dano == roundi(base * 1.6), "tres mejoras cuestan 350 y dan +60% dano")
	comprobar(not mejoras.comprar_mejora() and saldo.total == 650, "tope de mejoras no descuenta creditos")
	comprobar(mejoras.activar_sobrecarga() and saldo.total == 625, "sobrecarga paga 25 creditos")
	comprobar(arsenal.armas[3].cadencia < mejoras.bases[3].cadencia, "sobrecarga acelera el disparo")
	comprobar(not mejoras.activar_sobrecarga() and saldo.total == 625, "sobrecarga no se acumula ni cobra dos veces")
	mejoras._process(5.1)
	comprobar(arsenal.armas[3].dano == roundi(base * 1.6) and is_equal_approx(arsenal.armas[3].cadencia, mejoras.bases[3].cadencia), "terminar sobrecarga restaura mejoras sin multiplicar cifras")
	comprobar(not mejoras.activar_sobrecarga(), "respeta enfriamiento posterior")
	mejoras._process(8.0)
	comprobar(mejoras.activar_sobrecarga(), "sobrecarga disponible despues de enfriamiento")
	jugador.queue_free()
	await esperar()
