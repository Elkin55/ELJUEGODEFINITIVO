extends Node3D
## Encuentro de identificación. Cada bloqueo correcto cuesta 100 de integridad.
## Separa la respuesta del jugador del daño físico y bloquea impactos repetidos.
signal vida_cambiada(actual: int, maxima: int)
signal ronda_cambiada
signal retroalimentacion(texto: String, acierto: bool)
signal murio(jefe: Node3D)

const Mensajes = preload("res://scripts/phishing/mensajes_phishing.gd")
const COPIA = preload("res://escenas/phishing/CopiaPhishing.tscn")
const DEFENSA: StringName = &"antiphishing"

@export var vida_maxima := 400
@export var duracion_mezcla := 1.5
var vida := 400
var muerto := false
var mezclando := false
var cancelado := false
var ronda_actual := 0
var indice_malicioso := -1
var copias: Array[Area3D] = []
var puestos: Array[Vector3] = [Vector3(-4.2, 3.4, -6.5), Vector3(-1.4, 3.7, -7.5), Vector3(1.4, 3.7, -7.5), Vector3(4.2, 3.4, -6.5)]
var orden: Array[int] = [0, 1, 2, 3]
var jugador: Node
var azar := RandomNumberGenerator.new()
var casos: Array[int] = [0, 1, 2, 3]
var mezcla: Tween
var ultimo_error := -10000
var errores := 0


func _ready() -> void:
	add_to_group("encuentro_phishing")
	azar.randomize()
	casos.shuffle()
	vida = vida_maxima
	jugador = get_tree().get_first_node_in_group("jugador")
	if is_instance_valid(jugador):
		jugador.murio.connect(cancelar)
	for i in range(4):
		var copia := COPIA.instantiate() as Area3D
		copia.indice = i
		copia.encuentro = self
		copia.position = puestos[i]
		add_child(copia)
		copias.append(copia)
	_nuevos_mensajes()
	vida_cambiada.emit(vida, vida_maxima)


func _nuevos_mensajes() -> void:
	# Cambia también la identidad; seguir al mismo dron no resuelve la ronda.
	indice_malicioso = (indice_malicioso + azar.randi_range(1, 3)) % 4 if indice_malicioso >= 0 else azar.randi_range(0, 3)
	var fichas := Mensajes.ronda(casos[ronda_actual % casos.size()], indice_malicioso)
	for i in range(copias.size()):
		copias[i].ficha = fichas[i]
	ronda_cambiada.emit()


func resolver_disparo(indice: int, defensa: StringName) -> int:
	if muerto or cancelado or mezclando or get_tree().paused or indice < 0 or indice >= copias.size():
		return 0
	if defensa != DEFENSA:
		_avisar_error("Ese ataque no bloquea mensajes. Pulsa 6 para equipar el FILTRO ANTIPHISHING.", false)
		return 0
	var ficha: Dictionary = copias[indice].ficha
	if not ficha.malicioso:
		_avisar_error("Mensaje legítimo bloqueado: -8 de vida. " + ficha.motivo, true)
		return 0
	mezclando = true  # Inmediato: una ráfaga/perdigones solo cuentan una vez.
	vida = maxi(0, vida - 100)
	vida_cambiada.emit(vida, vida_maxima)
	retroalimentacion.emit("PHISHING BLOQUEADO. " + ficha.motivo, true)
	if vida <= 0:
		muerto = true
		murio.emit(self)
		for copia in copias:
			copia.hide()
			copia.set_deferred("collision_layer", 0)
		return 2
	_mezclar()
	return 1


func _avisar_error(texto: String, penalizar: bool) -> void:
	# Un perdigón por cuadro no debe convertirse en diez penalizaciones.
	var ahora := Time.get_ticks_msec()
	if ahora - ultimo_error < 1200:
		return
	ultimo_error = ahora
	retroalimentacion.emit(texto, false)
	if penalizar:
		errores += 1
		if is_instance_valid(jugador):
			jugador.recibir_dano(8)


func _mezclar() -> void:
	# Todos cambian de puesto, por arcos elevados: nunca caminan ni atraviesan el suelo.
	var salto := azar.randi_range(1, 3)
	mezcla = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for i in range(copias.size()):
		orden[i] = (orden[i] + salto) % puestos.size()
		var desde := copias[i].position
		var hasta := puestos[orden[i]]
		mezcla.tween_method(_mover_copia.bind(copias[i], desde, hasta, i), 0.0, 1.0, duracion_mezcla)
	await mezcla.finished
	if cancelado or not is_inside_tree():
		return
	ronda_actual += 1
	_nuevos_mensajes()
	mezclando = false


func _mover_copia(t: float, copia: Node3D, desde: Vector3, hasta: Vector3, i: int) -> void:
	copia.position = desde.lerp(hasta, t) + Vector3(0, sin(t * PI) * (0.6 + i * 0.28), sin(t * PI) * (i - 1.5) * 0.65)


func cancelar() -> void:
	cancelado = true
	if mezcla != null and mezcla.is_valid():
		mezcla.kill()
	$Inspector.cancelar()
