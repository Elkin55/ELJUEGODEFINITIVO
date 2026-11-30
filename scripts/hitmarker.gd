extends Control

## Hitmarker: las cuatro aspas que saltan en la mira cuando le das a un
## enemigo. Dibujado por codigo, asi que escala a cualquier resolucion y
## se tinta al instante segun el tipo de golpe.

const BLANCO := Color(1.0, 1.0, 1.0)
const CRITICO := Color(1.0, 0.25, 0.7)
const MUERTE := Color(1.0, 0.45, 0.1)

var vida := 0.0            ## 1 = recien dado, 0 = apagado
var color := BLANCO
var salto := 1.0           ## cuanto se separan las aspas
var grosor := 3.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func golpe(critico: bool) -> void:
	vida = 1.0
	color = CRITICO if critico else BLANCO
	salto = 1.4 if critico else 1.0
	grosor = 4.0 if critico else 3.0
	set_process(true)
	queue_redraw()


func mato() -> void:
	## Al matar el aspa es mas grande y naranja: se nota el remate.
	vida = 1.0
	color = MUERTE
	salto = 1.9
	grosor = 5.0
	set_process(true)
	queue_redraw()


func _process(p: float) -> void:
	vida = maxf(0.0, vida - p * 4.5)
	queue_redraw()
	if vida <= 0.0:
		set_process(false)


func _draw() -> void:
	if vida <= 0.0:
		return
	var centro := size * 0.5
	# Al aparecer estan separadas y se cierran hacia el centro mientras
	# se desvanecen: ese movimiento es el que se percibe como impacto.
	var fuera: float = (7.0 + 13.0 * vida) * salto
	var largo: float = 7.0 + 4.0 * vida
	var c := color
	c.a = vida
	var diagonales: Array[Vector2] = [
		Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]
	for d in diagonales:
		var a: Vector2 = centro + d * fuera
		var b: Vector2 = a + d * largo
		draw_line(a, b, c, grosor * (0.6 + 0.4 * vida), true)
