extends Node3D

## Arsenal: cinco armas y un filtro de mensajes en la ranura 6, sin munición.
## lo que limita no son las balas sino la cadencia y saber cuál toca.
## Cuelga de la cámara, así que apunta siempre al centro de la pantalla.

signal arma_cambiada(indice: int, nombre: String)
signal golpe_confirmado(critico: bool)
## Se emite al atacar, con la dispersion de ese disparo en grados. La
## mira dinamica la usa para abrirse lo que toca segun el arma.
signal disparo(dispersion: float)
signal enemigo_abatido
signal parry_logrado

const CAPA_ENEMIGO := 2
const CAPA_MUNDO := 1

@export var escena_cuchillo_volador: PackedScene

var armas: Array[DatosArma] = []
var actual := 0
var arma_previa_filtro := 0
var espera := 0.0
var parry_activo := 0.0
var cuchillo_fuera := false
var reposo := Vector3.ZERO
var inspeccionando := false
var modelos: Array[Node3D] = []
var brazos: Node3D = null
var balanceo := 0.0

@onready var jugador: CharacterBody3D = owner as CharacterBody3D
@onready var camara: Camera3D = get_parent() as Camera3D
@onready var visor: Node3D = $Visor
@onready var destello: OmniLight3D = $Visor/Destello


func _ready() -> void:
	_crear_armas()
	if camara != null:
		brazos = camara.get_node_or_null("Brazos")
	reposo = visor.position
	destello.visible = false
	for n in ["Puno", "Cuchillo", "Pistola", "Escopeta", "Ametralladora"]:
		var m := visor.get_node_or_null(n) as Node3D
		if m != null:
			modelos.append(m)
	_mostrar_modelo()
	arma_cambiada.emit(actual, armas[actual].nombre)


func _mostrar_modelo() -> void:
	# Puno y cuchillo siguen siendo del visor; las de fuego van en la mano
	# del personaje, asi que el visor se apaga cuando toca una de esas.
	# Con los brazos de verdad puestos, las cajas de relleno solo hacen
	# falta para el cuchillo, que aun no tiene modelo. El puno es la
	# propia mano.
	var propia := brazos != null and actual != 1
	# El filtro reutiliza la pistola y su agarre como emisor de bloqueo.
	var modelo := 2 if actual == 5 else actual
	for i in range(modelos.size()):
		modelos[i].visible = (i == modelo) and not propia
	if brazos != null:
		brazos.mostrar_arma(modelo)


func _crear_armas() -> void:
	# ---------------------------------------------------------------- PUNO
	var punio := DatosArma.new()
	punio.nombre = "PUNO"
	punio.tipo = DatosArma.Tipo.CUERPO
	punio.dano = 20
	punio.cadencia = 0.33          # 60 dps, pero empuja mucho
	punio.alcance = 2.6
	punio.empuje = 14.0
	punio.multiplicador_critico = 1.5
	punio.tiene_secundario = true
	punio.dano_sec = 45
	punio.cadencia_sec = 0.9
	punio.balas_sec = 1
	punio.color = Color(0.85, 0.85, 0.9)
	armas.append(punio)

	# ------------------------------------------------------------- CUCHILLO
	var cuchillo := DatosArma.new()
	cuchillo.nombre = "CUCHILLO"
	cuchillo.tipo = DatosArma.Tipo.CUERPO
	cuchillo.dano = 40
	cuchillo.cadencia = 0.40       # 100 dps a bocajarro
	cuchillo.alcance = 3.0
	cuchillo.empuje = 5.0
	cuchillo.multiplicador_critico = 2.5
	cuchillo.puede_parry = true
	cuchillo.puede_lanzar = true
	cuchillo.dano_lanzado = 70
	cuchillo.critico_lanzado = 2.5  # 175 a la cabeza: mata de un tiro
	cuchillo.color = Color(0.6, 0.95, 1.0)
	armas.append(cuchillo)

	# -------------------------------------------------------------- PISTOLA
	var pistola := DatosArma.new()
	pistola.nombre = "PISTOLA"
	pistola.dano = 28
	pistola.cadencia = 0.22        # 127 dps
	pistola.dispersion = 0.6
	pistola.alcance = 120.0
	pistola.multiplicador_critico = 2.0
	pistola.tiene_secundario = true
	pistola.dano_sec = 14
	pistola.cadencia_sec = 0.6
	pistola.balas_sec = 5
	pistola.dispersion_sec = 9.0
	pistola.color = Color(1.0, 0.85, 0.35)
	armas.append(pistola)

	# -------------------------------------------------------------- ESCOPETA
	var escopeta := DatosArma.new()
	escopeta.nombre = "ESCOPETA"
	escopeta.dano = 11
	escopeta.balas = 10            # 110 a quemarropa
	escopeta.cadencia = 0.85       # 129 dps si no fallas
	escopeta.dispersion = 7.5
	escopeta.alcance = 32.0
	escopeta.caida_por_metro = 0.45
	escopeta.empuje = 7.0
	escopeta.multiplicador_critico = 2.0
	# Clic derecho: un proyectil unico mas preciso, util a media distancia.
	escopeta.tiene_secundario = true
	escopeta.dano_sec = 60
	escopeta.cadencia_sec = 1.1
	escopeta.balas_sec = 1
	escopeta.dispersion_sec = 0.7
	escopeta.color = Color(1.0, 0.45, 0.2)
	armas.append(escopeta)

	# --------------------------------------------------------- AMETRALLADORA
	var ametralladora := DatosArma.new()
	ametralladora.nombre = "AMETRALLADORA"
	ametralladora.dano = 9
	ametralladora.cadencia = 0.075  # 800 rpm, 120 dps
	ametralladora.dispersion = 2.0
	ametralladora.alcance = 90.0
	ametralladora.automatica = true
	ametralladora.multiplicador_critico = 2.0
	ametralladora.color = Color(0.5, 1.0, 0.6)
	armas.append(ametralladora)

	var filtro := DatosArma.new()
	filtro.nombre = "FILTRO ANTIPHISHING"
	filtro.defensa = &"antiphishing"
	filtro.dano = 0  # Resuelve decisiones; no daña a enemigos convencionales.
	filtro.cadencia = 0.35
	filtro.dispersion = 0.0
	filtro.alcance = 120.0
	filtro.color = Color(0.55, 0.75, 0.85)
	armas.append(filtro)


func _process(p: float) -> void:
	espera = maxf(0.0, espera - p)
	parry_activo = maxf(0.0, parry_activo - p)
	_cambiar_arma()
	if Input.is_action_just_pressed("inspeccionar"):
		if brazos != null:
			brazos.inspeccionar()
		else:
			_inspeccionar()
	if Input.is_action_just_pressed("recargar") and brazos != null:
		brazos.recargar()
	if inspeccionando or (brazos != null and brazos.ocupado()):
		return
	_disparar()
	_retroceso_visual(p)


# -------------------------------------------------------------- inspeccionar
func _inspeccionar() -> void:
	## Con T el personaje se mira el arma: la levanta, la gira y la baja.
	## Puro adorno, pero es lo que hace que un arma se sienta tuya.
	if inspeccionando:
		return
	inspeccionando = true
	var t := create_tween().set_trans(Tween.TRANS_CUBIC)
	# levantarla y acercarla a la cara
	t.tween_property(visor, "position", reposo + Vector3(-0.1, 0.08, 0.14), 0.3) \
		.set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(visor, "rotation", Vector3(0.25, -0.5, 0.35), 0.3) \
		.set_ease(Tween.EASE_OUT)
	# girarla para ver el otro lado
	t.tween_property(visor, "rotation", Vector3(-0.15, 0.9, -0.5), 0.45)
	t.tween_interval(0.12)
	# devolverla a su sitio
	t.tween_property(visor, "position", reposo, 0.32).set_ease(Tween.EASE_IN_OUT)
	t.parallel().tween_property(visor, "rotation", Vector3.ZERO, 0.32) \
		.set_ease(Tween.EASE_IN_OUT)
	await t.finished
	inspeccionando = false


# ------------------------------------------------------------------ cambio
func _cambiar_arma() -> void:
	# KEY_6 evita modificar el InputMap compartido del equipo.
	if Input.is_physical_key_pressed(KEY_6):
		_seleccionar(5)
		return
	for i in range(5):
		if Input.is_action_just_pressed("arma_%d" % (i + 1)):
			_seleccionar(i)
			return
	if Input.is_action_just_pressed("arma_sig"):
		_seleccionar((actual + 1) % armas.size())
	elif Input.is_action_just_pressed("arma_ant"):
		_seleccionar((actual - 1 + armas.size()) % armas.size())


func _seleccionar(i: int) -> void:
	if i == actual:
		return
	if i == 5:
		arma_previa_filtro = actual
	actual = i
	preload("res://scripts/audio/sonido_juego.gd").emitir(self, "cambio_arma")
	espera = maxf(espera, 0.15)
	visor.position.z = reposo.z + 0.22
	_mostrar_modelo()
	arma_cambiada.emit(actual, armas[actual].nombre)


# ------------------------------------------------------------------ disparo
func _disparar() -> void:
	if jugador.vida <= 0 or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	var a := armas[actual]
	var encuentro := get_tree().get_first_node_in_group("encuentro_phishing")
	var analisis: bool = is_instance_valid(encuentro) and not encuentro.muerto and not encuentro.cancelado

	if a.puede_lanzar and Input.is_action_just_pressed("lanzar") and not cuchillo_fuera:
		_lanzar_cuchillo(a)
		return

	if not analisis and a.puede_parry and Input.is_action_just_pressed("atacar_fuerte"):
		parry_activo = 0.28
		parry_logrado.emit()
		return

	if espera > 0.0:
		return

	var principal := Input.is_action_pressed("atacar") if a.automatica else Input.is_action_just_pressed("atacar")
	if principal:
		espera = a.cadencia
		_golpe_visual()
		disparo.emit(a.dispersion)
		if a.tipo == DatosArma.Tipo.CUERPO:
			_golpe_cuerpo(a, a.dano)
		else:
			_disparo_hitscan(a, a.dano, a.balas, a.dispersion)
		return

	if not analisis and a.tiene_secundario and Input.is_action_just_pressed("atacar_fuerte"):
		espera = a.cadencia_sec
		_golpe_visual()
		disparo.emit(a.dispersion_sec)
		if a.tipo == DatosArma.Tipo.CUERPO:
			_golpe_cuerpo(a, a.dano_sec)
		else:
			_disparo_hitscan(a, a.dano_sec, a.balas_sec, a.dispersion_sec)


func _disparo_hitscan(a: DatosArma, dano: int, balas: int, dispersion: float) -> void:
	var tono := 0.80 if actual == 3 else (1.22 if actual == 4 else 1.05)
	preload("res://scripts/audio/sonido_juego.gd").emitir(self, "disparo", tono)
	var espacio := get_world_3d().direct_space_state
	var origen := camara.global_position
	var base := -camara.global_transform.basis.z
	for i in range(balas):
		var dir := base
		if dispersion > 0.0:
			dir = _desviar(base, dispersion)
		var consulta := PhysicsRayQueryParameters3D.create(origen, origen + dir * a.alcance)
		consulta.collision_mask = CAPA_ENEMIGO | CAPA_MUNDO
		consulta.collide_with_areas = true
		consulta.exclude = [jugador.get_rid()]
		var golpe := espacio.intersect_ray(consulta)
		if golpe.is_empty():
			continue
		var distancia := origen.distance_to(golpe.position)
		var final := dano
		if a.caida_por_metro > 0.0:
			final = int(maxf(1.0, dano - a.caida_por_metro * distancia))
		_aplicar(golpe, final, a, dir)
		if a.defensa == &"antiphishing":
			_trazo_filtro(origen + camara.global_basis.x * 0.2 - camara.global_basis.y * 0.15, golpe.position)


func _golpe_cuerpo(a: DatosArma, dano: int) -> void:
	preload("res://scripts/audio/sonido_juego.gd").emitir(self, "golpe", randf_range(0.9, 1.1))
	var espacio := get_world_3d().direct_space_state
	var origen := camara.global_position
	var dir := -camara.global_transform.basis.z
	var consulta := PhysicsRayQueryParameters3D.create(origen, origen + dir * a.alcance)
	consulta.collision_mask = CAPA_ENEMIGO | CAPA_MUNDO
	consulta.collide_with_areas = true
	consulta.exclude = [jugador.get_rid()]
	var golpe := espacio.intersect_ray(consulta)
	if golpe.is_empty():
		return
	_aplicar(golpe, dano, a, dir)


func _aplicar(golpe: Dictionary, dano: int, a: DatosArma, dir: Vector3) -> void:
	var tocado = golpe.get("collider")
	if tocado == null:
		return
	var critico := false
	var objetivo = tocado
	if tocado.is_in_group("cabeza"):
		critico = true
		objetivo = tocado.get_parent()
		dano = int(dano * a.multiplicador_critico)
	if objetivo != null and objetivo.has_method("recibir_defensa"):
		var resultado: int = objetivo.recibir_defensa(a.defensa)
		if resultado == 2:
			enemigo_abatido.emit()
		elif resultado == 1:
			golpe_confirmado.emit(false)
		return
	if a.defensa != &"":
		return
	if objetivo != null and objetivo.has_method("recibir_dano"):
		var vivo_antes: bool = not objetivo.get("muerto") if objetivo.has_method("get") else true
		objetivo.recibir_dano(dano, dir * a.empuje)
		if vivo_antes and objetivo.get("muerto") == true:
			enemigo_abatido.emit()
		else:
			golpe_confirmado.emit(critico)


func _trazo_filtro(desde: Vector3, hasta: Vector3) -> void:
	var trazo := MeshInstance3D.new()
	var malla := CylinderMesh.new()
	malla.top_radius = 0.012
	malla.bottom_radius = 0.012
	malla.height = desde.distance_to(hasta)
	trazo.mesh = malla
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.55, 0.75, 0.85)
	trazo.material_override = material
	get_tree().current_scene.add_child(trazo)
	trazo.global_position = (desde + hasta) * 0.5
	trazo.quaternion = Quaternion(Vector3.UP, (hasta - desde).normalized())
	await get_tree().create_timer(0.12, false, false, true).timeout
	if is_instance_valid(trazo):
		trazo.queue_free()


func _desviar(base: Vector3, grados: float) -> Vector3:
	var r := deg_to_rad(grados)
	var ejex := camara.global_transform.basis.x
	var ejey := camara.global_transform.basis.y
	return (base + ejex * randf_range(-r, r) + ejey * randf_range(-r, r)).normalized()


# ----------------------------------------------------------------- cuchillo
func _lanzar_cuchillo(a: DatosArma) -> void:
	if escena_cuchillo_volador == null:
		return
	cuchillo_fuera = true
	preload("res://scripts/audio/sonido_juego.gd").emitir(self, "golpe", 1.15)
	espera = 0.3
	var c := escena_cuchillo_volador.instantiate()
	get_tree().current_scene.add_child(c)
	c.global_position = camara.global_position - camara.global_transform.basis.z * 0.8
	c.lanzar(-camara.global_transform.basis.z, a.dano_lanzado, a.critico_lanzado, self)


func cuchillo_recuperado() -> void:
	cuchillo_fuera = false


func esta_en_parry() -> bool:
	return parry_activo > 0.0


# ------------------------------------------------------------------ visual
func _golpe_visual() -> void:
	if brazos != null:
		brazos.patada()
	visor.position.z = reposo.z + 0.16
	visor.rotation.x = 0.12
	destello.light_color = armas[actual].color
	destello.visible = armas[actual].tipo != DatosArma.Tipo.CUERPO
	await get_tree().create_timer(0.045).timeout
	if is_inside_tree():
		destello.visible = false


func _retroceso_visual(p: float) -> void:
	## El arma vuelve a su sitio y se bambolea segun lo rapido que vayas.
	var v := 0.0
	if jugador != null and jugador.has_method("velocidad_plana"):
		v = jugador.velocidad_plana()
	balanceo += p * (6.0 + v * 0.6)
	var bob := Vector3(sin(balanceo) * 0.012, absf(cos(balanceo)) * 0.009, 0.0) * minf(v / 11.0, 1.4)
	visor.position.x = lerpf(visor.position.x, reposo.x + bob.x, 12.0 * p)
	visor.position.y = lerpf(visor.position.y, reposo.y + bob.y, 12.0 * p)
	visor.position.z = lerpf(visor.position.z, reposo.z, 14.0 * p)
	visor.rotation.x = lerpf(visor.rotation.x, 0.0, 14.0 * p)
