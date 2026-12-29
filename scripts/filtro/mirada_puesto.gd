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

@export var giro_maximo := 11.0      ## grados a cada lado
@export var cabeceo_maximo := 7.0    ## grados arriba y abajo
@export var suavizado := 6.0

var _base: Vector3


func _ready() -> void:
	_base = rotation_degrees


func _process(delta: float) -> void:
	var v := get_viewport().get_visible_rect().size
	if v.x <= 0.0 or v.y <= 0.0:
		return
	# Del centro de la pantalla a [-1, 1] en cada eje.
	var m := get_viewport().get_mouse_position()
	var dx := clampf((m.x / v.x - 0.5) * 2.0, -1.0, 1.0)
	var dy := clampf((m.y / v.y - 0.5) * 2.0, -1.0, 1.0)
	var deseada := Vector3(_base.x - dy * cabeceo_maximo,
		_base.y - dx * giro_maximo, _base.z)
	rotation_degrees = rotation_degrees.lerp(deseada, clampf(delta * suavizado, 0.0, 1.0))
