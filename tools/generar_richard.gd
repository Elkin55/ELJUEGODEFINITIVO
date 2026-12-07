extends SceneTree
## Construye y guarda con la API de Godot: no editar texto .tscn manualmente.
const CARPETA := "res://escenas/richard/"


func _initialize() -> void:
	call_deferred("generar")


func generar() -> void:
	DirAccess.make_dir_recursive_absolute(CARPETA)
	for tipo in ["Killer", "Tirador", "Tanque"]:
		var bot := load("res://escenas/Enemigo_%s.tscn" % tipo).instantiate() as CharacterBody3D
		bot.name = "Bot" + tipo + "V2"
		_cambiar_script(bot, "res://scripts/ia/enemigo_tactico.gd")
		bot.collision_layer = 2
		bot.collision_mask = 3
		bot.floor_snap_length = 0.35
		if tipo == "Killer":
			bot.vida_maxima = 90
			bot.velocidad = 5.2
			bot.dano = 10
			bot.cadencia = 1.8
		elif tipo == "Tirador":
			bot.vida_maxima = 75
			bot.velocidad = 4.0
			bot.dano = 9
			bot.usar_cobertura = true
			bot.altura_objetivo = 1.9
			bot.recompensa = 25
		else:
			bot.vida_maxima = 220
			bot.velocidad = 3.2
			bot.dano = 18
			bot.recompensa = 40
		_preparar_bot(bot)
		_normalizar_modelo(bot)
		_guardar(bot, CARPETA + "Bot%sV2.tscn" % tipo)
		bot.free()
	var jefe := load(CARPETA + "BotTanqueV2.tscn").instantiate() as CharacterBody3D
	jefe.name = "JefeMalware"
	_cambiar_script(jefe, "res://scripts/ia/jefe_malware.gd")
	jefe.vida_maxima = 900
	jefe.velocidad = 3.6
	jefe.dano = 18
	jefe.cadencia = 3.2
	jefe.dispara = true
	jefe.distancia_golpe = 18.0
	jefe.distancia_minima = 5.0
	jefe.altura_objetivo = 2.4
	jefe.recompensa = 200
	jefe.umbral_interrupcion = 60
	jefe.color_neon = Color(0.85, 0.08, 1.0)
	jefe.proyectil = load("res://escenas/ProyectilEnemigo.tscn")
	var torso_jefe := jefe.get_node("Colision") as CollisionShape3D
	torso_jefe.shape = torso_jefe.shape.duplicate()
	torso_jefe.shape.height = 2.4 * 0.82
	torso_jefe.shape.radius = 0.58
	torso_jefe.position.y = torso_jefe.shape.height * 0.5
	var craneo_jefe := jefe.get_node("Cabeza/Forma") as CollisionShape3D
	craneo_jefe.shape = craneo_jefe.shape.duplicate()
	craneo_jefe.shape.radius = 0.4
	craneo_jefe.position.y = 2.4 * 0.89
	_normalizar_modelo(jefe)
	var zona := Area3D.new()
	zona.name = "ZonaPulso"
	zona.collision_layer = 0
	zona.collision_mask = 1
	_agregar(jefe, zona, jefe)
	zona.body_entered.connect(Callable(jefe, "_on_entra_pulso"), CONNECT_PERSIST)
	zona.body_exited.connect(Callable(jefe, "_on_sale_pulso"), CONNECT_PERSIST)
	var forma := CollisionShape3D.new()
	forma.name = "Forma"
	var cilindro := CylinderShape3D.new()
	cilindro.radius = 5.0
	cilindro.height = 2.0
	forma.shape = cilindro
	forma.position.y = 1.0
	_agregar(zona, forma, jefe)
	var aviso := MeshInstance3D.new()
	aviso.name = "AvisoPulso"
	var anillo := TorusMesh.new()
	anillo.inner_radius = 4.8
	anillo.outer_radius = 5.0
	aviso.mesh = anillo
	aviso.position.y = 0.1
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1, 0.1, 0.25)
	material.emission_enabled = true
	material.emission = Color(1, 0.03, 0.1)
	material.emission_energy_multiplier = 2.0
	aviso.material_override = material
	aviso.visible = false
	_agregar(jefe, aviso, jefe)
	_guardar(jefe, CARPETA + "JefeMalware.tscn")
	jefe.free()
	# Instancia el nivel oficial como subescena; los overrides viven en este archivo.
	var arena := load("res://escenas/Nivel_Arena.tscn").instantiate() as Node3D
	arena.name = "NivelRichardIA"
	arena.get_node("Jugador").collision_mask = 3
	var director := arena.get_node("Oleadas")
	director.set_script(load("res://scripts/ia/director_richard.gd"))
	director.escena_enemigo = load(CARPETA + "BotKillerV2.tscn")
	director.escena_tirador = load(CARPETA + "BotTiradorV2.tscn")
	director.escena_tanque = load(CARPETA + "BotTanqueV2.tscn")
	director.escena_jefe = load(CARPETA + "JefeMalware.tscn")
	var nav := Node3D.new()
	nav.name = "NavegacionPruebas"
	nav.set_script(load("res://scripts/ia/navegacion_pruebas.gd"))
	_agregar(arena, nav, arena)
	var hud := CanvasLayer.new()
	hud.name = "HudRichard"
	hud.set_script(load("res://scripts/ia/hud_richard.gd"))
	_agregar(arena, hud, arena)
	_guardar(arena, CARPETA + "Nivel_Richard_IA.tscn")
	arena.free()
	print("[Richard] Escenas guardadas por Godot")
	quit()


func _preparar_bot(bot: CharacterBody3D) -> void:
	# Capsula de torso y esfera de cabeza separadas: la capsula no tapa el critico.
	var colision := bot.get_node("Colision") as CollisionShape3D
	colision.shape = colision.shape.duplicate()
	colision.shape.height = bot.altura_objetivo * 0.82
	colision.position.y = colision.shape.height * 0.5
	var cabeza := bot.get_node("Cabeza/Forma") as CollisionShape3D
	cabeza.position.y = bot.altura_objetivo * 0.89
	var agente := NavigationAgent3D.new()
	agente.name = "NavigationAgent3D"
	agente.radius = colision.shape.radius
	agente.height = bot.altura_objetivo
	_agregar(bot, agente, bot)
	agente.link_reached.connect(Callable(bot, "_on_enlace"), CONNECT_PERSIST)
	var reproductor := AnimationPlayer.new()
	reproductor.name = "AnimationPlayer"
	_agregar(bot, reproductor, bot)
	var biblioteca := AnimationLibrary.new()
	for estado in ["Idle", "Correr", "Atacar", "Impacto", "Cubrirse", "Muerte"]:
		var clip := Animation.new()
		clip.length = 0.6
		clip.loop_mode = Animation.LOOP_LINEAR if estado in ["Idle", "Correr", "Cubrirse"] else Animation.LOOP_NONE
		var pos := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
		var rot := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
		match estado:
			"Idle": pos[1] = Vector3(0, 0.015, 0)
			"Correr":
				pos[1] = Vector3(0, 0.07, 0)
				rot[0].z = -0.035
				rot[1].z = 0.035
				rot[2].z = -0.035
			"Atacar":
				pos[1] = Vector3(0, 0, 0.2)
				rot[1].x = -0.18
			"Impacto": rot[1].x = 0.22
			"Cubrirse": rot = [Vector3(0.1, 0, 0), Vector3(0.13, 0, 0), Vector3(0.1, 0, 0)]
			"Muerte":
				pos[2] = Vector3(0, -0.2, 0)
				rot[2].x = 1.5
		# Rotacion Y pertenece al seguimiento del objetivo, no a la animacion.
		for propiedad in ["position", "rotation:x", "rotation:z"]:
			var pista := clip.add_track(Animation.TYPE_VALUE)
			clip.track_set_path(pista, NodePath("Modelo:" + propiedad))
			for i in range(3):
				var valor: Variant = pos[i]
				if propiedad == "rotation:x":
					valor = rot[i].x
				elif propiedad == "rotation:z":
					valor = rot[i].z
				clip.track_insert_key(pista, i * 0.3, valor)
		biblioteca.add_animation(estado, clip)
	reproductor.add_animation_library("", biblioteca)


func _agregar(padre: Node, hijo: Node, propietario: Node) -> void:
	padre.add_child(hijo)
	hijo.owner = propietario


func _cambiar_script(nodo: Node, ruta: String) -> void:
	# set_script restablece los exports. Conservar los arquetipos de v1 al extenderlos.
	var valores := {}
	for propiedad in nodo.get_property_list():
		if propiedad.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and propiedad.usage & PROPERTY_USAGE_STORAGE:
			valores[propiedad.name] = nodo.get(propiedad.name)
	nodo.set_script(load(ruta))
	for propiedad in valores:
		nodo.set(propiedad, valores[propiedad])


func _normalizar_modelo(bot: Node3D) -> void:
	var modelo := bot.get_node("Modelo") as Node3D
	var caja := AABB()
	var primera := true
	for malla in modelo.find_children("*", "MeshInstance3D", true, false):
		var transformacion: Transform3D = malla.transform
		var padre: Node = malla.get_parent()
		while padre != modelo:
			if padre is Node3D:
				transformacion = padre.transform * transformacion
			padre = padre.get_parent()
		var limites: AABB = transformacion * malla.get_aabb()
		caja = limites if primera else caja.merge(limites)
		primera = false
	if primera or caja.size.y < 0.01:
		return
	var factor: float = bot.altura_objetivo / caja.size.y
	var contenido := modelo.get_node("Malla") as Node3D
	contenido.scale *= factor
	contenido.position = (contenido.position - Vector3(caja.get_center().x, caja.position.y, caja.get_center().z)) * factor
	# La cabeza del Tanque se proyecta hacia delante; una esfera en (0,y,0)
	# alcanzaba el hombro. Usar el centro entre los huesos Head y HeadTop_End.
	for esqueleto in modelo.find_children("*", "Skeleton3D", true, false):
		var cabeza: int = esqueleto.find_bone("mixamorig_Head")
		var punta: int = esqueleto.find_bone("mixamorig_HeadTop_End")
		if cabeza < 0 or punta < 0:
			continue
		var transformacion: Transform3D = esqueleto.transform
		var padre: Node = esqueleto.get_parent()
		while padre != modelo:
			if padre is Node3D:
				transformacion = padre.transform * transformacion
			padre = padre.get_parent()
		var centro: Vector3 = esqueleto.get_bone_global_rest(cabeza).origin.lerp(esqueleto.get_bone_global_rest(punta).origin, 0.6)
		bot.get_node("Cabeza/Forma").position = transformacion * centro
		break


func _guardar(nodo: Node, ruta: String) -> void:
	var escena := PackedScene.new()
	assert(escena.pack(nodo) == OK)
	assert(ResourceSaver.save(escena, ruta) == OK)
