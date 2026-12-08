extends Control

## Barra de vida de la zona de combate, dibujada por codigo.
##
## Tres ideas prestadas, cada una por un motivo concreto:
##
## Resident Evil parte la vida en segmentos en vez de pintar una franja
## lisa. Un numero hay que leerlo; los segmentos se cuentan de un
## vistazo, en mitad de un tiroteo, sin apartar la vista del centro de la
## pantalla. Y el color pasa por tres estados (bien, aviso, peligro), que
## es informacion que llega antes que cualquier cifra.
##
## De los juegos de lucha viene el rastro: cuando te pegan, la barra real
## baja al instante pero queda detras una sombra roja que la persigue un
## momento. Eso te dice cuanto acabas de perder, no solo cuanto te queda.
##
## De ULTRAKILL vienen los bordes: segmentos inclinados, sin esquinas
## redondeadas, con contorno negro grueso. Nada de degradados suaves.

const INCLINACION := 7.0        ## cuanto se tumban los segmentos, en px
const SEPARACION := 3.0
const BORDE := Color(0.0, 0.0, 0.0, 0.92)
const HUECO := Color(0.09, 0.10, 0.13, 0.85)
const RASTRO := Color(0.85, 0.12, 0.22, 0.85)

## Umbrales de estado, como fraccion de la vida maxima.
const AVISO := 0.55
const PELIGRO := 0.28
const COLOR_BIEN := Color(0.0, 0.95, 0.85)
const COLOR_AVISO := Color(1.0, 0.72, 0.15)
const COLOR_PELIGRO := Color(1.0, 0.22, 0.34)

## Cuanta vida cubre cada segmento. Con 150 de vida salen 15 trozos.
@export var vida_por_segmento := 10

var maxima := 150
var actual := 150
var mostrada := 1.0          ## fraccion que se esta pintando ahora
var rastro := 1.0            ## la sombra roja que va por detras
var latido := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func poner(nueva: int, tope: int) -> void:
	maxima = maxi(1, tope)
	actual = clampi(nueva, 0, maxima)
	var f := float(actual) / float(maxima)
	# El rastro solo se queda atras cuando pierdes vida. Al curarte sube
	# de golpe con la barra, que si no parece que la curacion va lenta.
	if f > mostrada:
		rastro = f
	mostrada = f
	queue_redraw()


func _process(p: float) -> void:
	if rastro > mostrada:
		# Espera un instante y luego cae; ese retardo es lo que hace que
		# el golpe se lea como golpe.
		rastro = maxf(mostrada, rastro - p * 0.55)
		queue_redraw()
	if mostrada <= PELIGRO:
		latido += p * 6.0
		queue_redraw()


func _draw() -> void:
	var total: int = maxi(1, ceili(float(maxima) / float(vida_por_segmento)))
	var ancho: float = (size.x - SEPARACION * (total - 1)) / float(total)
	var alto := size.y
	var color := COLOR_BIEN
	if mostrada <= PELIGRO:
		color = COLOR_PELIGRO
	elif mostrada <= AVISO:
		color = COLOR_AVISO
	# En peligro la barra respira. No parpadea de golpe, que cansa: sube
	# y baja de brillo despacio.
	if mostrada <= PELIGRO:
		color = color.lerp(Color(1, 1, 1), 0.18 + 0.18 * sin(latido))

	for i in range(total):
		var x := i * (ancho + SEPARACION)
		var llenado := clampf(mostrada * total - i, 0.0, 1.0)
		var llenado_rastro := clampf(rastro * total - i, 0.0, 1.0)
		_segmento(x, ancho, alto, 1.0, BORDE, 2.0)
		_segmento(x, ancho, alto, 1.0, HUECO, 0.0)
		if llenado_rastro > llenado:
			_segmento(x, ancho, alto, llenado_rastro, RASTRO, 0.0)
		if llenado > 0.0:
			_segmento(x, ancho, alto, llenado, color, 0.0)


func _segmento(x: float, ancho: float, alto: float, parte: float,
		color: Color, margen: float) -> void:
	## Un paralelogramo tumbado a la derecha. El margen negativo dibuja el
	## contorno: el mismo trapecio un poco mas grande, por detras.
	var w := ancho * parte
	var puntos := PackedVector2Array([
		Vector2(x - margen + INCLINACION, -margen),
		Vector2(x - margen + INCLINACION + w + margen * 2.0, -margen),
		Vector2(x - margen + w + margen * 2.0, alto + margen),
		Vector2(x - margen, alto + margen),
	])
	draw_colored_polygon(puntos, color)
