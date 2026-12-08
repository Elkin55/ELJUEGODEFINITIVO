extends Control

## Las cargas de dash, con el mismo lenguaje que la barra de vida:
## tajadas inclinadas, contorno negro y nada de esquinas redondeadas.
##
## Una carga a medias no se pinta apagada del todo: se rellena de
## izquierda a derecha segun se recarga, para que puedas calcular si te
## da tiempo a esquivar otra vez sin mirar el reloj. Y cuando una carga
## termina de llenarse pega un destello corto, que es la forma mas barata
## de avisar sin meter un sonido ni un texto.

const INCLINACION := 6.0
const SEPARACION := 9.0
const BORDE := Color(0.0, 0.0, 0.0, 0.92)
const VACIA := Color(0.11, 0.09, 0.14, 0.85)
const LISTA := Color(1.0, 0.25, 0.75)
const CARGANDO := Color(0.45, 0.12, 0.38)
const DESTELLO := Color(1.0, 0.85, 1.0)

var cargas := 0.0
var maximo := 3
var enteras_antes := 0
var brillos: Array[float] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func preparar(tope: int) -> void:
	maximo = maxi(1, tope)
	brillos.clear()
	for i in range(maximo):
		brillos.append(0.0)
	queue_redraw()


func poner(valor: float) -> void:
	var enteras := int(floor(valor))
	# Solo destella la carga que acaba de completarse, no todas.
	if enteras > enteras_antes:
		for i in range(enteras_antes, mini(enteras, brillos.size())):
			brillos[i] = 1.0
	enteras_antes = enteras
	cargas = valor
	queue_redraw()


func _process(p: float) -> void:
	var vivo := false
	for i in range(brillos.size()):
		if brillos[i] > 0.0:
			brillos[i] = maxf(0.0, brillos[i] - p * 4.0)
			vivo = true
	if vivo:
		queue_redraw()


func _draw() -> void:
	var ancho: float = (size.x - SEPARACION * (maximo - 1)) / float(maximo)
	var alto := size.y
	for i in range(maximo):
		var x := i * (ancho + SEPARACION)
		var parte := clampf(cargas - float(i), 0.0, 1.0)
		_tajada(x, ancho, alto, 1.0, BORDE, 2.0)
		_tajada(x, ancho, alto, 1.0, VACIA, 0.0)
		if parte > 0.0:
			var c := LISTA if parte >= 1.0 else CARGANDO
			if i < brillos.size() and brillos[i] > 0.0:
				c = c.lerp(DESTELLO, brillos[i])
			_tajada(x, ancho, alto, parte, c, 0.0)


func _tajada(x: float, ancho: float, alto: float, parte: float,
		color: Color, margen: float) -> void:
	var w := ancho * parte
	draw_colored_polygon(PackedVector2Array([
		Vector2(x - margen + INCLINACION, -margen),
		Vector2(x - margen + INCLINACION + w + margen * 2.0, -margen),
		Vector2(x - margen + w + margen * 2.0, alto + margen),
		Vector2(x - margen, alto + margen),
	]), color)
