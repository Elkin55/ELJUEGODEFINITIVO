extends Node

var fallos := 0
var pruebas := 0

func _ready() -> void:
	call_deferred("_probar")

func comprobar(condicion: bool, mensaje: String) -> void:
	pruebas += 1
	print(("OK: " if condicion else "FALLO: ") + mensaje)
	if not condicion:
		fallos += 1

func _probar() -> void:
	var sala: Node = load("res://escenas/Nivel_Sala.tscn").instantiate()
	get_tree().root.add_child(sala)
	get_tree().current_scene = sala
	var gestor: Node = sala.get_node("GestorPaquetes")
	gestor.set_process(false)
	for i in range(240):
		await get_tree().physics_frame
		if is_instance_valid(gestor._navegacion) and gestor._navegacion.lista:
			break
	gestor._desplegar_enemigo_alerta()
	var bot: Node = get_tree().get_first_node_in_group("enemigos")
	var jugador: Node = sala.get_node("Jugador")
	bot.set_physics_process(false)
	bot.global_position = jugador.global_position + Vector3(0, 0, -1.6)
	Input.action_press("mover_adelante")
	await get_tree().create_timer(0.4).timeout
	Input.action_release("mover_adelante")
	await get_tree().physics_frame
	await get_tree().physics_frame
	var indicador: Node = bot.get_node("VidaBotSala")
	var texto: Label3D = indicador.get_node("Cantidad")
	comprobar(indicador.visible and texto.text == "60 / 60", "el bot generado en Sala muestra su vida inicial")
	Input.action_press("atacar")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release("atacar")
	await get_tree().create_timer(0.5).timeout
	comprobar(bot.vida == 42 and texto.text == "42 / 60", "un golpe real reduce y actualiza la vida visible")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var imagen: Image = indicador.get_node("Barra").texture.get_image()
		comprobar(imagen.get_pixel(170, 12).g > 0.5 and imagen.get_pixel(200, 12).g < 0.2, "el relleno representa el setenta por ciento de vida")
		get_viewport().get_texture().get_image().save_png("user://vida_bot_sala.png")
		print("CAPTURA: ", ProjectSettings.globalize_path("user://vida_bot_sala.png"))
	bot.recibir_dano(27)
	comprobar(texto.text == "15 / 60" and texto.modulate.r > texto.modulate.g, "la vida baja se identifica en rojo")
	bot.recibir_dano(0)
	comprobar(texto.text == "15 / 60", "un golpe sin dano no cambia la vida")
	bot.recibir_dano(100)
	comprobar(bot.muerto and not indicador.visible, "la barra desaparece al morir")
	await get_tree().create_timer(2.7).timeout
	jugador.position = Vector3(-7, 0.2, 3)
	jugador.velocity = Vector3.ZERO
	var bot_activo: Node = load("res://escenas/Enemigo.tscn").instantiate()
	bot_activo.position = jugador.global_position + Vector3(3.0, 0, 0)
	sala.add_child(bot_activo)
	Input.action_press("mover_der")
	for i in range(180):
		await get_tree().physics_frame
		if jugador.global_position.distance_to(bot_activo.global_position) <= 2.2:
			break
	Input.action_release("mover_der")
	var vida_antes: int = bot_activo.vida
	Input.action_press("atacar")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release("atacar")
	await get_tree().create_timer(0.3).timeout
	comprobar(bot_activo.vida == vida_antes - jugador.dano_golpe, "caminar y hacer clic tambien dana a un bot con su IA activa")
	comprobar(bot_activo.get_node("VidaBotSala/Cantidad").text == "%d / %d" % [bot_activo.vida, bot_activo.vida_maxima], "la barra sigue el dano durante el combate activo")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://bot_sala_combate_activo.png")
	bot_activo.recibir_dano(1000)
	await get_tree().create_timer(2.7).timeout
	get_tree().current_scene = self
	sala.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("VIDA BOT SALA: %d comprobaciones, %d fallos" % [pruebas, fallos])
	get_tree().quit(1 if fallos else 0)
