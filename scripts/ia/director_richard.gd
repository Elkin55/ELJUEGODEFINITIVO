extends "res://scripts/oleadas.gd"
## Composicion para probar v2 sin modificar el nivel ni director de Elkin.
signal jefe_aparecio(jefe: Node3D)
signal combate_terminado

@export var escena_jefe: PackedScene
@export var inicio_automatico := true
var jefe_generado := false
var terminado := false
var bajas: Dictionary = {}


func _ready() -> void:
	add_to_group("director_richard")
	if inicio_automatico:
		await get_tree().create_timer(4.5).timeout
		_siguiente_oleada()


func _siguiente_oleada() -> void:
	if terminado:
		return
	if oleada_actual >= oleadas:
		if not jefe_generado and escena_jefe != null:
			jefe_generado = true
			var jefe := escena_jefe.instantiate() as Node3D
			jefe.position = puntos_aparicion[0]
			jefe.murio.connect(_on_enemigo_murio)
			vivos += 1
			add_child(jefe)
			jefe_aparecio.emit(jefe)
			return
		terminado = true
		arena_superada.emit()
		combate_terminado.emit()
		return
	super._siguiente_oleada()


func _aparecer(punto: Vector3, indice: int) -> void:
	var escena := escena_enemigo
	if oleada_actual >= oleada_tanque and indice == 0:
		escena = escena_tanque
	elif oleada_actual >= oleada_tiradores and indice % 3 == 2:
		escena = escena_tirador
	var enemigo := escena.instantiate() as Node3D
	# Inicializar ANTES de _ready; el AnimationPlayer y la IA reciben cifras finales.
	enemigo.vida_maxima = roundi(enemigo.vida_maxima * (1.0 + 0.12 * (oleada_actual - 1)))
	enemigo.velocidad *= 1.0 + 0.035 * (oleada_actual - 1)
	enemigo.dano = roundi(enemigo.dano * (1.0 + 0.06 * (oleada_actual - 1)))
	enemigo.position = punto + Vector3((indice % 2) * 0.6, 0, 0)
	enemigo.murio.connect(_on_enemigo_murio)
	vivos += 1
	add_child(enemigo)


func _on_enemigo_murio(enemigo: Node3D) -> void:
	# Un mismo enemigo solo puede pagar y descontarse una vez.
	var id := enemigo.get_instance_id()
	if bajas.has(id):
		return
	bajas[id] = true
	Creditos.sumar(enemigo.recompensa)
	vivos = maxi(0, vivos - 1)
	_programar_siguiente()
