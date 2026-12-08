extends CharacterBody3D

## Jugador hack and slash. Movimiento rapido con inercia, dash con cargas
## y combo de tres golpes, al estilo de ULTRAKILL: casi nunca estas quieto.

signal vida_cambiada(actual: int, maxima: int)
signal combo_cambiado(golpes: int)
signal murio

# --- movimiento ---
@export_group("Movimiento")
@export var velocidad := 9.5
@export var aceleracion := 70.0
@export var friccion := 55.0
@export var control_aire := 0.45
@export var fuerza_salto := 7.0
@export var gravedad := 26.0
@export var giro_suavizado := 16.0

# --- dash ---
@export_group("Dash")
@export var dash_velocidad := 30.0
@export var dash_duracion := 0.15
@export var dash_recarga := 0.9
@export var dash_cargas_max := 3

# --- combate ---
@export_group("Combate")
@export var vida_maxima := 150
@export var dano_golpe := 18
@export var dano_fuerte := 42
@export var ventana_combo := 0.55
@export var empuje_golpe := 4.5

# --- paquetes ---
@export_group("Paquetes")
@export var radio_agarre := 2.6
@export_range(0.05, 0.4) var mezcla_paquetes: float = 0.16
@export_range(0.5, 2.0) var velocidad_interaccion: float = 1.3

@onready var modelo: Node3D = $Modelo
@onready var anim: AnimationPlayer = $Modelo/AnimationPlayer
@onready var pivote_camara: Node3D = $PivoteCamara
@onready var brazo: SpringArm3D = $PivoteCamara/Brazo
@onready var zona_golpe: Area3D = $Modelo/ZonaGolpe
@onready var forma_golpe: CollisionShape3D = $Modelo/ZonaGolpe/Forma

var vida: int
var dash_cargas: float
var dash_restante := 0.0
var dash_direccion := Vector3.ZERO
var invulnerable := 0.0

var _version_ataque: int = 0
var atacando := false
var combo := 0
var combo_reloj := 0.0
var encadenar := false
var paquete_cargado: Node3D = null
var interaccion_restante: float = 0.0
var impacto_restante: float = 0.0

const COMBO_ANIMS := ["Accionar", "Agarrar", "Extintor"]


func _ready() -> void:
	add_to_group("jugador")
	vida = vida_maxima
	dash_cargas = dash_cargas_max
	preload("res://scripts/audio/sonido_juego.gd").iniciar(self, "sala")
	forma_golpe.disabled = true
	for nombre in ["Idle", "Correr", "CargarIdle", "CorrerCargando"]:
		if anim.has_animation(nombre):
			anim.get_animation(nombre).loop_mode = Animation.LOOP_LINEAR
	brazo.add_excluded_object(get_rid())
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	vida_cambiada.emit(vida, vida_maxima)
	if anim.has_animation("Idle"):
		anim.play("Idle")


func _unhandled_input(evento: InputEvent) -> void:
	if evento is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		pivote_camara.mirar(evento.relative)
	elif evento.is_action_pressed("liberar_raton"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif evento is InputEventMouseButton and evento.pressed and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif evento is InputEventKey and evento.pressed and not evento.echo and evento.keycode == KEY_E:
		_interactuar_paquete()


func _physics_process(paso: float) -> void:
	_recargar_dash(paso)
	invulnerable = maxf(0.0, invulnerable - paso)
	impacto_restante = maxf(0.0, impacto_restante - paso)
	var terminando := interaccion_restante > 0.0
	interaccion_restante = maxf(0.0, interaccion_restante - paso)
	if terminando and interaccion_restante == 0.0:
		_intentar_entrega_automatica()

	if combo_reloj > 0.0:
		combo_reloj -= paso
		if combo_reloj <= 0.0 and not atacando:
			combo = 0
			combo_cambiado.emit(combo)

	if dash_restante > 0.0:
		_mover_dash(paso)
		return

	_leer_ataques()
	_mover(paso)
	_animar()


# ---------------------------------------------------------------- movimiento
func _direccion_deseada() -> Vector3:
	var eje := Input.get_vector("mover_izq", "mover_der", "mover_adelante", "mover_atras")
	if eje == Vector2.ZERO:
		return Vector3.ZERO
	var base := pivote_camara.global_transform.basis
	var adelante := -base.z
	var derecha := base.x
	adelante.y = 0.0
	derecha.y = 0.0
	return (derecha * eje.x - adelante * eje.y).normalized()


func _mover(paso: float) -> void:
	var dir := _direccion_deseada()

	if not is_on_floor():
		velocity.y -= gravedad * paso
	elif Input.is_action_just_pressed("saltar"):
		velocity.y = fuerza_salto

	if Input.is_action_just_pressed("dash") and dash_cargas >= 1.0 and interaccion_restante <= 0.0 and impacto_restante <= 0.0:
		_iniciar_dash(dir)
		return

	var plano := Vector3(velocity.x, 0.0, velocity.z)
	var factor := 1.0 if is_on_floor() else control_aire
	if dir != Vector3.ZERO:
		plano = plano.move_toward(dir * velocidad, aceleracion * factor * paso)
		_mirar_hacia(dir, paso)
	else:
		plano = plano.move_toward(Vector3.ZERO, friccion * factor * paso)

	velocity.x = plano.x
	velocity.z = plano.z
	move_and_slide()


func _mirar_hacia(dir: Vector3, paso: float) -> void:
	var objetivo := atan2(dir.x, dir.z)
	modelo.rotation.y = lerp_angle(modelo.rotation.y, objetivo, giro_suavizado * paso)


# ---------------------------------------------------------------------- dash
func _recargar_dash(paso: float) -> void:
	if dash_cargas < dash_cargas_max:
		dash_cargas = minf(dash_cargas_max, dash_cargas + paso / dash_recarga)


func _iniciar_dash(dir: Vector3) -> void:
	if vida <= 0 or interaccion_restante > 0.0 or impacto_restante > 0.0:
		return
	dash_cargas -= 1.0
	dash_restante = dash_duracion
	invulnerable = dash_duracion + 0.06
	_cancelar_ataque()
	dash_direccion = dir if dir != Vector3.ZERO else -modelo.global_transform.basis.z
	dash_direccion.y = 0.0
	dash_direccion = dash_direccion.normalized()
	_mirar_hacia(dash_direccion, 1.0)
	_reproducir("CorrerCargando" if is_instance_valid(paquete_cargado) else "Soltar", mezcla_paquetes, 2.2)


func _mover_dash(paso: float) -> void:
	dash_restante -= paso
	velocity = dash_direccion * dash_velocidad
	velocity.y = 0.0
	move_and_slide()


# ------------------------------------------------------------------- ataques
func _leer_ataques() -> void:
	if interaccion_restante > 0.0 or impacto_restante > 0.0:
		return
	if Input.is_action_just_pressed("atacar_fuerte") and not atacando:
		_atacar(2, dano_fuerte, 0.55)
	elif Input.is_action_just_pressed("atacar"):
		if atacando:
			encadenar = true
		else:
			_atacar(combo, dano_golpe, 0.34)


func _atacar(indice: int, dano: int, duracion: float) -> void:
	if vida <= 0 or interaccion_restante > 0.0 or impacto_restante > 0.0:
		return
	_version_ataque += 1
	var version := _version_ataque
	atacando = true
	encadenar = false
	combo = indice
	preload("res://scripts/audio/sonido_juego.gd").emitir(self, "golpe", randf_range(0.9, 1.1))
	combo_cambiado.emit(combo + 1)
	_reproducir(COMBO_ANIMS[indice % COMBO_ANIMS.size()], 0.06, 1.6)
	var dir := -modelo.global_transform.basis.z
	velocity.x = dir.x * empuje_golpe
	velocity.z = dir.z * empuje_golpe
	await get_tree().create_timer(duracion * 0.3).timeout
	if not _ataque_vigente(version):
		return
	_aplicar_dano(dano, version)
	await get_tree().create_timer(duracion * 0.7).timeout
	if not _ataque_vigente(version):
		return
	atacando = false
	combo_reloj = ventana_combo
	if encadenar:
		_atacar((indice + 1) % COMBO_ANIMS.size(), dano, duracion)
	else:
		combo = (indice + 1) % COMBO_ANIMS.size()


func _ataque_vigente(version: int) -> bool:
	return is_inside_tree() and vida > 0 and atacando and version == _version_ataque


func _cancelar_ataque() -> void:
	_version_ataque += 1
	atacando = false
	encadenar = false
	forma_golpe.set_deferred("disabled", true)


func _aplicar_dano(dano: int, version: int) -> void:
	if not _ataque_vigente(version):
		return
	forma_golpe.disabled = false
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not _ataque_vigente(version):
		return
	for cuerpo in zona_golpe.get_overlapping_bodies():
		if not _ataque_vigente(version):
			break
		if cuerpo == self:
			continue
		if cuerpo.has_method("recibir_dano"):
			var empuje := (cuerpo.global_position - global_position).normalized()
			cuerpo.recibir_dano(dano, empuje)
	if version == _version_ataque:
		forma_golpe.disabled = true


# ---------------------------------------------------------------------- vida
func recibir_dano(dano: int, _empuje: Vector3 = Vector3.ZERO) -> void:
	if invulnerable > 0.0 or vida <= 0:
		return
	_cancelar_ataque()
	interaccion_restante = 0.0
	impacto_restante = anim.get_animation("Aturdido").length / 1.8 if anim.has_animation("Aturdido") else 0.4
	vida = maxi(0, vida - dano)
	invulnerable = 0.5
	vida_cambiada.emit(vida, vida_maxima)
	if vida == 0:
		if is_instance_valid(paquete_cargado):
			paquete_cargado.soltar(global_position + Vector3(0.0, 0.25, 0.7))
			paquete_cargado = null
		murio.emit()
		set_physics_process(false)
		_reproducir("Aturdido", 0.1, 0.8)
	else:
		_reproducir("Aturdido", 0.08, 1.8)


func curar(cantidad: int) -> void:
	vida = mini(vida_maxima, vida + cantidad)
	vida_cambiada.emit(vida, vida_maxima)


# --------------------------------------------------------------- paquetes
func _interactuar_paquete() -> void:
	if vida <= 0 or atacando or dash_restante > 0.0 or interaccion_restante > 0.0 or impacto_restante > 0.0:
		return
	if paquete_cargado != null and not is_instance_valid(paquete_cargado):
		paquete_cargado = null

	if paquete_cargado != null:
		for comp in get_tree().get_nodes_in_group("compuertas"):
			if comp is Node3D and global_position.distance_to((comp as Node3D).global_position) <= 2.6:
				if comp.has_method("intentar_entregar_desde") and comp.intentar_entregar_desde(self):
					return
		var frente := modelo.global_transform.basis.z
		frente.y = 0.0
		var pos_suelta := global_position + frente.normalized() * 0.9 + Vector3(0.0, 0.25, 0.0)
		if paquete_cargado.has_method("soltar"):
			paquete_cargado.soltar(pos_suelta)
		paquete_cargado = null
		_iniciar_interaccion("Soltar")
		return

	var mejor: Node3D = null
	var mejor_dist := radio_agarre
	for nodo in get_tree().get_nodes_in_group("paquetes"):
		if not (nodo is Node3D):
			continue
		if not (nodo is PaqueteDatos) or not nodo.puede_recoger(self):
			continue
		var d := global_position.distance_to((nodo as Node3D).global_position)
		if d < mejor_dist:
			mejor_dist = d
			mejor = nodo as Node3D

	if mejor != null and mejor.has_method("recoger"):
		mejor.recoger(self)
		paquete_cargado = mejor
		_iniciar_interaccion("Agarrar")


func obtener_posicion_carga() -> Vector3:
	var frente := modelo.global_transform.basis.z
	frente.y = 0.0
	if frente.length_squared() > 0.001:
		frente = frente.normalized()
	return global_position + Vector3(0.0, 1.15, 0.0) + frente * 0.65


func entregar_paquete_cargado() -> Node:
	if vida <= 0 or atacando or dash_restante > 0.0 or interaccion_restante > 0.0 or impacto_restante > 0.0:
		return null
	if paquete_cargado == null or not is_instance_valid(paquete_cargado):
		paquete_cargado = null
		return null
	var entregado := paquete_cargado
	paquete_cargado = null
	_iniciar_interaccion("Soltar")
	return entregado


func _iniciar_interaccion(nombre: String) -> void:
	if not anim.has_animation(nombre):
		return
	# Reservar el clip completo: locomocion y pulsaciones repetidas no lo cortan.
	interaccion_restante = anim.get_animation(nombre).length / velocidad_interaccion
	_reproducir(nombre, mezcla_paquetes, velocidad_interaccion)


func _intentar_entrega_automatica() -> void:
	if not is_instance_valid(paquete_cargado):
		return
	# Si entro en una compuerta durante Agarrar, entregar al terminar el gesto.
	for compuerta in get_tree().get_nodes_in_group("compuertas"):
		if compuerta is CompuertaPaquetes and compuerta.zona_entrega.overlaps_body(self):
			if compuerta.intentar_entregar_desde(self):
				return


# --------------------------------------------------------------- animaciones
func _animar() -> void:
	if vida <= 0 or atacando or dash_restante > 0.0 or interaccion_restante > 0.0 or impacto_restante > 0.0:
		return
	var cargando := paquete_cargado != null and is_instance_valid(paquete_cargado)
	var plano := Vector3(velocity.x, 0.0, velocity.z).length()
	if plano > 0.6:
		var anim_mov := "CorrerCargando" if cargando and anim.has_animation("CorrerCargando") else "Correr"
		_reproducir(anim_mov, mezcla_paquetes, clampf(plano / velocidad, 0.7, 1.5))
	else:
		var anim_quieto := "CargarIdle" if cargando and anim.has_animation("CargarIdle") else "Idle"
		_reproducir(anim_quieto, mezcla_paquetes, 1.0)


func _reproducir(nombre: String, mezcla := 0.1, escala := 1.0) -> void:
	if not anim.has_animation(nombre):
		return
	if anim.current_animation == nombre and anim.is_playing():
		anim.speed_scale = escala
		return
	anim.speed_scale = escala
	anim.play(nombre, mezcla)
