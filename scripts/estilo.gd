class_name Estilo

## Paleta y tipografia del juego, en un solo sitio.
##
## La interfaz esta dibujada a mano (menu, HUD, pantallas de fin), asi
## que un Theme de Godot no sirve: los Theme configuran nodos, y aqui
## casi no hay nodos. Esto es el equivalente para codigo.
##
## Regla de color: el blanco hueso es para leer, el gris apagado para lo
## secundario, y el cian y el magenta SOLO marcan estado. En cuanto el
## color decora, deja de informar y la pantalla se vuelve ruido.

const HUESO := Color(0.91, 0.94, 0.97)
const APAGADO := Color(0.42, 0.47, 0.55)
const TENUE := Color(0.22, 0.26, 0.33)
const NEGRO := Color(0.03, 0.04, 0.06)

const CIAN := Color(0.0, 0.94, 0.82)
const MAGENTA := Color(1.0, 0.18, 0.53)
const AMBAR := Color(1.0, 0.70, 0.13)
const ROJO := Color(1.0, 0.22, 0.34)

## Cuanto se tumban las piezas. Un solo angulo en todo el juego: si cada
## trozo lleva el suyo, deja de parecer un sistema.
const SESGO := 26.0


## Interfaz nueva (menu, pausa, ajustes, resultado y zona 01). Paneles
## solidos de esquina suave, un solo color de marca para el foco y texto
## claro: PANEL contra TEXTO_2 da mas de 7:1 de contraste.
const PANEL := Color(0.075, 0.095, 0.135)
const PANEL_ALTO := Color(0.145, 0.175, 0.235)
const LINEA := Color(0.27, 0.32, 0.41)
const TEXTO := Color(0.95, 0.96, 0.98)
const TEXTO_2 := Color(0.71, 0.76, 0.83)
const FUEGO := Color(1.0, 0.45, 0.16)

const F_TITULO := preload("res://fuentes/BarlowCondensed-Bold.ttf")
const F_FUERTE := preload("res://fuentes/Barlow-SemiBold.ttf")
const F_TEXTO := preload("res://fuentes/Barlow-Medium.ttf")

static var _cajas := {}
static var _degradados := {}


## Letras de la interfaz nueva: titulos, etiquetas y texto corrido.
static func titular() -> FontVariation:
	return _variacion(F_TITULO, 1)


static func etiqueta() -> FontVariation:
	return _variacion(F_FUERTE, 0)


static func cuerpo() -> FontVariation:
	return _variacion(F_TEXTO, 0)


## Las de los HUD de la sala, del combate y del analisis de phishing: la
## misma familia, pero con el espaciado abierto y los tamanos con los que
## estan compuestos. Ocupan algo menos que antes, asi que nada se sale.
static func fuerte() -> FontVariation:
	return _variacion(F_FUERTE, 5)


static func media() -> FontVariation:
	return _variacion(F_FUERTE, 3)


static func fina() -> FontVariation:
	return _variacion(F_TEXTO, 5)


static func _variacion(base: Font, espaciado: int) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = base
	f.spacing_glyph = espaciado
	return f


static func panel(lienzo: CanvasItem, caja: Rect2, fondo := PANEL * Color(1, 1, 1, 0.94),
		borde := Color.TRANSPARENT, grosor := 2, radio := 8) -> void:
	## La unica caja de la interfaz nueva. Los StyleBox se guardan por
	## tamano de trazo y se recolorean: se piden decenas por cuadro.
	var clave := "%d/%d/%s/%s" % [grosor, radio, fondo.to_html(), borde.to_html()]
	if _cajas.size() > 200:
		_cajas.clear()     # los bordes que laten generan colores sin parar
	var estilo: StyleBoxFlat = _cajas.get(clave)
	if estilo == null:
		estilo = StyleBoxFlat.new()
		estilo.bg_color = fondo
		estilo.border_color = borde
		estilo.set_border_width_all(grosor if borde.a > 0.0 else 0)
		estilo.set_corner_radius_all(radio)
		_cajas[clave] = estilo
	lienzo.draw_style_box(estilo, caja)


static func ancho(cadena: String, tam: int, fuente: Font) -> float:
	return fuente.get_string_size(cadena, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x


static func flecha(lienzo: CanvasItem, centro: Vector2, direccion: Vector2, tam: float,
		color: Color) -> void:
	## Dibujada y no escrita: la fuente no trae las cuatro flechas.
	var lado := Vector2(-direccion.y, direccion.x)
	lienzo.draw_colored_polygon(PackedVector2Array([
		centro + direccion * tam,
		centro - direccion * tam * 0.6 + lado * tam * 0.82,
		centro - direccion * tam * 0.6 - lado * tam * 0.82]), color)


static func tecla(lienzo: CanvasItem, pos: Vector2, nombre: String, alto := 30.0) -> float:
	## Una tecla dibujada. Devuelve lo que ocupa, para encadenarlas.
	const DIRECCIONES := {"IZQ": Vector2.LEFT, "ARR": Vector2.UP,
		"DER": Vector2.RIGHT, "ABA": Vector2.DOWN}
	var es_flecha := DIRECCIONES.has(nombre)
	var tam := int(alto * 0.56)
	var letra := etiqueta()
	var w := alto if es_flecha else maxf(alto, ancho(nombre, tam, letra) + 20.0)
	panel(lienzo, Rect2(pos, Vector2(w, alto)), PANEL_ALTO, LINEA, 2, 6)
	if es_flecha:
		flecha(lienzo, pos + Vector2(w, alto) * 0.5, DIRECCIONES[nombre], alto * 0.25, TEXTO)
	else:
		lienzo.draw_string(letra, pos + Vector2(0, alto * 0.5 + tam * 0.36), nombre,
			HORIZONTAL_ALIGNMENT_CENTER, w, tam, TEXTO)
	return w


static func ayuda(lienzo: CanvasItem, pos: Vector2, pares: Array) -> void:
	## Fila de teclas con su accion: [[["ARR","ABA"], "Elegir"], ...]
	var x := pos.x
	var letra := cuerpo()
	for par: Array in pares:
		for nombre: String in par[0]:
			x += tecla(lienzo, Vector2(x, pos.y), nombre) + 5.0
		x += 5.0
		texto(lienzo, Vector2(x, pos.y + 3), String(par[1]), 19, TEXTO_2, letra)
		x += ancho(String(par[1]), 19, letra) + 30.0


static func opcion(lienzo: CanvasItem, caja: Rect2, titulo: String, nota: String,
		foco: float, tam := 34) -> void:
	## Una opcion de menu. La elegida se rellena entera con el color de
	## marca y se escribe en oscuro: se distingue por forma y no solo por
	## color. Las demas son texto suelto, sin caja que compita.
	if foco > 0.01:
		panel(lienzo, Rect2(caja.position, Vector2(lerpf(caja.size.x * 0.9, caja.size.x, foco),
			caja.size.y)), FUEGO * Color(1, 1, 1, snappedf(foco, 0.05)))
	var x := caja.position.x + 24.0
	var tinta := TEXTO.lerp(NEGRO, foco)
	var suave := TEXTO_2.lerp(NEGRO, foco)
	var alto_nota := 26.0 if nota != "" else 0.0
	var y := caja.position.y + (caja.size.y - tam * 1.2 - alto_nota) * 0.5
	texto(lienzo, Vector2(x, y), titulo, tam, tinta, titular())
	if nota != "":
		texto(lienzo, Vector2(x, y + tam * 1.2), nota, 20, suave, cuerpo())


static func texto(lienzo: CanvasItem, arriba_izq: Vector2, cadena: String,
		tam: int, color: Color, fuente: Font) -> void:
	## draw_string coloca la linea base, no la esquina. Se corrige aqui
	## para poder pensar toda la pantalla en esquinas.
	lienzo.draw_string(fuente, arriba_izq + Vector2(0, fuente.get_ascent(tam)),
		cadena, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, color)


static func derecha(lienzo: CanvasItem, arriba_izq: Vector2, tope: float,
		cadena: String, tam: int, color: Color, fuente: Font) -> void:
	## Alinear por ancho y no midiendo: con spacing_glyph la medida se
	## queda corta y el texto se sale por el borde.
	lienzo.draw_string(fuente, arriba_izq + Vector2(0, fuente.get_ascent(tam)),
		cadena, HORIZONTAL_ALIGNMENT_RIGHT, tope, tam, color)


static func velo(lienzo: CanvasItem, ancho_velo: float, borde: float, fin: float,
		alfa: float) -> void:
	## Oscurece en degradado desde un borde de la pantalla hacia dentro,
	## para que los datos se lean sobre escenarios claros.
	##
	## Con textura y no por tiras: las tiras se solapaban un pixel y cada
	## solape se veia como una raya horizontal sobre todo el juego.
	var caja := Rect2(0.0, minf(borde, fin), ancho_velo, absf(fin - borde))
	lienzo.draw_texture_rect(_degradado(borde > fin), caja, false,
		Color(NEGRO.r, NEGRO.g, NEGRO.b, alfa))


static func _degradado(hacia_arriba: bool) -> GradientTexture2D:
	if not _degradados.has(hacia_arriba):
		var g := Gradient.new()
		g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.width = 4
		t.height = 256
		t.fill_from = Vector2(0, 1 if hacia_arriba else 0)
		t.fill_to = Vector2(0, 0 if hacia_arriba else 1)
		_degradados[hacia_arriba] = t
	return _degradados[hacia_arriba]


static func centrado(lienzo: CanvasItem, arriba_izq: Vector2, tope: float,
		cadena: String, tam: int, color: Color, fuente: Font) -> void:
	## Centrar por ancho, por el mismo motivo que derecha(): medir la
	## cadena a mano se queda corto con spacing_glyph y el texto acaba
	## descuadrado justo en los titulos grandes.
	lienzo.draw_string(fuente, arriba_izq + Vector2(0, fuente.get_ascent(tam)),
		cadena, HORIZONTAL_ALIGNMENT_CENTER, tope, tam, color)


static func tajada(lienzo: CanvasItem, caja: Rect2, parte: float,
		color: Color, sesgo := SESGO) -> void:
	## El paralelogramo tumbado que se repite en todo el juego: vida,
	## cargas de dash y bandas del menu son la misma forma a distinta
	## escala.
	var x := caja.position.x
	var y := caja.position.y
	var w := caja.size.x * parte
	var h := caja.size.y
	lienzo.draw_colored_polygon(PackedVector2Array([
		Vector2(x + sesgo, y), Vector2(x + sesgo + w, y),
		Vector2(x + w, y + h), Vector2(x, y + h)]), color)
