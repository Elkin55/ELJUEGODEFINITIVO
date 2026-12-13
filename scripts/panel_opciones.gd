extends Control

## Panel de ajustes: aqui vive el estado, el dibujo esta en
## opciones_lienzo.gd.
##
## Cada ajuste lleva su nota y su valor de fabrica para que el panel de
## la derecha pueda explicarlo. Un deslizador suelto no dice nunca que
## hace, y "SUAVIZADO 0.35" no significa nada hasta que alguien cuenta
## que es lo que retrasa el giro.
##
## Los valores se guardan en cuanto los mueves: no hay boton de aceptar
## porque no hay nada que confirmar, se oye y se ve al momento.

## min, max y paso solo aplican a las barras. La casilla no los usa.
const FILAS := [
	{
		"clave": "sensibilidad", "grupo": "RATON", "texto": "SENSIBILIDAD",
		"min": 0.02, "max": 1.0, "paso": 0.01, "formato": "pct", "defecto": 0.22,
		"nota": "Cuanto gira la camara por cada centimetro de raton. Si te pasas de largo al apuntar a un robot quieto, esta alta; si no llegas a girarte cuando te atacan por detras, esta baja.",
	},
	{
		"clave": "suavizado", "grupo": "RATON", "texto": "SUAVIZADO",
		"min": 0.0, "max": 0.8, "paso": 0.05, "formato": "pct", "defecto": 0.0,
		"nota": "Redondea el giro a cambio de responder mas tarde. Queda suave para grabar, pero en la zona de combate cada decima cuenta: por eso viene en cero.",
	},
	{
		"clave": "invertir_y", "grupo": "RATON", "texto": "INVERTIR EJE Y",
		"tipo": "casilla", "defecto": false,
		"nota": "Mover el raton hacia arriba pasa a mirar hacia abajo, como en los simuladores de vuelo. Si no vienes de ahi, dejalo desactivado.",
	},
	{
		"clave": "fov", "grupo": "CAMARA", "texto": "CAMPO DE VISION",
		"min": 60.0, "max": 110.0, "paso": 1.0, "formato": "grados", "defecto": 76.0,
		"nota": "Cuanto ves a los lados. Abrirlo ayuda a esquivar en la arena porque ves venir al que te flanquea, pero encoge a los enemigos lejanos y cuesta mas afinar.",
	},
	{
		"clave": "balanceo_camara", "grupo": "CAMARA", "texto": "BALANCEO",
		"min": 0.0, "max": 2.0, "paso": 0.1, "formato": "factor", "defecto": 1.0,
		"nota": "Cuanto se inclina la camara al correr y al derrapar. Da sensacion de velocidad; si te marea, bajalo a cero y el movimiento queda plano.",
	},
	{
		"clave": "sacudida", "grupo": "CAMARA", "texto": "SACUDIDA",
		"min": 0.0, "max": 2.0, "paso": 0.1, "formato": "factor", "defecto": 1.0,
		"nota": "Golpe de camara al disparar y al recibir dano. Es lo que da peso a la escopeta; en cero se dispara mas comodo pero todo pega igual de flojo.",
	},
	{
		"clave": "volumen", "grupo": "SONIDO", "texto": "VOLUMEN GENERAL",
		"min": 0.0, "max": 1.0, "paso": 0.05, "formato": "pct", "defecto": 0.8,
		"nota": "Manda sobre los tres de abajo. Es el unico que silencia el juego entero.",
	},
	{
		"clave": "vol_musica", "grupo": "SONIDO", "texto": "MUSICA Y AMBIENTE",
		"min": 0.0, "max": 1.0, "paso": 0.05, "formato": "pct", "defecto": 0.7,
		"nota": "El zumbido de la sala de servidores y de la nave. Bajalo si quieres oir mejor por donde se acerca cada robot.",
	},
	{
		"clave": "vol_efectos", "grupo": "SONIDO", "texto": "EFECTOS",
		"min": 0.0, "max": 1.0, "paso": 0.05, "formato": "pct", "defecto": 1.0,
		"nota": "Disparos, pasos, golpes y robots. De este canal depende enterarte de que te estan dando, asi que no conviene bajarlo mucho.",
	},
	{
		"clave": "vol_interfaz", "grupo": "SONIDO", "texto": "INTERFAZ Y AVISOS",
		"min": 0.0, "max": 1.0, "paso": 0.05, "formato": "pct", "defecto": 0.9,
		"nota": "Menus, el aviso de cada aparicion y la pantalla de muerte. Suena por encima del combate a proposito: son las senales que no te puedes perder.",
	},
]

## Al mover un volumen se dispara un sonido de ese mismo canal, para que
## oigas lo que estas ajustando y no tengas que salir a comprobarlo.
const MUESTRA := {
	"volumen": "seleccion",
	"vol_efectos": "impacto",
	"vol_interfaz": "seleccion",
}

signal cerrado

var opciones: Node
var lienzo: Control
var seleccion := 0
var arrastrando := -1
var _ultima_muestra := -1000


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	opciones = get_node_or_null("/root/Opciones")
	lienzo = $Lienzo
	_refrescar()


func _color(grupo: String) -> Color:
	match grupo:
		"RATON":
			return Estilo.CIAN
		"CAMARA":
			return Estilo.AMBAR
		_:
			return Estilo.MAGENTA


func _refrescar() -> void:
	if opciones == null or lienzo == null:
		return
	var salida: Array[Dictionary] = []
	for d: Dictionary in FILAS:
		var grupo := String(d["grupo"])
		var copia := {
			"grupo": grupo, "texto": d["texto"], "nota": d["nota"],
			"tipo": String(d.get("tipo", "barra")), "color": _color(grupo),
		}
		if copia["tipo"] == "casilla":
			var activa := bool(opciones.get(d["clave"]))
			copia["activa"] = activa
			copia["valor"] = "SI" if activa else "NO"
			copia["defecto"] = "SI" if bool(d["defecto"]) else "NO"
		else:
			var v := float(opciones.get(d["clave"]))
			copia["parte"] = inverse_lerp(float(d["min"]), float(d["max"]), v)
			copia["valor"] = _formato(d, v)
			copia["defecto"] = _formato(d, float(d["defecto"]))
		salida.append(copia)
	lienzo.poner(salida, seleccion)


func _formato(d: Dictionary, v: float) -> String:
	match String(d.get("formato", "pct")):
		"grados":
			return "%d" % roundi(v)
		"factor":
			return "x%.1f" % v
		_:
			# Porcentaje: "72" se entiende de un vistazo, "0.72" no.
			return "%d%%" % roundi(inverse_lerp(float(d["min"]), float(d["max"]), v) * 100.0)


# -------------------------------------------------------------- cambios
func _marcar(i: int) -> void:
	if i < 0 or i == seleccion:
		return
	seleccion = i
	_sonar("seleccion")
	_refrescar()


func _fijar(d: Dictionary, v: float) -> void:
	if is_equal_approx(float(opciones.get(d["clave"])), v):
		return
	opciones.set(d["clave"], v)
	opciones.guardar()
	_refrescar()
	_muestra(String(d["clave"]))


func _mover(signo: int) -> void:
	var d: Dictionary = FILAS[seleccion]
	if String(d.get("tipo", "barra")) == "casilla":
		_alternar()
		return
	var v := float(opciones.get(d["clave"])) + signo * float(d["paso"])
	_fijar(d, clampf(v, float(d["min"]), float(d["max"])))


func _alternar() -> void:
	var d: Dictionary = FILAS[seleccion]
	if String(d.get("tipo", "barra")) != "casilla":
		return
	opciones.set(d["clave"], not bool(opciones.get(d["clave"])))
	opciones.guardar()
	_sonar("confirmar")
	_refrescar()


func _restablecer() -> void:
	var d: Dictionary = FILAS[seleccion]
	if String(d.get("tipo", "barra")) == "casilla":
		opciones.set(d["clave"], bool(d["defecto"]))
		opciones.guardar()
	else:
		_fijar(d, float(d["defecto"]))
	_sonar("confirmar")
	_refrescar()


func _ajustar_con_raton(i: int, x: float) -> void:
	var d: Dictionary = FILAS[i]
	if String(d.get("tipo", "barra")) == "casilla":
		return
	var parte: float = lienzo.parte_en(i, x)
	var minimo := float(d["min"])
	var paso := float(d["paso"])
	# Se engancha al paso para que el numero no quede en 0.37 cuando la
	# barra va de cinco en cinco.
	var v := minimo + roundf(lerpf(0.0, float(d["max"]) - minimo, parte) / paso) * paso
	_fijar(d, clampf(v, minimo, float(d["max"])))


func _sonar(evento: String) -> void:
	preload("res://scripts/audio/sonido_juego.gd").emitir(self, evento)


func _muestra(clave: String) -> void:
	## Solo para los volumenes, y con freno: moviendo la barra salen
	## treinta eventos por segundo y sonaria a metralleta.
	if not MUESTRA.has(clave):
		return
	var ahora := Time.get_ticks_msec()
	if ahora - _ultima_muestra < 160:
		return
	_ultima_muestra = ahora
	_sonar(String(MUESTRA[clave]))


# --------------------------------------------------------------- entrada
func _gui_input(evento: InputEvent) -> void:
	if evento is InputEventMouseButton and evento.button_index == MOUSE_BUTTON_LEFT:
		if evento.pressed:
			var i: int = lienzo.fila_en(evento.position)
			if i >= 0:
				_marcar(i)
				arrastrando = i
				_ajustar_con_raton(i, evento.position.x)
		else:
			arrastrando = -1
	elif evento is InputEventMouseMotion:
		if arrastrando >= 0:
			_ajustar_con_raton(arrastrando, evento.position.x)
		else:
			var bajo: int = lienzo.fila_en(evento.position)
			_marcar(bajo)


func _unhandled_input(e: InputEvent) -> void:
	if not visible:
		return
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	get_viewport().set_input_as_handled()
	match e.keycode:
		KEY_UP, KEY_W:
			_marcar(maxi(0, seleccion - 1))
		KEY_DOWN, KEY_S:
			_marcar(mini(FILAS.size() - 1, seleccion + 1))
		KEY_LEFT, KEY_A:
			_mover(-1)
		KEY_RIGHT, KEY_D:
			_mover(1)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			_alternar()
		KEY_R:
			_restablecer()
		KEY_ESCAPE:
			cerrar()


func abrir() -> void:
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refrescar()


func cerrar() -> void:
	visible = false
	arrastrando = -1
	cerrado.emit()
