extends Camera3D

## Mirada del operador en la cabina. El cuerpo no se mueve: esto solo
## inclina la cabeza un poco siguiendo al raton.
##
## No captura el raton a proposito. Capturarlo obligaria a coordinar el
## modo del cursor con la pausa y con el menu, y el modo no lo necesita:
## aqui no se apunta a nada, solo se lee. Leyendo la posicion del cursor
## se consigue lo unico que hacia falta, que la cabeza acompane y la
## cabina no parezca una foto.
##
## Los limites son estrechos y deliberados. Con giro libre se puede
## acabar mirando a una pared mientras la cinta sigue trayendo paquetes,
## y perder por no estar mirando no es una derrota que ensene nada.

@export var giro_maximo := 8.0      ## grados a cada lado
@export var cabeceo_maximo := 3.0    ## grados arriba y abajo
@export var suavizado := 6.0

## Adonde se vuelve la cabeza cuando el tutorial senala una salida: grados
## de cabeceo y giro, en el orden de PaqueteFiltro.Destino.
const HACIA_SALIDA := [Vector2(0, 6), Vector2(1, 0), Vector2(0, -6), Vector2(-1, 0)]
## Durante el tutorial se mira un poco mas arriba: asi la banda de texto
## queda por encima de los rotulos de las salidas y no los tapa.
const CABECEO_TUTORIAL := 3.0

var _base: Vector3
var _senal := Vector2.ZERO
var _gestor: GestorFiltro
var _mirando: Vector3
var _temblor := 0.0
var _reloj := 0.0
var _ruido := FastNoiseLite.new()


func _ready() -> void:
	_base = rotation_degrees
	_mirando = _base
	_ruido.frequency = 1.0
	_gestor = get_tree().get_first_node_in_group("gestor_filtro") as GestorFiltro
	if _gestor != null:
		_gestor.guia_cambiada.connect(func(destino: int) -> void:
			_senal = HACIA_SALIDA[destino] if destino >= 0 else Vector2.ZERO)


func _process(delta: float) -> void:
	var v := get_viewport().get_visible_rect().size
	if v.x <= 0.0 or v.y <= 0.0:
		return
	# Del centro de la pantalla a [-1, 1] en cada eje.
	var m := get_viewport().get_mouse_position()
	var dx := clampf((m.x / v.x - 0.5) * 2.0, -1.0, 1.0)
	var dy := clampf((m.y / v.y - 0.5) * 2.0, -1.0, 1.0)
	var alza := 0.0
	if _gestor != null and _gestor.tutorial.activo():
		alza = CABECEO_TUTORIAL
		dy = 0.0   # con el raton abajo la banda volveria a tapar los rotulos
	var deseada := Vector3(_base.x - dy * cabeceo_maximo + _senal.x + alza,
		_base.y - dx * giro_maximo + _senal.y, _base.z)
	_mirando = _mirando.lerp(deseada, clampf(delta * suavizado, 0.0, 1.0))
	rotation_degrees = _mirando + _sacudida(delta)


func sacudir(fuerza: float) -> void:
	## Se acumula: varias explosiones seguidas tiemblan mas que una.
	_temblor = minf(1.0, _temblor + fuerza)


func _sacudida(delta: float) -> Vector3:
	if _temblor <= 0.0:
		return Vector3.ZERO
	_reloj += delta
	_temblor = maxf(0.0, _temblor - delta * 1.3)
	# Al cuadrado: el golpe se nota y la cola no marea. Y manda el ajuste
	# de sacudida del jugador, que puede ser cero.
	var opciones := get_node_or_null("/root/Opciones")
	var ajuste: float = opciones.sacudida if opciones != null else 1.0
	var f := _temblor * _temblor * ajuste
	var t := _reloj * 14.0
	return Vector3(_ruido.get_noise_2d(t, 0.0), _ruido.get_noise_2d(t, 50.0),
		_ruido.get_noise_2d(t, 100.0) * 1.4) * 7.0 * f
