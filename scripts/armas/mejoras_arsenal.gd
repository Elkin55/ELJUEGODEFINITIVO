extends Node
## Compras por intento. Recalcula desde fichas base para no acumular multiplicadores.
signal cambio
signal mensaje(texto: String)
const PRECIOS := [60, 110, 180]
const COSTE_SOBRECARGA := 25
var arsenal: Node
var niveles: Array[int] = [0, 0, 0, 0, 0]
var bases: Array[Dictionary] = []
var sobrecarga := 0.0
var enfriamiento := 0.0


func vincular(origen: Node) -> void:
	arsenal = origen
	niveles.resize(arsenal.armas.size())
	for arma in arsenal.armas:
		bases.append({"dano": arma.dano, "dano_sec": arma.dano_sec,
			"dano_lanzado": arma.dano_lanzado, "cadencia": arma.cadencia,
			"cadencia_sec": arma.cadencia_sec, "dispersion": arma.dispersion,
			"dispersion_sec": arma.dispersion_sec})
	arsenal.arma_cambiada.connect(_on_arma)
	cambio.emit()


func _on_arma(_indice: int, _nombre: String) -> void:
	cambio.emit()


func precio_actual() -> int:
	if arsenal.armas[arsenal.actual].defensa != &"":
		return 0
	var nivel: int = niveles[arsenal.actual]
	return PRECIOS[nivel] if nivel < PRECIOS.size() else 0


func comprar_mejora() -> bool:
	if arsenal != null and arsenal.armas[arsenal.actual].defensa != &"":
		mensaje.emit("El filtro bloquea un mensaje por acierto; no necesita mejoras de daño")
		return false
	if arsenal == null or niveles[arsenal.actual] >= PRECIOS.size():
		mensaje.emit("Arma al nivel maximo")
		return false
	if not Creditos.gastar(precio_actual()):
		mensaje.emit("Creditos insuficientes para la mejora")
		return false
	niveles[arsenal.actual] += 1
	_recalcular()
	mensaje.emit("Mejora instalada: +20% dano y mayor precision por nivel")
	cambio.emit()
	return true


func activar_sobrecarga() -> bool:
	if arsenal != null and arsenal.armas[arsenal.actual].defensa != &"":
		mensaje.emit("La sobrecarga no modifica el análisis de enlaces")
		return false
	if arsenal == null or enfriamiento > 0.0 or sobrecarga > 0.0:
		mensaje.emit("Sobrecarga enfriandose")
		return false
	if not Creditos.gastar(COSTE_SOBRECARGA):
		mensaje.emit("Sobrecarga requiere 25 creditos")
		return false
	sobrecarga = 5.0
	enfriamiento = 13.0
	_recalcular()
	cambio.emit()
	return true


func _process(delta: float) -> void:
	enfriamiento = maxf(0.0, enfriamiento - delta)
	if sobrecarga > 0.0:
		sobrecarga = maxf(0.0, sobrecarga - delta)
		if sobrecarga == 0.0:
			_recalcular()
			cambio.emit()


func _recalcular() -> void:
	for i in range(bases.size()):
		var arma: Resource = arsenal.armas[i]
		var base := bases[i]
		var factor := 1.0 + 0.2 * niveles[i]
		if sobrecarga > 0.0:
			factor *= 1.25
		for campo in ["dano", "dano_sec", "dano_lanzado"]:
			arma.set(campo, roundi(base[campo] * factor))
		for campo in ["cadencia", "cadencia_sec"]:
			arma.set(campo, base[campo] * (0.65 if sobrecarga > 0.0 else 1.0))
		for campo in ["dispersion", "dispersion_sec"]:
			arma.set(campo, base[campo] * pow(0.82, niveles[i]))


func _unhandled_key_input(evento: InputEvent) -> void:
	if not evento is InputEventKey or not evento.pressed or evento.echo:
		return
	if arsenal == null or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if arsenal.jugador.vida <= 0:
		return
	if evento.physical_keycode == KEY_U:
		comprar_mejora()
		get_viewport().set_input_as_handled()
	elif evento.physical_keycode == KEY_F:
		activar_sobrecarga()
		get_viewport().set_input_as_handled()
