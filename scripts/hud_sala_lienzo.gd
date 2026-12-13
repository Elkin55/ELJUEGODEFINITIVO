extends Control

## El HUD de la sala de servidores, dibujado con el mismo lenguaje que
## el menu y que el HUD de combate.
##
## Antes eran Label sueltos con un color cada uno y un marco amarillo:
## al lado del menu nuevo parecian dos juegos distintos. Pero el cambio
## de aqui no es solo de aspecto. El HUD viejo decia creditos, racha,
## nivel y vida, y se callaba justo lo que hace falta para jugar:
##
##   * que paquetes vienen por la cinta y cual esta a punto de caerse
##   * que llevas en la mano y a que compuerta va
##
## Sin eso hay que estar mirando la cinta y acordarse de los colores,
## que es exactamente lo que vuelve el modo confuso los primeros minutos.
##
## Reparto de la pantalla:
##
##   arriba izquierda   creditos y racha
##   arriba centro      cola de la cinta
##   arriba derecha     nivel, velocidad de cinta y combo
##   abajo izquierda    integridad y cargas de dash
##   abajo centro       lo que llevas y hacia donde va
##   abajo derecha      controles
##   centro             avisos y sistema caido

const MARGEN := 42.0
const ANCHO_VIDA := 360.0
const ALTO_VIDA := 20.0
const VIDA_POR_TROZO := 10
const ANCHO_DASH := 190.0
const ALTO_DASH := 9.0
const ANCHO_FICHA := 150.0
const ALTO_FICHA := 46.0
const HUECO_FICHA := 10.0
const EN_COLA := 5                ## cuantos paquetes se anuncian a la vez
const URGENTE := 0.76             ## a partir de aqui el paquete se va a caer

var vida := 100
var vida_maxima := 100
var mostrada := 1.0
var rastro := 1.0
var latido := 0.0

var dash := 0.0
var dash_max := 3
var dash_enteras := 0
var destellos: Array[float] = []

var creditos := 0
var racha := 0
var nivel := 1
var velocidad := 1.4
var combo := 0

var cola: Array[Dictionary] = []
var carga: Dictionary = {}
var aviso := ""
var color_aviso := Color.WHITE
var caido := false
var pulso := 0.0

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


func poner_creditos(total: int, nueva_racha: int) -> void:
	creditos = total
	racha = nueva_racha
	queue_redraw()


func poner_nivel(n: int, v: float) -> void:
	nivel = n
	velocidad = v
	queue_redraw()


func poner_combo(golpes: int) -> void:
	combo = golpes
	queue_redraw()


func poner_cola(nueva: Array[Dictionary]) -> void:
	cola = nueva
	queue_redraw()


func poner_carga(nueva: Dictionary) -> void:
	carga = nueva
	queue_redraw()


func poner_aviso(mensaje: String, color: Color) -> void:
	aviso = mensaje
	color_aviso = color
	queue_redraw()


func poner_caido(valor: bool) -> void:
	caido = valor
	queue_redraw()


func _process(p: float) -> void:
	## Aqui se repinta cada cuadro y no solo cuando algo cambia: las
	## barras de la cola avanzan de forma continua mientras la cinta se
	## mueve, asi que no hay ningun cuadro en el que no cambie nada.
	pulso += p
	if rastro > mostrada:
		rastro = maxf(mostrada, rastro - p * 0.55)
	if mostrada <= 0.28:
		latido += p * 6.0
	for i in range(destellos.size()):
		if destellos[i] > 0.0:
			destellos[i] = maxf(0.0, destellos[i] - p * 4.0)
	queue_redraw()


# ----------------------------------------------------------------- dibujo
func _draw() -> void:
	_bandas()
	_encuadre()
	_creditos()
	_cola()
	_nivel()
	_integridad()
	_dash()
	_mano()
	_controles()
	_aviso()
	if caido:
		_caido()


func _bandas() -> void:
	Estilo.velo(self, size.x, 0.0, 300.0, 0.52)
	Estilo.velo(self, size.x, size.y, size.y - 300.0, 0.55)


func _encuadre() -> void:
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
	if racha > 0:
		# La racha solo aparece cuando existe: un "x0" permanente ocupa
		# sitio para no decir nada.
		Estilo.texto(self, Vector2(x, MARGEN + 56), "RACHA x%d" % racha, 16,
			Estilo.AMBAR if racha >= 3 else Estilo.APAGADO, media)


func _cola() -> void:
	## Lo que viene por la cinta, de lo mas urgente a lo mas nuevo. La
	## barrita de debajo es cuanto le queda antes de caerse al final.
	var total: int = mini(cola.size(), EN_COLA)
	var ancho_total: float = total * ANCHO_FICHA + maxf(0.0, float(total - 1)) * HUECO_FICHA
	var x0: float = (size.x - ancho_total) * 0.5
	var y := MARGEN + 18.0
	Estilo.centrado(self, Vector2(0, MARGEN - 2), size.x, "COLA DE LA CINTA",
		12, Estilo.APAGADO, fina)
	if total == 0:
		Estilo.centrado(self, Vector2(0, y + 12), size.x, "CINTA VACIA", 15,
			Estilo.APAGADO, media)
		return
	for i in range(total):
		var p: Dictionary = cola[i]
		var color: Color = p.get("color", Estilo.CIAN)
		var avance := float(p.get("avance", 0.0))
		var caja := Rect2(Vector2(x0 + i * (ANCHO_FICHA + HUECO_FICHA), y),
			Vector2(ANCHO_FICHA, ALTO_FICHA))

		Estilo.tajada(self, caja, 1.0, Estilo.NEGRO * Color(1, 1, 1, 0.8), 12.0)
		Estilo.tajada(self, caja, 1.0, color * Color(1, 1, 1, 0.14), 12.0)
		_contorno(caja, color * Color(1, 1, 1, 0.8 if i == 0 else 0.45), 12.0, 1.0)
		Estilo.texto(self, caja.position + Vector2(20, 9), String(p.get("nombre", "")),
			15, color if i == 0 else color * Color(1, 1, 1, 0.75), media)

		# Barra de recorrido. Se pone roja al final porque ahi es donde
		# el paquete se pierde, no antes.
		var pista := Rect2(caja.position + Vector2(14, ALTO_FICHA - 11.0),
			Vector2(ANCHO_FICHA - 28.0, 4.0))
		Estilo.tajada(self, pista, 1.0, Estilo.TENUE * Color(1, 1, 1, 0.5), 2.0)
		var tinta: Color = Estilo.ROJO if avance >= URGENTE else Estilo.APAGADO
		Estilo.tajada(self, pista, clampf(avance, 0.0, 1.0), tinta, 2.0)
		if avance >= URGENTE:
			# Al borde de perderse, la ficha respira. Nada de parpadeo:
			# en una partida larga el parpadeo cansa y se ignora.
			var vida_pulso: float = 0.35 + 0.35 * sin(pulso * 7.0)
			_contorno(caja, Estilo.ROJO * Color(1, 1, 1, vida_pulso), 12.0, 2.0)


func _nivel() -> void:
	var der := size.x - MARGEN - 2
	Estilo.derecha(self, Vector2(der - 300, MARGEN + 6), 300, "NIVEL", 12,
		Estilo.APAGADO, fina)
	Estilo.derecha(self, Vector2(der - 300, MARGEN + 22), 300, "%02d" % nivel, 26,
		Estilo.HUESO, fuerte)
	Estilo.derecha(self, Vector2(der - 300, MARGEN + 58), 300,
		"CINTA  %.1f M/S" % velocidad, 13, Estilo.APAGADO, fina)
	if combo > 1:
		Estilo.derecha(self, Vector2(der - 300, MARGEN + 82), 300,
			"COMBO x%d" % combo, 22, Estilo.AMBAR, fuerte)


func _integridad() -> void:
	var x := MARGEN + 2
	var y := size.y - MARGEN - 48.0
	Estilo.texto(self, Vector2(x, y - 27), "INTEGRIDAD", 12, Estilo.APAGADO, fina)
	var color := Estilo.CIAN
	if mostrada <= 0.28:
		color = Estilo.ROJO.lerp(Color(1, 1, 1), 0.18 + 0.18 * sin(latido))
	elif mostrada <= 0.55:
		color = Estilo.AMBAR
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
	Estilo.texto(self, Vector2(x + ANCHO_VIDA + 26, y - 8), "%03d" % vida, 34,
		color, fuerte)


func _dash() -> void:
	var x := MARGEN + 2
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


func _mano() -> void:
	## Lo que llevas encima y hacia donde hay que llevarlo. Es el bloque
	## que convierte el modo en jugable sin memorizar colores.
	var ancho := 420.0
	var x: float = (size.x - ancho) * 0.5
	var y := size.y - MARGEN - 96.0
	var caja := Rect2(Vector2(x, y), Vector2(ancho, 64.0))

	if carga.is_empty():
		Estilo.tajada(self, caja, 1.0, Estilo.NEGRO * Color(1, 1, 1, 0.6), 16.0)
		_contorno(caja, Estilo.TENUE, 16.0, 1.0)
		Estilo.texto(self, Vector2(x + 30, y + 14), "SIN CARGA", 20, Estilo.APAGADO, fuerte)
		Estilo.texto(self, Vector2(x + 30, y + 40), "E  JUNTO A UN PAQUETE DE LA CINTA",
			13, Estilo.TENUE, fina)
		return

	var color: Color = carga.get("color", Estilo.CIAN)
	Estilo.tajada(self, caja, 1.0, Estilo.NEGRO * Color(1, 1, 1, 0.82), 16.0)
	Estilo.tajada(self, caja, 1.0, color * Color(1, 1, 1, 0.16), 16.0)
	_contorno(caja, color, 16.0, 2.0)
	Estilo.tajada(self, Rect2(x, y, 7.0, 64.0), 1.0, color, 16.0)

	Estilo.texto(self, Vector2(x + 34, y + 8), "EN MANO", 11, Estilo.APAGADO, fina)
	Estilo.texto(self, Vector2(x + 34, y + 24), String(carga.get("nombre", "")), 26,
		color, fuerte)

	var destino := String(carga.get("destino", ""))
	if destino == "":
		return
	# Flecha al destino, girada segun hacia donde mira la camara, y los
	# metros que faltan. Con esto no hay que buscar la compuerta.
	var centro := Vector2(x + ancho - 54.0, y + 26.0)
	_flecha(centro, float(carga.get("rumbo", 0.0)), 15.0, color)
	Estilo.derecha(self, Vector2(x + ancho - 190.0, y + 8), 108.0, destino, 15,
		Estilo.HUESO, media)
	Estilo.derecha(self, Vector2(x + ancho - 190.0, y + 32), 108.0,
		"%d M" % roundi(float(carga.get("distancia", 0.0))), 15, Estilo.APAGADO, fina)


func _flecha(centro: Vector2, rumbo: float, radio: float, color: Color) -> void:
	var puntos := PackedVector2Array()
	for v: Vector2 in [Vector2(0, -radio), Vector2(radio * 0.72, radio * 0.72),
			Vector2(0, radio * 0.3), Vector2(-radio * 0.72, radio * 0.72)]:
		puntos.append(centro + v.rotated(rumbo))
	draw_colored_polygon(puntos, color)


func _controles() -> void:
	var der := size.x - MARGEN - 2
	Estilo.derecha(self, Vector2(der - 520, size.y - MARGEN - 30), 520,
		"E  AGARRAR / SOLTAR       ESC  PAUSA", 14,
		Estilo.HUESO * Color(1, 1, 1, 0.78), fina)


func _aviso() -> void:
	if aviso == "":
		return
	# Debajo de la cola y por encima del centro: donde ya esta mirando
	# quien acaba de entregar un paquete.
	Estilo.centrado(self, Vector2(0, MARGEN + 86.0), size.x,
		aviso, 24, color_aviso, fuerte)


func _caido() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Estilo.NEGRO * Color(1, 1, 1, 0.72))
	var y := size.y * 0.42
	Estilo.centrado(self, Vector2(0, y), size.x, "SISTEMA CAIDO", 76,
		Estilo.ROJO, fuerte)
	Estilo.centrado(self, Vector2(0, y + 104.0), size.x,
		"R  REINICIAR", 20, Estilo.HUESO * Color(1, 1, 1, 0.75), fina)


func _contorno(caja: Rect2, color: Color, sesgo: float, grosor: float) -> void:
	var x := caja.position.x
	var y := caja.position.y
	var w := caja.size.x
	var h := caja.size.y
	var p := PackedVector2Array([
		Vector2(x + sesgo, y), Vector2(x + sesgo + w, y),
		Vector2(x + w, y + h), Vector2(x, y + h)])
	for n in range(4):
		draw_line(p[n], p[(n + 1) % 4], color, grosor)
