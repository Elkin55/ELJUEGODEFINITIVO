extends Control

## Mira dinamica de la zona de combate.
##
## No es una cruz fija pintada encima: el hueco del centro dice, en todo
## momento, lo precisa que es la proxima bala. Es la forma que tiene un
## shooter de contarte la dispersion sin escribirtela en pantalla.
##
## De donde sale la idea. De ULTRAKILL se copia el trazo: lineas finas,
## sin relleno, con contorno negro duro para que se lean igual sobre un
## suelo claro que sobre una sombra, y un punto central que no se mueve
## nunca para que sepas donde esta el centro aunque las aspas esten
## abiertas. De Resident Evil se copia el comportamiento: la mira se abre
## al moverte y tarda un momento en cerrarse cuando paras, de modo que
## quedarte quieto un segundo antes de disparar se siente como una
## decision y no como un detalle.
##
## El hueco es una suma, toda en pixeles:
##   base del arma   lo que el arma abre de serie (dispersion en grados)
##   carrera         cuanto te estas moviendo por el suelo
##   aire            saltar y caer abren mas que correr
##   retroceso       cada disparo da un golpe seco que luego decae
##
## Para armas de cuerpo a cuerpo la cruz gira 45 grados y se cierra: es
## un rombo, no una cruz. Asi distingues de un vistazo si lo que llevas
## dispara o golpea, sin mirar el nombre del arma abajo.

const COLOR_BASE := Color(0.92, 0.95, 1.0)
const COLOR_GOLPE := Color(1.0, 0.22, 0.28)
const COLOR_CRITICO := Color(1.0, 0.3, 0.72)
const COLOR_MUERTE := Color(1.0, 0.52, 0.1)
const COLOR_PARRY := Color(0.2, 1.0, 0.85)
const SOMBRA := Color(0.0, 0.0, 0.0, 0.8)

## Hueco minimo: aunque estes quieto y con la pistola, la mira nunca se
## cierra del todo. Si se cierra tapa justo lo que quieres ver.
@export var hueco_minimo := 5.0
@export var largo_aspa := 7.0
@export var grosor := 2.0
## Pixeles de hueco por grado de dispersion del arma.
@export var por_grado := 1.6
## Pixeles de hueco a velocidad de carrera completa.
@export var por_carrera := 7.0
@export var por_aire := 6.0
## Lo que abre cada disparo, y lo rapido que se vuelve a cerrar.
@export var patada := 9.0
@export var cierre_patada := 34.0
## Cuanto tarda el hueco en seguir al objetivo. Mas alto = mas seco.
@export var respuesta := 16.0

var jugador: Node = null
var arsenal: Node = null
var hueco := 6.0
var retroceso := 0.0
var base_arma := 0.0
var cuerpo := false
var tinte := 0.0
var color_tinte := COLOR_GOLPE


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hueco = hueco_minimo
	await get_tree().process_frame
	var lista := get_tree().get_nodes_in_group("jugador")
	if lista.is_empty():
		return
	jugador = lista[0]
	arsenal = jugador.find_child("Arsenal", true, false)
	if arsenal == null:
		return
	arsenal.arma_cambiada.connect(_on_arma)
	arsenal.golpe_confirmado.connect(_on_golpe)
	arsenal.enemigo_abatido.connect(_on_abatido)
	if arsenal.has_signal("disparo"):
		arsenal.disparo.connect(_on_disparo)
	if arsenal.has_signal("parry_logrado"):
		arsenal.parry_logrado.connect(_on_parry)
	_on_arma(arsenal.actual, "")


func _on_arma(indice: int, _nombre: String) -> void:
	if arsenal == null or indice >= arsenal.armas.size():
		return
	var a = arsenal.armas[indice]
	base_arma = a.dispersion * por_grado
	cuerpo = a.tipo == 0   # DatosArma.Tipo.CUERPO
	retroceso = 0.0
	queue_redraw()


func _on_disparo(dispersion: float) -> void:
	# El golpe es mayor cuanto mas abre el arma: la escopeta sacude la
	# mira mucho mas que la pistola sin tener que escribir un caso por arma.
	retroceso = minf(retroceso + patada * (0.6 + dispersion * 0.12), 46.0)


func _on_golpe(critico: bool) -> void:
	color_tinte = COLOR_CRITICO if critico else COLOR_GOLPE
	tinte = 1.0


func _on_abatido() -> void:
	color_tinte = COLOR_MUERTE
	tinte = 1.0


func _on_parry() -> void:
	color_tinte = COLOR_PARRY
	tinte = 1.0


func _process(p: float) -> void:
	retroceso = maxf(0.0, retroceso - cierre_patada * p)
	tinte = maxf(0.0, tinte - p * 3.4)

	var objetivo := hueco_minimo + base_arma + retroceso
	if jugador != null:
		if jugador.has_method("velocidad_plana"):
			var v: float = jugador.velocidad_plana()
			var tope: float = maxf(1.0, jugador.get("velocidad_suelo"))
			objetivo += por_carrera * clampf(v / tope, 0.0, 1.4)
		if jugador.has_method("is_on_floor") and not jugador.is_on_floor():
			objetivo += por_aire

	# Suavizado exponencial: independiente de los fps, y deja que abrir
	# sea seco mientras cerrar se siente como recuperar el pulso.
	hueco = lerpf(hueco, objetivo, 1.0 - exp(-respuesta * p))
	queue_redraw()


func _draw() -> void:
	var centro := size * 0.5
	var color := COLOR_BASE.lerp(color_tinte, tinte)
	# El rombo del cuerpo a cuerpo no necesita tanto hueco: el alcance es
	# corto y lo que importa es ver al enemigo, no apuntarle fino.
	var d: float = hueco * (0.7 if cuerpo else 1.0)
	var ejes: Array[Vector2] = [
		Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]
	if cuerpo:
		var k := 0.7071
		ejes = [Vector2(k, k), Vector2(-k, k), Vector2(k, -k), Vector2(-k, -k)]

	for e in ejes:
		var a: Vector2 = centro + e * d
		var b: Vector2 = a + e * largo_aspa
		# Contorno primero y aspa encima: sin esto la mira desaparece
		# sobre las paredes claras de la arena.
		draw_line(a, b, SOMBRA, grosor + 2.0, true)
	for e in ejes:
		var a: Vector2 = centro + e * d
		var b: Vector2 = a + e * largo_aspa
		draw_line(a, b, color, grosor, true)

	# El punto central nunca se mueve: es la referencia fija cuando las
	# aspas estan abiertas de par en par.
	draw_circle(centro, 2.4, SOMBRA)
	draw_circle(centro, 1.3, color)
