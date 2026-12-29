extends Control

## HUD del modo Filtro, con el mismo lenguaje dibujado que el resto del
## juego (ver estilo.gd): marcas de corte, versalitas muy espaciadas,
## tajadas inclinadas y el color reservado al estado.
##
## La pieza que manda es el bloque EN DECISION del centro. Las etiquetas
## 3D de los paquetes sirven para ver lo que viene, pero son pequenas y
## estan lejos; la lectura con la que se decide tiene que estar grande y
## siempre en el mismo sitio, porque el jugador no puede permitirse
## buscarla con los ojos mientras la cinta avanza.
##
## Reparto de la pantalla:
##
##   arriba izquierda   creditos
##   arriba centro      cola de la cinta
##   arriba derecha     nivel, velocidad y precision
##   abajo izquierda    integridad del firewall
##   abajo centro       EN DECISION y las dos teclas
##   abajo derecha      recordatorio de la regla
##   centro             aviso del ultimo veredicto

const MARGEN := 42.0
const ANCHO_VIDA := 280.0
const ALTO_VIDA := 20.0
const VIDA_POR_TROZO := 10
## Cabe la peor cabecera: una IP de quince cifras y un puerto de cuatro.
const ANCHO_FICHA := 222.0
const ALTO_FICHA := 40.0
const HUECO_FICHA := 9.0
const EN_COLA := 5

var creditos := 0
var nivel := 1
var velocidad := 2.0
var precision := 1.0
var integridad := 100
var integridad_maxima := 100
var mostrada := 1.0
var rastro := 1.0
var latido := 0.0

var cola: Array[Dictionary] = []
var actual: Dictionary = {}
var bloqueo := 0.0
var bloqueo_total := 0.25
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


func _process(p: float) -> void:
	pulso += p
	if rastro > mostrada:
		rastro = maxf(mostrada, rastro - p * 0.55)
	if mostrada <= 0.28:
		latido += p * 6.0
	if bloqueo > 0.0:
		bloqueo = maxf(0.0, bloqueo - p)
	queue_redraw()


func poner_integridad(valor: int, maxima: int) -> void:
	integridad_maxima = maxi(1, maxima)
	integridad = clampi(valor, 0, integridad_maxima)
	var f := float(integridad) / float(integridad_maxima)
	if f > mostrada:
		rastro = f
	mostrada = f


func bloquear(segundos: float) -> void:
	bloqueo_total = maxf(0.01, segundos)
	bloqueo = segundos


# ----------------------------------------------------------------- dibujo
func _draw() -> void:
	Estilo.velo(self, size.x, 0.0, 300.0, 0.52)
	Estilo.velo(self, size.x, size.y, size.y - 320.0, 0.58)
	_encuadre()
	_creditos()
	_cola()
	_nivel()
	_integridad()
	_decision()
	_regla()
	_aviso()
	if caido:
		_caido()


func _encuadre() -> void:
	var der := size.x - MARGEN
	var aba := size.y - MARGEN
	var brazo := 26.0
	for e in [[Vector2(MARGEN, MARGEN), 1, 1], [Vector2(der, MARGEN), -1, 1],
			[Vector2(MARGEN, aba), 1, -1], [Vector2(der, aba), -1, -1]]:
		var o: Vector2 = e[0]
		draw_line(o, o + Vector2(e[1] * brazo, 0), Estilo.APAGADO * Color(1, 1, 1, 0.5), 2.0)
		draw_line(o, o + Vector2(0, e[2] * brazo), Estilo.APAGADO * Color(1, 1, 1, 0.5), 2.0)


func _creditos() -> void:
	var x := MARGEN + 2
	Estilo.texto(self, Vector2(x, MARGEN + 6), "CREDITOS", 12, Estilo.APAGADO, fina)
	Estilo.texto(self, Vector2(x, MARGEN + 22), "%04d" % creditos, 26, Estilo.CIAN, fuerte)


func _cola() -> void:
	var total: int = mini(cola.size(), EN_COLA)
	Estilo.centrado(self, Vector2(0, MARGEN - 2), size.x, "ENTRANDO POR LA CINTA",
		12, Estilo.APAGADO, fina)
	if total == 0:
		return
	var ancho_total: float = total * ANCHO_FICHA + maxf(0.0, float(total - 1)) * HUECO_FICHA
	var x0: float = (size.x - ancho_total) * 0.5
	var y := MARGEN + 18.0
	for i in range(total):
		var p: Dictionary = cola[i]
		var avance := float(p.get("avance", 0.0))
		var en_puesto := bool(p.get("en_puesto", false))
		var caja := Rect2(Vector2(x0 + i * (ANCHO_FICHA + HUECO_FICHA), y),
			Vector2(ANCHO_FICHA, ALTO_FICHA))
		# El que ya esta en el puesto va en hueso; los que aun vienen,
		# apagados. El color NO dice si es malicioso: eso lo decide el
		# jugador leyendo, que es de lo que va el modo.
		var tinta: Color = Estilo.HUESO if en_puesto else Estilo.APAGADO
		Estilo.tajada(self, caja, 1.0, Estilo.NEGRO * Color(1, 1, 1, 0.8), 11.0)
		_contorno(caja, tinta * Color(1, 1, 1, 0.75 if en_puesto else 0.35), 11.0, 1.0)
		Estilo.texto(self, caja.position + Vector2(18, 7),
			String(p.get("corta", "")), 13, tinta, media)
		var pista := Rect2(caja.position + Vector2(13, ALTO_FICHA - 10.0),
			Vector2(ANCHO_FICHA - 26.0, 3.0))
		Estilo.tajada(self, pista, 1.0, Estilo.TENUE * Color(1, 1, 1, 0.5), 2.0)
		Estilo.tajada(self, pista, clampf(avance, 0.0, 1.0),
			Estilo.ROJO if avance >= 0.8 else Estilo.APAGADO, 2.0)


func _nivel() -> void:
	var der := size.x - MARGEN - 2
	Estilo.derecha(self, Vector2(der - 300, MARGEN + 6), 300, "NIVEL", 12,
		Estilo.APAGADO, fina)
	Estilo.derecha(self, Vector2(der - 300, MARGEN + 22), 300, "%02d" % nivel, 26,
		Estilo.HUESO, fuerte)
	Estilo.derecha(self, Vector2(der - 300, MARGEN + 58), 300,
		"CINTA  %.1f M/S" % velocidad, 13, Estilo.APAGADO, fina)
	var color := Estilo.CIAN
	if precision < 0.75:
		color = Estilo.ROJO
	elif precision < 0.92:
		color = Estilo.AMBAR
	Estilo.derecha(self, Vector2(der - 300, MARGEN + 78), 300,
		"PRECISION  %d%%" % roundi(precision * 100.0), 15, color, media)


func _integridad() -> void:
	var x := MARGEN + 2
	var y := size.y - MARGEN - 48.0
	Estilo.texto(self, Vector2(x, y - 27), "INTEGRIDAD DEL FIREWALL", 12,
		Estilo.APAGADO, fina)
	var color := Estilo.CIAN
	if mostrada <= 0.28:
		color = Estilo.ROJO.lerp(Color(1, 1, 1), 0.18 + 0.18 * sin(latido))
	elif mostrada <= 0.55:
		color = Estilo.AMBAR
	var total: int = maxi(1, ceili(float(integridad_maxima) / float(VIDA_POR_TROZO)))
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
	Estilo.texto(self, Vector2(x + ANCHO_VIDA + 18, y - 8), "%03d" % integridad, 34,
		color, fuerte)


func _decision() -> void:
	## El bloque grande: la cabecera del paquete que toca juzgar, partida
	## en campos con su etiqueta. Partida y no en una linea corrida
	## porque la regla se decide mirando DOS campos, y hay que poder
	## saltar de uno a otro sin releer.
	var ancho := 720.0
	var alto := 136.0
	var x: float = (size.x - ancho) * 0.5
	var y := size.y - MARGEN - 180.0
	var caja := Rect2(Vector2(x, y), Vector2(ancho, alto))

	if actual.is_empty():
		Estilo.tajada(self, caja, 1.0, Estilo.NEGRO * Color(1, 1, 1, 0.6), 20.0)
		_contorno(caja, Estilo.TENUE, 20.0, 1.0)
		Estilo.centrado(self, Vector2(x, y + 48), ancho, "SIN PAQUETE EN EL PUESTO",
			18, Estilo.APAGADO, media)
		Estilo.centrado(self, Vector2(x, y + 76), ancho,
			"ESPERA AL SIGUIENTE", 13, Estilo.TENUE, fina)
		return

	var acento := Estilo.CIAN if bloqueo <= 0.0 else Estilo.ROJO
	Estilo.tajada(self, caja, 1.0, Estilo.NEGRO * Color(1, 1, 1, 0.86), 20.0)
	_contorno(caja, acento, 20.0, 2.0)
	Estilo.tajada(self, Rect2(x, y, 7.0, alto), 1.0, acento, 20.0)
	Estilo.texto(self, Vector2(x + 34, y + 8), "EN DECISION", 11, Estilo.APAGADO, fina)

	# Tres campos con su etiqueta encima. Los anchos NO son iguales: una
	# IP ocupa el triple que un numero de puerto, y repartiendo a tercios
	# el origen se comia al puerto.
	var campos := [
		[34.0, 268.0, "ORIGEN", String(actual.get("origen", ""))],
		[318.0, 104.0, "PUERTO", str(actual.get("puerto", 0))],
		[438.0, 256.0, "CARGA", "%s  %d KB" % [
			String(actual.get("carga", "")).to_upper(), int(actual.get("tamano", 0))]],
	]
	for campo in campos:
		var cx: float = x + float(campo[0])
		Estilo.texto(self, Vector2(cx, y + 30), String(campo[2]), 11, Estilo.TENUE, fina)
		# Por ancho, para que una IP larga no se salga de su columna.
		draw_string(fuerte, Vector2(cx, y + 46 + fuerte.get_ascent(22)),
			String(campo[3]), HORIZONTAL_ALIGNMENT_LEFT, float(campo[1]), 22,
			Estilo.HUESO)

	# Las cuatro salidas, en el mismo orden fisico que las flechas del
	# teclado y cada una del color de su rampa en el escenario. Lo que se
	# acaba memorizando es el color y la direccion, no el texto.
	var salidas := [
		[Vector2(-1, 0), "CUARENTENA"],
		[Vector2(0, -1), "RED INTERNA"],
		[Vector2(1, 0), "CIFRADO"],
		[Vector2(0, 1), "INCINERAR"],
	]
	var paso := (ancho - 48.0) / 4.0
	for i in range(salidas.size()):
		var cx: float = x + 34.0 + paso * i
		var col: Color = PaqueteFiltro.COLOR_DESTINO[i]
		if bloqueo > 0.0:
			col = col.darkened(0.55)
		_flecha(Vector2(cx + 10, y + 100), salidas[i][0] as Vector2, 9.0, col)
		Estilo.texto(self, Vector2(cx + 26, y + 90), String(salidas[i][1]), 12, col, media)

	if bloqueo > 0.0:
		# El castigo se ve: una barra que se vacia sobre el bloque.
		var parte := clampf(bloqueo / bloqueo_total, 0.0, 1.0)
		Estilo.tajada(self, Rect2(x, y + alto, ancho, 5.0), parte, Estilo.ROJO, 10.0)
		Estilo.centrado(self, Vector2(x, y + alto + 8), ancho, "PUESTO BLOQUEADO", 12,
			Estilo.ROJO, fina)


func _flecha(centro: Vector2, direccion: Vector2, tam: float, color: Color) -> void:
	## Dibujada, no escrita. Las flechas como caracter dependen de que la
	## fuente las traiga, y la del HUD no cubre las cuatro.
	var lado := Vector2(-direccion.y, direccion.x)
	draw_colored_polygon(PackedVector2Array([
		centro + direccion * tam,
		centro - direccion * tam * 0.6 + lado * tam * 0.82,
		centro - direccion * tam * 0.6 - lado * tam * 0.82,
	]), color)


func _regla() -> void:
	var der := size.x - MARGEN - 2
	# La regla, en el mismo orden de prioridad en que la aplica el codigo.
	# Una clausula por linea: en una sola linea se metia debajo del bloque
	# de decision y se recortaba, y ademas asi el orden se lee de arriba
	# abajo. Cada una lleva el color de su salida.
	var lineas := [
		["1  EJECUTABLE: INCINERAR", PaqueteFiltro.Destino.INCINERADOR],
		["2  ADMIN DE FUERA: CUARENTENA", PaqueteFiltro.Destino.CUARENTENA],
		["3  CERT, KEY O PEM: CIFRADO", PaqueteFiltro.Destino.CIFRADO],
		["4  LO DEMAS: RED INTERNA", PaqueteFiltro.Destino.RED],
	]
	var y := size.y - MARGEN - 136.0
	for i in range(lineas.size()):
		var color: Color = PaqueteFiltro.COLOR_DESTINO[int(lineas[i][1])]
		Estilo.derecha(self, Vector2(der - 360, y + i * 23.0), 360,
			String(lineas[i][0]), 13, color, media)
	Estilo.derecha(self, Vector2(der - 360, size.y - MARGEN - 30), 360,
		"PUERTOS DE ADMIN: 22, 445, 3389", 12, Estilo.APAGADO, media)


func _aviso() -> void:
	if aviso == "":
		return
	Estilo.centrado(self, Vector2(0, MARGEN + 86.0), size.x, aviso, 24, color_aviso, fuerte)


func _caido() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Estilo.NEGRO * Color(1, 1, 1, 0.72))
	var y := size.y * 0.42
	Estilo.centrado(self, Vector2(0, y), size.x, "FIREWALL PERFORADO", 68,
		Estilo.ROJO, fuerte)
	Estilo.centrado(self, Vector2(0, y + 96.0), size.x,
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
