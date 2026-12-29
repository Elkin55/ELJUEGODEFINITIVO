extends Node3D
class_name GestorFiltro

## El bucle del modo Filtro: la cinta trae paquetes hacia la cabina y el
## operador, fijo en el puesto, manda cada uno a una de las cuatro salidas
## con las flechas del teclado.
##
## Por que este modo sustituye al de clasificar por compuertas: en aquel
## la decision ("de que tipo es") duraba una fraccion de segundo y el
## resto era transporte, once metros de cinta a 1.4 m/s mas el camino de
## ida y vuelta hasta la compuerta. Aqui no hay transporte: el operador no
## se mueve y cada instante es una decision. Y encaja con el titulo del
## juego, porque lo que hace un firewall es exactamente esto, mirar una
## cabecera y decidir a donde va.
##
## Cuatro salidas y aun asi no es emparejar colores. En el modo anterior
## el paquete llevaba su tipo escrito y pintado encima, asi que bastaba
## con mirar el color y buscar la compuerta de ese color: reconocer, no
## decidir. Aqui todos los paquetes son del mismo gris y nada en el cubo
## dice a donde va; hay que leer DOS campos de la cabecera y aplicar una
## regla con prioridad (ver PaqueteFiltro.destino_correcto), que ademas
## tiene casos donde se cumplen dos reglas a la vez y manda la primera.
##
## Dos decisiones de diseno que conviene no deshacer sin pensarlo:
##
##   1. El fallo cuesta TIEMPO, no creditos. Un error bloquea el puesto
##      `bloqueo_error` segundos, y como la cinta no se detiene, ese
##      tiempo perdido se acumula solo. Restar puntos no se siente;
##      perder el ritmo si.
##   2. Un paquete que se escapa duele MENOS que uno mal juzgado: resta
##      menos integridad y no rompe la precision. Si castigara igual,
##      lo optimo ante la duda seria pulsar al azar, y la duda es justo
##      lo que el modo quiere provocar.

signal veredicto_resuelto(correcto: bool, destino: int, paquete: PaqueteFiltro)
signal paquete_escapado(paquete: PaqueteFiltro)
signal bloqueo_iniciado(segundos: float)
signal integridad_cambiada(actual: int, maxima: int)
signal nivel_cambiado(nivel: int, velocidad: float)
signal firewall_caido
## Se pulsa una flecha, haya o no paquete. Lo escuchan las manos.
signal boton_pulsado(destino: int)
## Practica: destino es la salida que hay que pulsar, o -1 si no hay nadie.
signal guia_cambiada(destino: int)
signal practica_fallada(paquete: PaqueteFiltro)
signal practica_terminada

## Proporcion de cada caso. Indexado por el orden del enum Caso de
## PaqueteFiltro:
##   0 limpio interno, 1 limpio externo, 2 admin interno,
##   3 cert interno, 4 cert externo, 5 admin externo,
##   6 carga ejecutable, 7 ejecutable + admin.
## Va como lista de enteros y no como diccionario con las constantes del
## otro script porque una constante no puede depender de otra clase.
##
## Suma 18. Por salida: RED 7 (39%), CIFRADO 4 (22%), INCINERADOR 4 (22%),
## CUARENTENA 3 (17%). Que lo mas frecuente sea dejar pasar es deliberado:
## asi la amenaza interrumpe un ritmo en vez de ser el ritmo.
const PESOS := [3, 2, 2, 2, 2, 3, 3, 1]

## Nivel 1 sin casos trampa: nada de admin desde dentro ni de paquetes que
## cumplan dos reglas. Primero se aprende la regla y luego la excepcion.
const PESOS_NIVEL_1 := [2, 2, 0, 2, 1, 2, 3, 0]

## Practica guiada: un caso claro por salida, en el orden de la regla.
const CASOS_PRACTICA := [6, 5, 3, 0]

## Que flecha manda a que salida. Mismo orden que el enum Destino.
const MANDOS := ["ui_left", "ui_up", "ui_right", "ui_down"]

const SONIDO := preload("res://scripts/audio/sonido_juego.gd")

@export_group("Cinta")
@export var escena_paquete: PackedScene
## La cinta corre hacia la cabina, o sea en +Z: nace al fondo y avanza.
@export var inicio_cinta := Vector3(0.0, 1.23, -11.3)
## Pasado esto el paquete se ha colado dentro de la cabina.
@export var limite_z := -2.62
## Desde aqui el paquete admite veredicto. Antes solo se ve venir: eso es
## lo que da tiempo a leer la cabecera.
@export var z_activacion := -8.0
@export var velocidad_inicial := 1.4
@export var velocidad_maxima := 4.2
@export var incremento_velocidad := 0.22
@export var intervalo_inicial := 3.0
@export var intervalo_minimo := 0.95
@export var reduccion_intervalo := 0.2
@export var max_en_cinta := 6
## Cuatro paquetes guiados antes de empezar. No dan ni quitan nada.
@export var con_practica := true

@export_group("Dificultad y marcador")
@export var paquetes_por_nivel := 6
@export var bloqueo_error := 0.25
@export var creditos_por_acierto := 12
@export var bonus_por_racha := 4
@export var max_bonus_racha := 40
@export var integridad_maxima := 100
@export var dano_error := 12
@export var dano_escape := 6

var velocidad_actual := 1.4
var intervalo_actual := 3.0
var nivel := 1
var aciertos := 0
var errores := 0
var escapados := 0
var racha := 0
var integridad := 100
var bloqueo := 0.0
var finalizado := false
var en_practica := false
var paso_practica := 0

## Solo la primera vez que se entra: al reintentar ya se sabe jugar.
static var practica_hecha := false

var _cola: Array[PaqueteFiltro] = []
var _reloj_spawn := 0.8
var _resueltos_nivel := 0


func _ready() -> void:
	add_to_group("gestor_filtro")
	# En los otros modos el ambiente lo arranca el personaje al entrar en
	# escena. Aqui no hay personaje, asi que lo arranca el gestor. Usa el
	# del modo sala porque es la misma sala de servidores.
	SONIDO.iniciar(self, "sala")
	en_practica = con_practica and not practica_hecha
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
	var tope := 1 if en_practica else max_en_cinta
	if _reloj_spawn <= 0.0 and _cola.size() < tope:
		_reloj_spawn = intervalo_actual
		_generar()
	if en_practica:
		_guiar()
		if Input.is_action_just_pressed("ui_accept"):
			terminar_practica()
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
	if en_practica:
		p.espera = true
		p.componer(CASOS_PRACTICA[paso_practica], velocidad_maxima, limite_z)
	else:
		p.componer(_sortear_caso(), velocidad_actual, limite_z)
	p.escapo.connect(_on_escapo)
	_cola.append(p)


func _sortear_caso() -> int:
	var pesos := PESOS_NIVEL_1 if nivel == 1 else PESOS
	var total := 0
	for peso: int in pesos:
		total += peso
	var tirada := randi_range(1, total)
	for caso in range(pesos.size()):
		tirada -= int(pesos[caso])
		if tirada <= 0:
			return caso
	return 0


func _limpiar() -> void:
	for i in range(_cola.size() - 1, -1, -1):
		if not is_instance_valid(_cola[i]) or _cola[i].resuelto:
			_cola.remove_at(i)


func en_puesto() -> PaqueteFiltro:
	## El paquete sobre el que recae el veredicto: el mas adelantado que
	## ya haya entrado en la zona de decision. Null si no hay ninguno.
	var mejor: PaqueteFiltro = null
	for p in _cola:
		if not is_instance_valid(p) or p.resuelto:
			continue
		if p.global_position.z < z_activacion:
			continue
		if mejor == null or p.global_position.z > mejor.global_position.z:
			mejor = p
	return mejor


func cola_visible() -> Array[PaqueteFiltro]:
	## De mas adelantado a mas nuevo, para pintarla en el HUD.
	var salida: Array[PaqueteFiltro] = []
	for p in _cola:
		if is_instance_valid(p) and not p.resuelto:
			salida.append(p)
	salida.sort_custom(func(a: PaqueteFiltro, b: PaqueteFiltro) -> bool:
		return a.global_position.z > b.global_position.z)
	return salida


# --------------------------------------------------------------- practica
var _guia := -1


func _guiar() -> void:
	var p := en_puesto()
	var nueva := p.destino_correcto() if p != null else -1
	if nueva != _guia:
		_guia = nueva
		guia_cambiada.emit(nueva)


func terminar_practica() -> void:
	## Al acabar los cuatro pasos o al saltarla con ENTER.
	if not en_practica:
		return
	en_practica = false
	practica_hecha = true
	for p in _cola:
		if is_instance_valid(p) and not p.resuelto:
			p.resuelto = true
			p.queue_free()
	_cola.clear()
	_guia = -1
	guia_cambiada.emit(-1)
	_reloj_spawn = 1.2
	practica_terminada.emit()
	nivel_cambiado.emit(nivel, velocidad_actual)


func _juzgar_practica(p: PaqueteFiltro, destino: int) -> void:
	## Fallar aqui no cuesta nada: el paquete sigue esperando.
	if destino != p.destino_correcto():
		SONIDO.emitir(self, "error", 0.95)
		practica_fallada.emit(p)
		return
	p.resolver(destino, true)
	_cola.erase(p)
	SONIDO.emitir(self, "confirmar")
	veredicto_resuelto.emit(true, destino, p)
	paso_practica += 1
	_reloj_spawn = 0.7
	if paso_practica >= CASOS_PRACTICA.size():
		terminar_practica()


# --------------------------------------------------------------- decision
func _leer_mando() -> void:
	if bloqueo > 0.0:
		return
	var destino := -1
	for i in range(MANDOS.size()):
		if Input.is_action_just_pressed(MANDOS[i]):
			destino = i
			break
	if destino < 0:
		return
	boton_pulsado.emit(destino)
	var p := en_puesto()
	if p == null:
		return          # pulsar en vacio no hace nada ni castiga
	juzgar(p, destino)


func juzgar(p: PaqueteFiltro, destino: int) -> void:
	if en_practica:
		_juzgar_practica(p, destino)
		return
	var correcto := destino == p.destino_correcto()
	p.resolver(destino, correcto)
	_cola.erase(p)
	if correcto:
		aciertos += 1
		racha += 1
		var ganancia := creditos_por_acierto + mini(racha * bonus_por_racha, max_bonus_racha)
		Creditos.sumar(ganancia)
		# El tono sube con la racha. Asi el oido dice como vas sin tener
		# que apartar la vista de la cinta para leer el marcador, que es
		# justo el momento en que se escapa el paquete siguiente.
		SONIDO.emitir(self, "confirmar", 1.0 + float(mini(racha, 8)) * 0.045)
	else:
		errores += 1
		racha = 0
		bloqueo = bloqueo_error
		bloqueo_iniciado.emit(bloqueo_error)
		_restar_integridad(dano_error)
		SONIDO.emitir(self, "error", 0.95)
	veredicto_resuelto.emit(correcto, destino, p)
	_contar_para_nivel()


func _on_escapo(p: PaqueteFiltro) -> void:
	_cola.erase(p)
	escapados += 1
	racha = 0
	_restar_integridad(dano_escape)
	# Mas grave y mas bajo que el error: no es lo mismo juzgar mal que no
	# llegar a juzgar, y el sonido lo distingue antes que el texto.
	SONIDO.emitir(self, "error", 0.72, -6.0)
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
