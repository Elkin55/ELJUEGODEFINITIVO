extends Control

## Panel de armas del HUD: la silueta del arma dibujada a linea, como en
## los shooters de los noventa. No es una imagen: se dibuja con codigo,
## asi que no hace falta exportar iconos y se tinta al instante.

const CIAN := Color(0.0, 0.95, 0.9)
const APAGADO := Color(0.25, 0.4, 0.5, 0.55)

## Cada arma como una lista de trazos; cada trazo es una lista de puntos
## en coordenadas 0..1 sobre la caja del panel.
const SILUETAS := {
	5: [  # Filtro: escudo y sobre, herramienta de bloqueo de mensajes.
		[[0.5, 0.12], [0.79, 0.24], [0.74, 0.62], [0.5, 0.87], [0.26, 0.62], [0.21, 0.24], [0.5, 0.12]],
		[[0.33, 0.33], [0.67, 0.33], [0.67, 0.58], [0.33, 0.58], [0.33, 0.33], [0.5, 0.47], [0.67, 0.33]],
	],
	0: [  # puno: guante cerrado de perfil
		[[0.18, 0.62], [0.18, 0.40], [0.26, 0.31], [0.55, 0.28], [0.68, 0.36],
		 [0.70, 0.60], [0.60, 0.70], [0.26, 0.70], [0.18, 0.62]],
		[[0.33, 0.31], [0.33, 0.44]], [[0.45, 0.29], [0.45, 0.43]],
		[[0.57, 0.30], [0.57, 0.44]],
		[[0.70, 0.46], [0.84, 0.50], [0.84, 0.60], [0.70, 0.60]],
	],
	1: [  # cuchillo
		[[0.10, 0.62], [0.30, 0.62], [0.33, 0.56], [0.80, 0.40], [0.90, 0.36],
		 [0.80, 0.33], [0.33, 0.44], [0.30, 0.38], [0.10, 0.38], [0.10, 0.62]],
		[[0.30, 0.38], [0.30, 0.62]],
		[[0.14, 0.44], [0.26, 0.44]], [[0.14, 0.56], [0.26, 0.56]],
	],
	2: [  # pistola
		[[0.16, 0.30], [0.74, 0.30], [0.74, 0.44], [0.40, 0.44], [0.37, 0.52],
		 [0.33, 0.74], [0.18, 0.74], [0.22, 0.48], [0.16, 0.44], [0.16, 0.30]],
		[[0.20, 0.34], [0.70, 0.34]],
		[[0.37, 0.52], [0.30, 0.52]],
		[[0.74, 0.34], [0.86, 0.34], [0.86, 0.40], [0.74, 0.40]],
	],
	3: [  # escopeta: dos canones
		[[0.06, 0.38], [0.92, 0.38], [0.92, 0.45], [0.06, 0.45], [0.06, 0.38]],
		[[0.06, 0.46], [0.78, 0.46], [0.78, 0.52], [0.06, 0.52], [0.06, 0.46]],
		[[0.14, 0.52], [0.14, 0.70], [0.30, 0.70], [0.26, 0.52]],
		[[0.30, 0.52], [0.52, 0.52], [0.52, 0.60], [0.34, 0.60]],
		[[0.86, 0.36], [0.86, 0.47]],
	],
	4: [  # ametralladora
		[[0.08, 0.34], [0.72, 0.34], [0.72, 0.50], [0.08, 0.50], [0.08, 0.34]],
		[[0.72, 0.38], [0.94, 0.38], [0.94, 0.45], [0.72, 0.45]],
		[[0.18, 0.50], [0.16, 0.78], [0.30, 0.78], [0.30, 0.50]],
		[[0.40, 0.50], [0.40, 0.64], [0.50, 0.64], [0.50, 0.50]],
		[[0.30, 0.28], [0.52, 0.28], [0.52, 0.34]],
		[[0.78, 0.40], [0.90, 0.40]], [[0.78, 0.43], [0.90, 0.43]],
	],
}

var arma := 0
var destello := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(230, 120)


func poner_arma(i: int) -> void:
	arma = i
	destello = 1.0
	queue_redraw()


func _process(p: float) -> void:
	if destello > 0.0:
		destello = maxf(0.0, destello - p * 3.0)
		queue_redraw()


func _draw() -> void:
	var caja := size
	var trazos: Array = SILUETAS.get(arma, [])
	var color := CIAN.lerp(Color.WHITE, destello)
	var grosor := 2.0 + destello * 1.5

	# marco del panel
	var marco := PackedVector2Array([
		Vector2(0, 0), Vector2(caja.x, 0), Vector2(caja.x, caja.y),
		Vector2(0, caja.y), Vector2(0, 0)])
	draw_polyline(marco, APAGADO, 1.0)

	for trazo in trazos:
		var puntos := PackedVector2Array()
		for q in trazo:
			puntos.append(Vector2(q[0] * caja.x, q[1] * caja.y))
		if puntos.size() >= 2:
			draw_polyline(puntos, color, grosor, true)
