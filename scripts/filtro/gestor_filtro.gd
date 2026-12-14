extends Node3D
class_name GestorFiltro

## El bucle del modo Filtro: la cinta trae paquetes y el operador decide
## uno por uno si pasan o se bloquean.
##
## Por que este modo sustituye al de clasificar por compuertas: en aquel
## la decision ("de que tipo es") duraba una fraccion de segundo y el
## resto era transporte, once metros de cinta a 1.4 m/s mas el camino de
## ida y vuelta hasta la compuerta. Aqui no hay transporte: cada instante
## es una decision. Y encaja con el titulo del juego, porque lo que hace
## un firewall es exactamente esto, dejar pasar o no dejar pasar.
##
## Tres decisiones de diseno que conviene no deshacer sin pensarlo:
##
##   1. DOS acciones, no cuatro. Con cuatro compuertas el jugador
##      empareja colores; con dos salidas tiene que juzgar. Es la
##      diferencia entre reconocer y decidir.
##   2. El fallo cuesta TIEMPO, no creditos. Un error bloquea el puesto
##      `bloqueo_error` segundos, y como la cinta no se detiene, ese
##      tiempo perdido se acumula solo. Restar puntos no se siente;
##      perder el ritmo si.
##   3. Un paquete que se escapa duele MENOS que uno mal juzgado: resta
##      menos integridad y no rompe la precision. Si castigara igual,
##      lo optimo ante la duda seria pulsar al azar, y la duda es justo
##      lo que el modo quiere provocar.

signal veredicto_resuelto(correcto: bool, bloqueado: bool, paquete: PaqueteFiltro)
signal paquete_escapado(paquete: PaqueteFiltro)
signal bloqueo_iniciado(segundos: float)
signal integridad_cambiada(actual: int, maxima: int)
signal nivel_cambiado(nivel: int, velocidad: float)
signal firewall_caido

## Proporcion de cada caso. Los tres ultimos existen para que no funcione
## el atajo "lo que viene de fuera se bloquea": hay trafico externo
## legitimo y trafico interno peligroso.
## Indexado por el orden del enum Caso de PaqueteFiltro:
##   0 limpio interno, 1 limpio externo, 2 admin interno,
##   3 carga ejecutable, 4 admin externo.
## Va como lista de enteros y no como diccionario con las constantes del
## otro script porque una constante no puede depender de otra clase.
## Suma 12: el 42% de los paquetes son maliciosos.
const PESOS := [3, 2, 2, 3, 2]

@export_group("Puesto")
## Zona desde la que se puede emitir veredicto. Si se deja vacia, se
## juzga desde cualquier sitio.
##
## Existe para que el personaje siga pintando algo: sin ella el modo
## seria dos botones y el cuerpo sobraria. Con ella hay que estar en el
## puesto, y cuando mas adelante haya varios terminales a lo largo de la
## cinta, moverse entre ellos vuelve a ser parte del juego, pero sin el
## transporte muerto del modo anterior.
@export var puesto: Area3D
## Camara fija del puesto. Al entrar en la zona toma el mando y al salir
## devuelve la que hubiera. Hace falta porque este modo se juega LEYENDO,
## y con la camara libre en tercera persona puedes acabar mirando a una
## pared mientras la cinta sigue trayendo paquetes a tu espalda.
@export var camara_puesto: Camera3D
@export var mira_puesto := Vector3(1.2, 1.35, 0.0)

@export_group("Cinta")
@export var escena_paquete: PackedScene
@export var inicio_cinta := Vector3(-5.4, 1.32, 0.0)
@export var limite_x := 5.65
## Desde aqui el paquete esta en el puesto y admite veredicto. Antes
## solo se ve venir: eso es lo que da tiempo a leer la cabecera.
@export var x_activacion := 1.1
@export var velocidad_inicial := 2.0
@export var velocidad_maxima := 5.5
@export var incremento_velocidad := 0.3
@export var intervalo_inicial := 2.2
@export var intervalo_minimo := 0.75
@export var reduccion_intervalo := 0.12
@export var max_en_cinta := 6

@export_group("Dificultad y marcador")
@export var paquetes_por_nivel := 6
@export var bloqueo_error := 0.25
@export var creditos_por_acierto := 12
@export var bonus_por_racha := 4
@export var max_bonus_racha := 40
@export var integridad_maxima := 100
@export var dano_error := 12
@export var dano_escape := 6

var velocidad_actual := 2.0
var intervalo_actual := 2.2
var nivel := 1
var aciertos := 0
var errores := 0
var escapados := 0
var racha := 0
var integridad := 100
var bloqueo := 0.0
var finalizado := false

var operador_presente := true

var _cola: Array[PaqueteFiltro] = []
var _reloj_spawn := 0.8
var _resueltos_nivel := 0
var _camara_previa: Camera3D


func _ready() -> void:
	add_to_group("gestor_filtro")
	if camara_puesto != null:
		camara_puesto.look_at(mira_puesto, Vector3.UP)
	if puesto != null:
		operador_presente = false
		puesto.body_entered.connect(_on_puesto_entro)
		puesto.body_exited.connect(_on_puesto_salio)
	velocidad_actual = velocidad_inicial
	intervalo_actual = intervalo_inicial
	integridad = integridad_maxima
	integridad_cambiada.emit(integridad, integridad_maxima)
	nivel_cambiado.emit(nivel, velocidad_actual)


func _process(delta: float) -> void:
	if finalizado:
		return
	if bloqueo > 0.0:
		bloqueo = maxf(0.0, bloqueo - delta)
	_limpiar()
	_reloj_spawn -= delta
	if _reloj_spawn <= 0.0 and _cola.size() < max_en_cinta:
		_reloj_spawn = intervalo_actual
		_generar()
	_leer_mando()


# ------------------------------------------------------------------ cinta
func _generar() -> void:
	if escena_paquete == null:
		push_warning("[filtro] falta la escena del paquete")
		return
	var p := escena_paquete.instantiate() as PaqueteFiltro
	if p == null:
		push_warning("[filtro] la escena no lleva el script PaqueteFiltro")
		return
	add_child(p)
	p.global_position = inicio_cinta
	p.componer(_sortear_caso(), velocidad_actual, limite_x)
	p.escapo.connect(_on_escapo)
	_cola.append(p)


func _sortear_caso() -> int:
	var total := 0
	for peso: int in PESOS:
		total += peso
	var tirada := randi_range(1, total)
	for caso in range(PESOS.size()):
		tirada -= int(PESOS[caso])
		if tirada <= 0:
			return caso
	return 0


func _limpiar() -> void:
	for i in range(_cola.size() - 1, -1, -1):
		if not is_instance_valid(_cola[i]) or _cola[i].resuelto:
			_cola.remove_at(i)


func en_puesto() -> PaqueteFiltro:
	## El paquete sobre el que recae el veredicto: el mas adelantado que
	## ya haya entrado en el puesto. Devuelve null si no hay ninguno.
	var mejor: PaqueteFiltro = null
	for p in _cola:
		if not is_instance_valid(p) or p.resuelto:
			continue
		if p.global_position.x < x_activacion:
			continue
		if mejor == null or p.global_position.x > mejor.global_position.x:
			mejor = p
	return mejor


func cola_visible() -> Array[PaqueteFiltro]:
	## De mas adelantado a mas nuevo, para pintarla en el HUD.
	var salida: Array[PaqueteFiltro] = []
	for p in _cola:
		if is_instance_valid(p) and not p.resuelto:
			salida.append(p)
	salida.sort_custom(func(a: PaqueteFiltro, b: PaqueteFiltro) -> bool:
		return a.global_position.x > b.global_position.x)
	return salida


# --------------------------------------------------------------- decision
func _on_puesto_entro(cuerpo: Node3D) -> void:
	if not cuerpo.is_in_group("jugador"):
		return
	operador_presente = true
	if camara_puesto != null and not camara_puesto.current:
		_camara_previa = get_viewport().get_camera_3d()
		camara_puesto.current = true


func _on_puesto_salio(cuerpo: Node3D) -> void:
	if not cuerpo.is_in_group("jugador"):
		return
	operador_presente = false
	if _camara_previa != null and is_instance_valid(_camara_previa):
		_camara_previa.current = true
		_camara_previa = null


func _leer_mando() -> void:
	if bloqueo > 0.0 or not operador_presente:
		return
	var bloquear := Input.is_action_just_pressed("atacar")
	var pasar := Input.is_action_just_pressed("atacar_fuerte")
	if not bloquear and not pasar:
		return
	var p := en_puesto()
	if p == null:
		return          # pulsar en vacio no hace nada ni castiga
	juzgar(p, bloquear)


func juzgar(p: PaqueteFiltro, bloquear: bool) -> void:
	var correcto := p.malicioso == bloquear
	p.resolver(correcto, bloquear)
	_cola.erase(p)
	if correcto:
		aciertos += 1
		racha += 1
		var ganancia := creditos_por_acierto + mini(racha * bonus_por_racha, max_bonus_racha)
		Creditos.sumar(ganancia)
	else:
		errores += 1
		racha = 0
		bloqueo = bloqueo_error
		bloqueo_iniciado.emit(bloqueo_error)
		_restar_integridad(dano_error)
	veredicto_resuelto.emit(correcto, bloquear, p)
	_contar_para_nivel()


func _on_escapo(p: PaqueteFiltro) -> void:
	_cola.erase(p)
	escapados += 1
	racha = 0
	_restar_integridad(dano_escape)
	paquete_escapado.emit(p)
	_contar_para_nivel()


func _restar_integridad(cantidad: int) -> void:
	if finalizado:
		return
	integridad = maxi(0, integridad - cantidad)
	integridad_cambiada.emit(integridad, integridad_maxima)
	if integridad <= 0:
		finalizado = true
		firewall_caido.emit()


func _contar_para_nivel() -> void:
	_resueltos_nivel += 1
	if _resueltos_nivel < paquetes_por_nivel:
		return
	_resueltos_nivel = 0
	nivel += 1
	velocidad_actual = minf(velocidad_maxima, velocidad_actual + incremento_velocidad)
	intervalo_actual = maxf(intervalo_minimo, intervalo_actual - reduccion_intervalo)
	# Los que ya van por la cinta aceleran tambien: si no, el cambio de
	# nivel no se nota hasta que entra el siguiente paquete.
	for p in _cola:
		if is_instance_valid(p):
			p.velocidad_cinta = velocidad_actual
	nivel_cambiado.emit(nivel, velocidad_actual)


func precision() -> float:
	## Los escapados no cuentan aqui a proposito (ver cabecera): la
	## precision mide los veredictos emitidos, no los perdidos.
	var juzgados := aciertos + errores
	if juzgados == 0:
		return 1.0
	return float(aciertos) / float(juzgados)
