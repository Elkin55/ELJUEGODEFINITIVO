extends Node3D
class_name GestorPaquetes

## Coordina la cinta transportadora de la Sala de Servidores:
## - Genera paquetes de distintos tipos sobre la cinta.
## - Aumenta la velocidad y frecuencia de la cinta segun el nivel de dificultad.
## - Otorga creditos y racha al clasificar correctamente en cada compuerta.
## - Opcionalmente despliega un robot intruso cuando se pierden paquetes.

signal creditos_cambiados(total: int, delta: int, racha: int)
signal dificultad_cambiada(nivel: int, velocidad_cinta: float)
signal estado_paquete(mensaje: String, color: Color)

@export_group("Escenas")
@export var escena_paquete: PackedScene
@export var escena_enemigo: PackedScene

@export_group("Cinta")
@export var inicio_cinta: Vector3 = Vector3(-5.4, 1.32, 0.0)
@export var fin_cinta_x: float = 5.65
@export var velocidad_inicial: float = 1.4
@export var velocidad_maxima: float = 5.2
@export var incremento_velocidad_por_nivel: float = 0.45
@export var intervalo_inicial: float = 3.8
@export var intervalo_minimo: float = 1.25
@export var reduccion_intervalo_por_nivel: float = 0.32
@export var max_paquetes_en_cinta: int = 7

@export_group("Dificultad y Creditos")
@export var paquetes_por_nivel: int = 4
@export var segundos_subida_automatica: float = 35.0
@export var bonus_por_racha: int = 5
@export var max_bonus_racha: int = 50
@export var penalizacion_error_creditos: int = 0

@export_group("Enemigos de Alerta")
@export var habilitar_enemigos_alerta: bool = true
@export var max_enemigos_activos: int = 2
@export var puntos_spawn_enemigo: PackedVector3Array = PackedVector3Array([
	Vector3(7.2, 0.1, 2.5),
	Vector3(-7.2, 0.1, 2.5),
	Vector3(7.2, 0.1, -2.5),
	Vector3(-7.2, 0.1, -2.5),
])

var creditos: int:
	get:
		return Creditos.total
var racha: int = 0
var clasificados_ok: int = 0
var perdidos: int = 0
var entregas_incorrectas: int = 0
var creditos_ganados: int = 0
var tiempo_supervivencia := 0.0
var finalizado := false
var nivel_dificultad: int = 1
var velocidad_actual: float = 1.4
var intervalo_actual: float = 3.8

var _navegacion: Node3D
var _lado_aparicion := 1
var _reloj_spawn: float = 1.2
var _reloj_dificultad: float = 0.0
var _tipos_disponibles: Array[int] = []
var _paquetes_activos: Array[PaqueteDatos] = []
var _enemigos_activos: Array[Node3D] = []


func _ready() -> void:
	add_to_group("gestor_paquetes")
	Creditos.cambiaron.connect(_registrar_creditos)
	_navegacion = preload("res://escenas/NavegacionSala.tscn").instantiate()
	get_parent().add_child.call_deferred(_navegacion)
	velocidad_actual = velocidad_inicial
	intervalo_actual = intervalo_inicial
	await get_tree().process_frame
	_conectar_compuertas()
	creditos_cambiados.emit(creditos, 0, racha)
	dificultad_cambiada.emit(nivel_dificultad, velocidad_actual)
	estado_paquete.emit("CLASIFICA PAQUETES CON [E] EN SU COMPUERTA", Color(0.1, 0.9, 1.0, 1.0))


func _process(delta: float) -> void:
	if finalizado:
		return
	tiempo_supervivencia += delta
	_limpiar_referencias()

	_reloj_dificultad += delta
	if _reloj_dificultad >= segundos_subida_automatica:
		_reloj_dificultad = 0.0
		_subir_nivel_dificultad()

	_reloj_spawn -= delta
	if _reloj_spawn <= 0.0:
		if _contar_en_cinta() < max_paquetes_en_cinta:
			_generar_paquete()
		_reloj_spawn = intervalo_actual


func _conectar_compuertas() -> void:
	_tipos_disponibles.clear()
	for nodo in get_tree().get_nodes_in_group("compuertas"):
		if nodo is CompuertaPaquetes:
			var comp: CompuertaPaquetes = nodo
			if not comp.paquete_entregado.is_connected(_on_paquete_entregado):
				comp.paquete_entregado.connect(_on_paquete_entregado)
			if not _tipos_disponibles.has(comp.tipo_aceptado):
				_tipos_disponibles.append(comp.tipo_aceptado)
	if _tipos_disponibles.is_empty():
		_tipos_disponibles = [
			PaqueteDatos.Tipo.DATOS,
			PaqueteDatos.Tipo.MALWARE,
			PaqueteDatos.Tipo.CIFRADO,
			PaqueteDatos.Tipo.PRIORIDAD,
		]


func _generar_paquete() -> void:
	if escena_paquete == null:
		return
	var instancia := escena_paquete.instantiate()
	if not (instancia is PaqueteDatos):
		instancia.queue_free()
		return
	var paquete: PaqueteDatos = instancia
	var tipo_elegido: int = _tipos_disponibles[randi() % _tipos_disponibles.size()]
	add_child(paquete)
	paquete.global_position = inicio_cinta
	paquete.configurar(tipo_elegido, velocidad_actual, fin_cinta_x)
	paquete.llego_al_final.connect(_on_paquete_perdido)
	_paquetes_activos.append(paquete)


func _on_paquete_entregado(compuerta: CompuertaPaquetes, paquete: Node, correcto: bool, creditos_base: int) -> void:
	if finalizado:
		return
	if is_instance_valid(paquete):
		if paquete.has_method("animar_entrega"):
			paquete.animar_entrega(compuerta.global_position + Vector3.UP * 1.1)
		else:
			paquete.queue_free()

	if correcto:
		racha += 1
		clasificados_ok += 1
		var bonus := mini(max_bonus_racha, (racha - 1) * bonus_por_racha)
		var ganancia := creditos_base + bonus
		Creditos.sumar(ganancia)
		creditos_cambiados.emit(creditos, ganancia, racha)
		estado_paquete.emit("+%d CREDITOS (%s)" % [ganancia, compuerta.nombre_compuerta], Color(0.25, 1.0, 0.5, 1.0))

		if clasificados_ok % maxi(1, paquetes_por_nivel) == 0:
			_reloj_dificultad = 0.0
			_subir_nivel_dificultad()
	else:
		entregas_incorrectas += 1
		_sobrecargar_sala()
		racha = 0
		var descuento := Creditos.penalizar(penalizacion_error_creditos)
		creditos_cambiados.emit(creditos, -descuento, racha)
		estado_paquete.emit("COMPUERTA INCORRECTA - RACHA REINICIADA", Color(1.0, 0.25, 0.25, 1.0))


func _on_paquete_perdido(paquete: PaqueteDatos) -> void:
	if finalizado:
		return
	_sobrecargar_sala()
	perdidos += 1
	racha = 0
	if is_instance_valid(paquete):
		paquete.queue_free()
	creditos_cambiados.emit(creditos, 0, racha)
	estado_paquete.emit("PAQUETE PERDIDO AL FINAL DE LA CINTA (%d)" % perdidos, Color(1.0, 0.45, 0.1, 1.0))

	if habilitar_enemigos_alerta and perdidos % 2 == 0:
		_desplegar_enemigo_alerta()


func _subir_nivel_dificultad() -> void:
	nivel_dificultad += 1
	velocidad_actual = minf(velocidad_maxima, velocidad_inicial + float(nivel_dificultad - 1) * incremento_velocidad_por_nivel)
	intervalo_actual = maxf(intervalo_minimo, intervalo_inicial - float(nivel_dificultad - 1) * reduccion_intervalo_por_nivel)

	for paquete in _paquetes_activos:
		if is_instance_valid(paquete):
			paquete.actualizar_velocidad(velocidad_actual)

	dificultad_cambiada.emit(nivel_dificultad, velocidad_actual)
	estado_paquete.emit("NIVEL %d - CINTA ACELERADA (%.1f m/s)" % [nivel_dificultad, velocidad_actual], Color(1.0, 0.82, 0.15, 1.0))

	if habilitar_enemigos_alerta and nivel_dificultad >= 2:
		_desplegar_enemigo_alerta()


func _desplegar_enemigo_alerta() -> void:
	if escena_enemigo == null or _enemigos_activos.size() >= max_enemigos_activos:
		return
	var posicion := _elegir_aparicion()
	if not posicion.is_finite():
		return
	var instancia := escena_enemigo.instantiate()
	if not (instancia is Node3D):
		instancia.queue_free()
		return
	var enemigo: Node3D = instancia
	enemigo.position = get_parent().to_local(posicion)
	get_parent().add_child(enemigo)
	_enemigos_activos.append(enemigo)
	_lado_aparicion *= -1


func _elegir_aparicion() -> Vector3:
	if not is_instance_valid(_navegacion) or not _navegacion.lista:
		return Vector3.INF
	var jugador := get_tree().get_first_node_in_group("jugador") as Node3D
	var candidatos: Array[Vector3] = []
	for punto in puntos_spawn_enemigo:
		if signf(punto.z) == _lado_aparicion:
			candidatos.append(punto)
	candidatos.shuffle()
	var forma := CapsuleShape3D.new()
	forma.radius = 0.5
	forma.height = 1.85
	for candidato in candidatos:
		var suelo: Vector3 = _navegacion.punto_transitable(candidato)
		if suelo.distance_to(candidato) > 1.8 or signf(suelo.z) != _lado_aparicion:
			continue
		if jugador != null and suelo.distance_to(jugador.global_position) < 3.0:
			continue
		var consulta := PhysicsShapeQueryParameters3D.new()
		consulta.shape = forma
		consulta.transform.origin = suelo + Vector3.UP * 1.0
		consulta.collision_mask = 3
		if get_world_3d().direct_space_state.intersect_shape(consulta, 1).is_empty():
			return suelo + Vector3.UP * 0.05
	return Vector3.INF


func _contar_en_cinta() -> int:
	var cuenta := 0
	for p in _paquetes_activos:
		if is_instance_valid(p) and p.estado == PaqueteDatos.Estado.EN_CINTA:
			cuenta += 1
	return cuenta


func _limpiar_referencias() -> void:
	## Esto fallaba por dos cosas a la vez, las dos con filter().
	##
	## Una: filter() devuelve siempre un Array sin tipo, asi que volver a
	## asignarlo a un Array[PaqueteDatos] revienta.
	##
	## Y dos, la de fondo: la lambda tenia el parametro tipado como
	## PaqueteDatos, y lo que se quiere filtrar son justo las instancias
	## ya liberadas. Una instancia liberada no se puede convertir a su
	## tipo, asi que la llamada moria antes de poder comprobar nada. Era
	## imposible que funcionara: el filtro se rompia con el unico caso
	## para el que existe.
	##
	## Reconstruir a mano evita las dos trampas y mantiene el tipo.
	var paquetes: Array[PaqueteDatos] = []
	for p in _paquetes_activos:
		if is_instance_valid(p):
			paquetes.append(p)
	_paquetes_activos = paquetes

	var enemigos: Array[Node3D] = []
	for e in _enemigos_activos:
		if is_instance_valid(e):
			enemigos.append(e)
	_enemigos_activos = enemigos


func _sobrecargar_sala() -> void:
	get_tree().call_group("peligros_sala", "sobrecargar", 4.0)

func finalizar_intento() -> void:
	finalizado = true


func _registrar_creditos(_total: int, delta: int) -> void:
	if not finalizado:
		creditos_ganados += maxi(0, delta)
