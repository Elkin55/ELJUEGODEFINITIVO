class_name Buses
extends RefCounted

## Tres buses de audio creados en caliente, sin tocar project.godot.
##
## El proyecto venia con un solo bus (Master), asi que el deslizador de
## volumen bajaba todo a la vez: no se podia apagar el ambiente sin
## quedarse tambien sin disparos. AudioServer.add_bus() los crea al
## arrancar el juego, igual que Fundido monta su CanvasLayer, y asi
## project.godot sigue siendo igual para los tres del equipo.
##
##   MUSICA     ambiente y musica de fondo
##   EFECTOS    disparos, pasos, golpes, robots
##   INTERFAZ   menus, avisos de aparicion y pantalla de muerte
##
## Los tres mandan al Master, que sigue siendo el volumen general.

const MUSICA := "Musica"
const EFECTOS := "Efectos"
const INTERFAZ := "Interfaz"
const CANALES: Array[String] = [MUSICA, EFECTOS, INTERFAZ]

## Etiquetas para el menu de configuracion, en el mismo orden.
const NOMBRES := {
	MUSICA: "MUSICA Y AMBIENTE",
	EFECTOS: "EFECTOS",
	INTERFAZ: "INTERFAZ Y AVISOS",
}


static func montar() -> void:
	## Idempotente: se puede llamar desde varios sitios sin duplicar nada.
	for nombre in CANALES:
		if AudioServer.get_bus_index(nombre) != -1:
			continue
		var i := AudioServer.bus_count
		AudioServer.add_bus(i)
		AudioServer.set_bus_name(i, nombre)
		AudioServer.set_bus_send(i, "Master")


static func indice(nombre: String) -> int:
	## Si alguien pide un bus antes de montar, lo monta y luego responde.
	var i := AudioServer.get_bus_index(nombre)
	if i == -1:
		montar()
		i = AudioServer.get_bus_index(nombre)
	return maxi(i, 0)


static func nivel(nombre: String, valor: float) -> void:
	_fijar(indice(nombre), valor)


static func maestro(valor: float) -> void:
	_fijar(0, valor)


static func _fijar(i: int, valor: float) -> void:
	var v := clampf(valor, 0.0, 1.0)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
	AudioServer.set_bus_mute(i, v <= 0.0)
