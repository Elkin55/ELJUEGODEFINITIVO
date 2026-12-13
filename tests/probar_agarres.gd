extends SceneTree
## Godot --headless --path . --script tests/probar_agarres.gd
## Omitir --headless y agregar -- --capturas para generar evidencias de la arena.

var comprobaciones := 0
var fallos: Array[String] = []
var max_error_apoyo := 0.0
var brazos: Node3D
var capturas := false
const DESTINO := "res://docs/evidencias_agarres"

func comprobar(condicion: bool, mensaje: String) -> void:
	comprobaciones += 1
	if not condicion:
		fallos.append(mensaje)
		push_error(mensaje)

func _initialize() -> void:
	capturas = "--capturas" in OS.get_cmdline_user_args()
	call_deferred("probar")

func verificar_apoyo() -> void:
	var s: Skeleton3D = brazos.esqueleto
	var esperado: Transform3D = brazos.soporte.global_transform * brazos._pose_autorada().anclaje_apoyo
	var real: Transform3D = s.global_transform * s.get_bone_global_pose(s.find_bone("hand.L"))
	max_error_apoyo = maxf(max_error_apoyo, real.origin.distance_to(esperado.origin))

func probar() -> void:
	root.size = Vector2i(1600,900)
	var nivel: Node3D
	var jugador: CharacterBody3D
	if capturas:
		nivel = load("res://escenas/Nivel_Arena.tscn").instantiate()
		nivel.get_node("Oleadas").inicio_automatico = false
		jugador = nivel.get_node("Jugador")
	else:
		nivel = Node3D.new()
		jugador = load("res://escenas/JugadorFPS.tscn").instantiate()
		nivel.add_child(jugador)
	root.add_child(nivel)
	current_scene = nivel
	await process_frame
	for nodo in jugador.find_children("*", "", true, false):
		nodo.set_process(false)
		nodo.set_physics_process(false)
	jugador.set_process(false)
	jugador.set_physics_process(false)
	jugador.set_process_unhandled_input(false)
	brazos = jugador.get_node("Cabeza/Camara/Brazos")
	var arsenal: Node3D = jugador.get_node("Cabeza/Camara/Arsenal")
	var s: Skeleton3D = brazos.esqueleto
	comprobar(brazos.poses_autoradas.size() == 5, "Deben cargar las cinco poses de Blender")
	var visibles := Rect2(Vector2.ZERO, Vector2(root.size))
	for i in [0,1,2,3,4,2,3,1,4,0,5]:
		arsenal._seleccionar(i)
		for cuadro in 120:
			brazos._process(1.0/60.0)
			if brazos.dos_manos:
				verificar_apoyo()
		comprobar(brazos.arma_actual == (2 if i == 5 else i), "Selección incorrecta de arma %d" % i)
		var mano: Vector3 = (s.global_transform * s.get_bone_global_pose(s.find_bone("hand.R"))).origin
		var camara: Camera3D = jugador.get_node("Cabeza/Camara")
		comprobar(not camara.is_position_behind(mano) and visibles.has_point(camara.unproject_position(mano)),
			"La mano derecha debe permanecer dentro de la cámara: %d" % i)
		if brazos.dos_manos:
			comprobar(s.get_bone_pose_scale(s.find_bone("upper_arm.L")).is_equal_approx(Vector3.ONE),
				"La segunda mano debe restaurarse al cambiar desde un arma de una mano")
		if capturas and i <= 5:
			await process_frame
			await RenderingServer.frame_post_draw
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DESTINO))
			root.get_texture().get_image().save_png(DESTINO.path_join("%02d_%s.png" % [i, ["puno","cuchillo","pistola","escopeta","ametralladora","filtro"][i]]))
	comprobar(max_error_apoyo < 0.002, "Error de apoyo superior a 2 mm: %.6f" % max_error_apoyo)
	# El anclaje debe permanecer unido durante retroceso y balanceo reales.
	for i in [3,4]:
		arsenal._seleccionar(i)
		brazos.atacar()
		brazos.avisar_raton(Vector2(3,-2))
		for cuadro in 90:
			brazos._process(1.0/60.0)
			verificar_apoyo()
	comprobar(max_error_apoyo < 0.002, "La mano de apoyo se separa durante el retroceso")
	arsenal._seleccionar(0)
	brazos.turno_izq = false
	var anteriores := get_processed_tweens()
	brazos.atacar()
	var golpe: Tween
	for nuevo in get_processed_tweens():
		if nuevo not in anteriores:
			golpe = nuevo
	golpe.pause()
	golpe.custom_step(0.07)
	comprobar(brazos.golpe_der > 0.2, "Primer golpe con mano derecha")
	golpe.custom_step(0.30)
	anteriores = get_processed_tweens()
	brazos.atacar()
	for nuevo in get_processed_tweens():
		if nuevo not in anteriores:
			golpe = nuevo
	golpe.pause()
	golpe.custom_step(0.07)
	comprobar(brazos.golpe_izq > 0.2, "Segundo golpe con mano izquierda")
	golpe.custom_step(0.30)
	comprobar(is_zero_approx(brazos.golpe_der) and is_zero_approx(brazos.golpe_izq), "Los golpes regresan a guardia")
	arsenal._seleccionar(2)
	await brazos.recargar()
	comprobar(not brazos.recargando, "La recarga libera el control")
	await brazos.inspeccionar()
	comprobar(not brazos.recargando, "La inspección libera el control")
	var resumen := {"comprobaciones":comprobaciones,"fallos":fallos,"error_maximo_apoyo_m":max_error_apoyo}
	print("RESULTADO_AGARRES ",JSON.stringify(resumen))
	if capturas:
		FileAccess.open(DESTINO.path_join("verificacion.json"), FileAccess.WRITE).store_string(JSON.stringify(resumen,"\t"))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	nivel.queue_free()
	await process_frame
	await process_frame
	quit(0 if fallos.is_empty() else 1)
