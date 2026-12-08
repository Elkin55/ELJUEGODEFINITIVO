extends Node3D

## Director de oleadas de la arena. Saca enemigos por las cuatro puertas,
## sube la dificultad cada ronda y no deja respirar: en cuanto quedan pocos,
## ya esta entrando la siguiente tanda.

signal oleada_empezo(numero: int)
signal arena_superada
signal phishing_aparecio(jefe: Node3D)

@export var escena_enemigo: PackedScene
@export var inicio_automatico := true
@export var escena_tirador: PackedScene
@export var escena_tanque: PackedScene = preload("res://escenas/Enemigo_Tanque.tscn")
## A partir de que oleada aparecen tiradores, y cuantos de cada tanda.
@export var oleada_tiradores := 2
@export var parte_tiradores := 0.35
@export var oleada_tanque := 3
@export var creditos_por_baja: int = 20
@export var oleadas := 5
@export var enemigos_base := 3
@export var enemigos_por_oleada := 2
@export var pausa_entre_oleadas := 3.0
@export var retardo_entre_apariciones := 0.45
## Encuentro especial, una vez por partida después de limpiar la segunda oleada.
@export var phishing_habilitado := true
@export var phishing_tras_oleada := 2
var phishing_generado := false
var phishing_activo := false

var oleada_actual := 0
var abatidos := 0        ## bajas de la partida, para la pantalla de muerte
var vivos := 0
var generando := false
var siguiente_programada := false
## Puertas de oleada, apartadas de los fosos de energia del suelo
## (los fosos estan en (-9.5, 9.5), (10.5, -8.5) y (0, 12)).
var puntos_aparicion: Array[Vector3] = [
	Vector3(0.0, 0.5, -13.2),
	Vector3(3.2, 0.5, 13.2),
	Vector3(13.2, 0.5, 2.5),
	Vector3(-13.2, 0.5, -2.5),
]


func _ready() -> void:
	if not inicio_automatico:
		return
	if escena_enemigo == null:
		push_warning("Oleadas: falta asignar escena_enemigo")
		return
	await get_tree().create_timer(4.5).timeout
	_siguiente_oleada()


func _siguiente_oleada() -> void:
	if phishing_activo:
		return
	if phishing_habilitado and not phishing_generado and oleada_actual >= phishing_tras_oleada:
		_iniciar_phishing()
		return
	if oleada_actual >= oleadas:
		arena_superada.emit()
		print("[arena] todas las oleadas superadas")
		return
	oleada_actual += 1
	oleada_empezo.emit(oleada_actual)
	var cantidad := enemigos_base + (oleada_actual - 1) * enemigos_por_oleada
	print("[arena] oleada %d: %d enemigos" % [oleada_actual, cantidad])
	generando = true
	for i in range(cantidad):
		_aparecer(puntos_aparicion[i % puntos_aparicion.size()], i)
		await get_tree().create_timer(retardo_entre_apariciones).timeout
		if not is_inside_tree():
			return
	generando = false
	_programar_siguiente()


func _aparecer(punto: Vector3, indice: int) -> void:
	# Mezcla: a partir de cierta oleada, parte de la tanda son tiradores,
	# que es lo que te obliga a no quedarte quieto pegando.
	var escena := escena_enemigo
	var cada: int = maxi(2, int(round(1.0 / maxf(parte_tiradores, 0.05))))
	if escena_tanque != null and oleada_actual >= oleada_tanque and indice == 0:
		escena = escena_tanque
	elif escena_tirador != null and oleada_actual >= oleada_tiradores \
			and indice % cada == cada - 1:
		escena = escena_tirador
	var e := escena.instantiate()
	add_child(e)
	var desvio := Vector3(randf_range(-0.9, 0.9), 0.0, randf_range(-0.9, 0.9))
	e.global_position = punto + desvio
	# cada oleada los hace algo mas duros
	e.vida_maxima = int(e.vida_maxima * (1.0 + 0.18 * (oleada_actual - 1)))
	e.vida = e.vida_maxima
	e.velocidad *= 1.0 + 0.06 * (oleada_actual - 1)
	e.murio.connect(_on_enemigo_murio)
	vivos += 1


func _on_enemigo_murio(_e: Node3D) -> void:
	Creditos.sumar(creditos_por_baja)
	abatidos += 1
	vivos = maxi(0, vivos - 1)
	_programar_siguiente()


func _programar_siguiente() -> void:
	# Un enemigo puede morir mientras todavia se generan los demas. La
	# oleada no termina hasta que hayan aparecido todos y no quede ninguno.
	if phishing_activo or generando or vivos > 0 or siguiente_programada or not is_inside_tree():
		return
	siguiente_programada = true
	await get_tree().create_timer(pausa_entre_oleadas).timeout
	if is_inside_tree():
		siguiente_programada = false
		if vivos <= 0 and not generando:
			_siguiente_oleada()


func _iniciar_phishing() -> void:
	phishing_generado = true
	phishing_activo = true
	var jefe := load("res://escenas/phishing/JefePhishing.tscn").instantiate() as Node3D
	jefe.murio.connect(_terminar_phishing)
	add_child(jefe)
	phishing_aparecio.emit(jefe)


func _terminar_phishing(_jefe: Node3D) -> void:
	if not phishing_activo:
		return
	phishing_activo = false
	abatidos += 1
	Creditos.sumar(100)
	_programar_siguiente()
