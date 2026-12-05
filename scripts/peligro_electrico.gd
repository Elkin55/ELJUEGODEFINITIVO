extends Area3D
## La advertencia amarilla precede a cada descarga. Solo recibe dano el jugador
## que permanece dentro del Area3D, a intervalos y con las pausas del juego.
signal estado_cambiado(activo: bool)
@export var dano: int = 12
@export_range(0.55, 5.0) var intervalo_dano: float = 0.8
@export var periodo: float = 9.0
@export var duracion_descarga: float = 2.5
@export var aviso_previo: float = 1.5
@export var ciclico: bool = true
@onready var aviso: Label3D = $Aviso
@onready var indicador: MeshInstance3D = $Indicador
var activo: bool = false
var _tiempo: float = 0.0
var _forzado: float = 0.0
var _proximo_dano: Dictionary = {}


func _ready() -> void:
	add_to_group("peligros_sala")
	_actualizar_aviso(false)
	body_exited.connect(_salio)


func sobrecargar(segundos: float = 4.0) -> void:
	_forzado = maxf(_forzado, segundos)


func _physics_process(delta: float) -> void:
	_tiempo += delta
	_forzado = maxf(0.0, _forzado - delta)
	var fase := fmod(_tiempo, maxf(periodo, duracion_descarga + aviso_previo + 0.1))
	var encendido := _forzado > 0.0 or (ciclico and fase >= periodo - duracion_descarga)
	if activo != encendido:
		activo = encendido
		estado_cambiado.emit(activo)
	var advertencia := ciclico and fase >= periodo - duracion_descarga - aviso_previo
	_actualizar_aviso(advertencia)
	if not activo:
		return
	for cuerpo in get_overlapping_bodies():
		if not cuerpo.is_in_group("jugador") or not cuerpo.has_method("recibir_dano"):
			continue
		var id := cuerpo.get_instance_id()
		if _tiempo < float(_proximo_dano.get(id, 0.0)):
			continue
		_proximo_dano[id] = _tiempo + intervalo_dano
		cuerpo.recibir_dano(dano, Vector3.ZERO)


func _salio(cuerpo: Node3D) -> void:
	_proximo_dano.erase(cuerpo.get_instance_id())


func _actualizar_aviso(advertencia: bool) -> void:
	var color := Color(1.0, 0.16, 0.12) if activo else Color(1.0, 0.78, 0.12)
	aviso.text = "SOBRECARGA - ALEJATE" if activo else ("PRECAUCION - DESCARGA" if advertencia else "ALTO VOLTAJE")
	aviso.modulate = color if activo or advertencia else Color(0.2, 0.9, 1.0)
	indicador.visible = activo or advertencia
	indicador.transparency = 0.3 + 0.2 * sin(_tiempo * 10.0)
