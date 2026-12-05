extends Node
## Saldo de la sesion: sobrevive a cambios de nivel y reinicios de escena.
## Ambos modos usan esta unica fuente; no se reinicia desde los HUD.
signal cambiaron(total: int, delta: int)

var total: int = 0


func sumar(cantidad: int) -> int:
	if cantidad <= 0:
		return 0
	total += cantidad
	cambiaron.emit(total, cantidad)
	return cantidad


func gastar(cantidad: int) -> bool:
	if cantidad < 0 or cantidad > total:
		return false
	if cantidad > 0:
		total -= cantidad
		cambiaron.emit(total, -cantidad)
	return true


func penalizar(cantidad: int) -> int:
	var descuento := mini(maxi(cantidad, 0), total)
	gastar(descuento)
	return descuento


func nueva_partida() -> void:
	var anterior := total
	total = 0
	cambiaron.emit(total, -anterior)
