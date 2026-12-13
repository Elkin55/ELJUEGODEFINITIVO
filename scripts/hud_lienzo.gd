extends Control

## El HUD de combate, dibujado a mano con el mismo lenguaje que el menu.
##
## Si el menu es el puesto de control, el HUD es el mismo instrumento
## montado en el casco: iguales reglas finas, iguales versalitas muy
## espaciadas, igual sesgo en las piezas y el color reservado al estado.
## Antes esto eran Label sueltos con colores distintos cada uno, y se
## notaba que el menu y la partida eran dos juegos diferentes.
##
## Reparto de la pantalla, pactado para que no se pise nada:
##
##   arriba izquierda   creditos
##   arriba centro      avisos y barra del jefe        (modulo de Richard)
##   arriba derecha     mejoras de arsenal             (modulo de Richard)
##   abajo izquierda    integridad y cargas de dash
##   abajo derecha      arma y velocidad
##   centro             mira y marcador de impacto
##
## Las cuatro esquinas quedan libres a proposito: ahi van las marcas de
## encuadre, y el centro de la pantalla no lleva nada que estorbe.

const MARGEN := 42.0
const ANCHO_VIDA := 420.0
const ALTO_VIDA := 20.0
const VIDA_POR_TROZO := 10
const ANCHO_DASH := 210.0
const ALTO_DASH := 9.0

var vida := 150
var vida_maxima := 150
var mostrada := 1.0
var rastro := 1.0
var latido := 0.0

var dash := 0.0
var dash_max := 3
var dash_enteras := 0
var destellos: Array[float] = []

var arma := ""
var ranura := 0
var ranuras := 5
var velocidad := 0
var creditos := 0

var fuerte: FontVariation
var media: FontVariation
var fina: FontVariation


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	fuerte = Estilo.fuerte()
	media = Estilo.media()
	fina = Estilo.fina()


# ------------------------------------------------------------------ datos
func poner_vida(actual: int, maxima: int) -> void:
	vida_maxima = maxi(1, maxima)
	vida = clampi(actual, 0, vida_maxima)
	var f := float(vida) / float(vida_maxima)
	if f > mostrada:
		rastro = f
	mostrada = f
	queue_redraw()


func preparar_dash(tope: int) -> void:
	dash_max = maxi(1, tope)
	destellos.clear()
	for i in range(dash_max):
		destellos.append(0.0)


func poner_dash(valor: float) -> void:
	var enteras := int(floor(valor))
	if enteras > dash_enteras:
		for i in range(dash_enteras, mini(enteras, destellos.size())):
			destellos[i] = 1.0
	dash_enteras = enteras
	dash = valor
	queue_redraw()


func poner_arma(indice: int, nombre: String, total: int) -> void:
	ranura = indice
	arma = nombre
	ranuras = total
	queue_redraw()


func poner_velocidad(v: int) -> void:
	if v != velocidad:
		velocidad = v
		queue_redraw()


func poner_creditos(total: int) -> void:
	creditos = total
	queue_redraw()


func _process(p: float) -> void:
	var cambio := false
	if rastro > mostrada:
		# El rastro espera un instante y luego cae. Ese retardo es lo que
		# hace que el golpe se lea como golpe y no como un numero menor.
		rastro = maxf(mostrada, rastro - p * 0.55)
		cambio = true
	if mostrada <= 0.28:
		latido += p * 6.0
		cambio = true
	for i in range(destellos.size()):
		if destellos[i] > 0.0:
			destellos[i] = maxf(0.0, destellos[i] - p * 4.0)
			cambio = true
	if cambio:
		queue_redraw()


# ----------------------------------------------------------------- dibujo
func _draw() -> void:
	# Mismo velo que el HUD de la sala, por el mismo motivo: las paredes
	# claras de la arena se comen las versalitas grises de las esquinas.
	Estilo.velo(self, size.x, 0.0, 260.0, 0.45)
	Estilo.velo(self, size.x, size.y, size.y - 300.0, 0.5)
	_encuadre()
	_creditos()
	_integridad()
	_dash()
	_arma()


func _encuadre() -> void:
	## Marcas de corte en las esquinas, cortas y tenues. Encuadran la
	## imagen sin robar sitio ni tapar enemigos.
	var m := MARGEN
	var der := size.x - m
	var aba := size.y - m
	var brazo := 26.0
	for e in [[Vector2(m, m), 1, 1], [Vector2(der, m), -1, 1],
			[Vector2(m, aba), 1, -1], [Vector2(der, aba), -1, -1]]:
		var o: Vector2 = e[0]
		draw_line(o, o + Vector2(e[1] * brazo, 0), Estilo.APAGADO * Color(1, 1, 1, 0.5), 2.0)
		draw_line(o, o + Vector2(0, e[2] * brazo), Estilo.APAGADO * Color(1, 1, 1, 0.5), 2.0)


func _creditos() -> void:
	var x := MARGEN + 2
	Estilo.texto(self, Vector2(x, MARGEN + 6), "CREDITOS", 12, Estilo.APAGADO, fina)
	Estilo.texto(self, Vector2(x, MARGEN + 22), "%04d" % creditos, 26, Estilo.CIAN, fuerte)


func _integridad() -> void:
	var x := MARGEN + 2
	var y := size.y - MARGEN - 48.0
	Estilo.texto(self, Vector2(x, y - 27), "INTEGRIDAD", 12, Estilo.APAGADO, fina)

	var color := Estilo.CIAN
	if mostrada <= 0.28:
		color = Estilo.ROJO
	elif mostrada <= 0.55:
		color = Estilo.AMBAR
	# En peligro la barra respira. No parpadea: eso cansa en una partida
	# larga y deja de avisar porque te acostumbras.
	if mostrada <= 0.28:
		color = color.lerp(Color(1, 1, 1), 0.18 + 0.18 * sin(latido))

	var total: int = maxi(1, ceili(float(vida_maxima) / float(VIDA_POR_TROZO)))
	var sep := 3.0
	var ancho: float = (ANCHO_VIDA - sep * (total - 1)) / float(total)
	for i in range(total):
		var caja := Rect2(Vector2(x + i * (ancho + sep), y), Vector2(ancho, ALTO_VIDA))
		Estilo.tajada(self, caja.grow(2.0), 1.0, Color(0, 0, 0, 0.9), 8.0)
		Estilo.tajada(self, caja, 1.0, Color(0.09, 0.10, 0.13, 0.85), 8.0)
		var lleno := clampf(mostrada * total - i, 0.0, 1.0)
		var lleno_rastro := clampf(rastro * total - i, 0.0, 1.0)
		if lleno_rastro > lleno:
			Estilo.tajada(self, caja, lleno_rastro, Color(0.85, 0.12, 0.22, 0.85), 8.0)
		if lleno > 0.0:
			Estilo.tajada(self, caja, lleno, color, 8.0)

	Estilo.texto(self, Vector2(x + ANCHO_VIDA + 26, y - 8), "%03d" % vida, 34, color, fuerte)


func _dash() -> void:
	var x := MARGEN + 2
	# Bien separado de la integridad: dos bloques pegados se leen como
	# uno solo y dejas de distinguir cual es cual de un vistazo.
	var y := size.y - MARGEN - 124.0
	Estilo.texto(self, Vector2(x, y - 17), "DASH", 11, Estilo.APAGADO, fina)
	var sep := 8.0
	var ancho: float = (ANCHO_DASH - sep * (dash_max - 1)) / float(dash_max)
	for i in range(dash_max):
		var caja := Rect2(Vector2(x + i * (ancho + sep), y), Vector2(ancho, ALTO_DASH))
		Estilo.tajada(self, caja.grow(2.0), 1.0, Color(0, 0, 0, 0.9), 5.0)
		Estilo.tajada(self, caja, 1.0, Color(0.11, 0.09, 0.14, 0.85), 5.0)
		var parte := clampf(dash - float(i), 0.0, 1.0)
		if parte > 0.0:
			var c: Color = Estilo.MAGENTA if parte >= 1.0 else Color(0.45, 0.12, 0.38)
			if i < destellos.size() and destellos[i] > 0.0:
				c = c.lerp(Color(1, 0.85, 1), destellos[i])
			Estilo.tajada(self, caja, parte, c, 5.0)


func _arma() -> void:
	var der := size.x - MARGEN - 2
	var y := size.y - MARGEN - 104.0
	Estilo.derecha(self, Vector2(der - 420, y - 18), 420, "ARMA", 12, Estilo.APAGADO, fina)
	Estilo.derecha(self, Vector2(der - 420, y), 420, arma, 30, Estilo.HUESO, fuerte)

	# Ranuras: la activa es una tajada llena, el resto son numeros.
	var ancho := 30.0
	var sep := 7.0
	var total := ranuras * ancho + (ranuras - 1) * sep
	var x0 := der - total
	for i in range(ranuras):
		var caja := Rect2(Vector2(x0 + i * (ancho + sep), y + 44), Vector2(ancho, 22))
		if i == ranura:
			Estilo.tajada(self, caja, 1.0, Estilo.CIAN, 6.0)
			Estilo.texto(self, caja.position + Vector2(12, 3), str(i + 1), 15,
				Estilo.NEGRO, fuerte)
		else:
			Estilo.tajada(self, caja, 1.0, Color(0, 0, 0, 0.55), 6.0)
			Estilo.texto(self, caja.position + Vector2(12, 3), str(i + 1), 15,
				Estilo.APAGADO, media)

	Estilo.derecha(self, Vector2(der - 420, y + 74), 420,
		"VEL  %04d" % velocidad, 13, Estilo.APAGADO, fina)
