extends RefCounted

const CARPETA := "res://audio/"
const HZ := 22050
const EFECTOS := {
	"paso_metal": 0.20, "paso_concreto": 0.18, "recarga": 0.88,
	"salto": 0.18, "aterrizaje": 0.24, "dash": 0.30, "deslizamiento": 0.60,
	"golpe": 0.18, "impacto": 0.16, "robot_apagado": 0.65,
	"recoger": 0.18, "entrega": 0.40, "error": 0.36, "oleada": 0.75,
	"seleccion": 0.065, "confirmar": 0.19, "cambio_arma": 0.18,
	"ambiente_sala": 8.0, "ambiente_arena": 8.0, "ambiente_lobby": 8.0,
}

const APARICIONES := {
	"aparicion_killer": 0.36,
	"aparicion_tirador": 0.55,
	"aparicion_tanque": 0.90,
}

func generar_apariciones() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CARPETA))
	for nombre: String in APARICIONES:
		_generar_clip(nombre, APARICIONES[nombre])

func generar() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CARPETA))
	for nombre: String in EFECTOS:
		_generar_clip(nombre, EFECTOS[nombre])
	generar_apariciones()
	_importar_disparo()
	var error := DirAccess.copy_absolute("C:/Users/a/Downloads/Juego.Muerte_cleaned.wav", ProjectSettings.globalize_path(CARPETA + "muerte.wav"))
	assert(error == OK, "No se pudo copiar el audio de muerte")
	print("AUDIO_GENERADO ", EFECTOS.size() + APARICIONES.size(), " sinteticos y 2 proporcionados")

func _generar_clip(nombre: String, duracion: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(nombre)
	var muestras := PackedFloat32Array()
	muestras.resize(int(HZ * duracion))
	var filtrado := 0.0
	var pico := 0.001
	for i in range(muestras.size()):
		var t := float(i) / HZ
		var ruido := rng.randf_range(-1.0, 1.0)
		filtrado = lerpf(filtrado, ruido, 0.12)
		var x := _muestra(nombre, t, duracion, ruido, filtrado)
		if not nombre.begins_with("ambiente"):
			x *= minf(t / 0.003, 1.0) * minf((duracion - t) / 0.015, 1.0)
		muestras[i] = x
		pico = maxf(pico, absf(x))
	var datos := PackedByteArray()
	datos.resize(muestras.size() * 2)
	for i in range(muestras.size()):
		datos.encode_s16(i * 2, int(clampf(muestras[i] * 0.72 / pico, -1.0, 1.0) * 32767.0))
	var audio := AudioStreamWAV.new()
	audio.format = AudioStreamWAV.FORMAT_16_BITS
	audio.mix_rate = HZ
	audio.data = datos
	assert(audio.save_to_wav(CARPETA + nombre + ".wav") == OK)

func _pulso(t: float, inicio: float, caida: float) -> float:
	return exp(-(t - inicio) * caida) if t >= inicio else 0.0

func _muestra(nombre: String, t: float, d: float, ruido: float, bajo: float) -> float:
	match nombre:
		"aparicion_killer":
			return (sin(TAU * (460.0 * t - 330.0 * t * t)) * 0.55 + bajo * 0.5) * exp(-t * 6.0) * (0.65 + 0.35 * sin(TAU * 26.0 * t))
		"aparicion_tirador":
			var x := 0.0
			for j in range(3):
				var local := t - float(j) * 0.16
				if local >= 0.0:
					x += sin(TAU * (1100.0 + float(j) * 400.0) * local) * exp(-local * 38.0) * minf(local / 0.004, 1.0)
			return x
		"aparicion_tanque":
			var aviso := _pulso(t, 0.02, 6.0) + _pulso(t, 0.32, 7.0)
			return (sin(TAU * 95.0 * t) * 0.5 + sin(TAU * 141.0 * t) * 0.3) * aviso + (sin(TAU * 45.0 * t) + bajo * 1.5) * exp(-t * 25.0)
		"paso_metal":
			return sin(TAU * 88.0 * t) * exp(-t * 35.0) * 0.65 + bajo * exp(-t * 24.0) + sin(TAU * 1270.0 * t) * exp(-t * 48.0) * 0.08
		"paso_concreto":
			return sin(TAU * 66.0 * t) * exp(-t * 38.0) * 0.7 + bajo * exp(-t * 35.0) * 1.5 + ruido * exp(-t * 70.0) * 0.12
		"recarga":
			var golpe := _pulso(t, 0.02, 70.0) + _pulso(t, 0.22, 65.0) * 0.7 + _pulso(t, 0.43, 90.0) + _pulso(t, 0.64, 55.0) * 0.8
			var roce := sin(PI * clampf((t - 0.25) / 0.16, 0.0, 1.0)) * 0.16
			return (ruido * 0.6 + sin(TAU * 1800.0 * t) * 0.2 + sin(TAU * 260.0 * t) * 0.3) * golpe + bajo * roce
		"salto":
			return sin(TAU * (180.0 * t + 500.0 * t * t)) * exp(-t * 22.0) * 0.3 + bajo * sin(PI * t / d)
		"aterrizaje":
			return sin(TAU * 52.0 * t) * exp(-t * 23.0) + bajo * exp(-t * 24.0) * 1.7
		"dash":
			return bajo * sin(PI * t / d) * 2.0 + sin(TAU * (600.0 * t - 600.0 * t * t)) * sin(PI * t / d) * 0.06
		"deslizamiento":
			return (ruido * 0.25 + bajo) * sin(PI * t / d) * (1.0 - t / d)
		"golpe":
			return bajo * sin(PI * t / d) * exp(-t * 9.0) + sin(TAU * (170.0 * t - 300.0 * t * t)) * exp(-t * 25.0) * 0.2
		"impacto":
			return bajo * exp(-t * 32.0) * 2.0 + sin(TAU * 105.0 * t) * exp(-t * 36.0)
		"robot_apagado":
			return (sin(TAU * (350.0 * t - 225.0 * t * t)) * 0.4 + ruido * 0.12) * exp(-t * 5.0) * (0.65 + 0.35 * sin(TAU * 35.0 * t))
		"recoger", "cambio_arma":
			return (sin(TAU * 680.0 * t) * 0.2 + ruido * 0.4) * exp(-t * 45.0) + sin(TAU * 340.0 * t) * _pulso(t, 0.065, 45.0) * 0.2
		"entrega":
			var notas := [523.25, 659.25, 783.99]
			var x := 0.0
			for j in range(3):
				x += sin(TAU * float(notas[j]) * t) * _pulso(t, j * 0.09, 18.0)
			return x
		"error":
			return (sin(TAU * 145.0 * t) + sin(TAU * 154.0 * t) * 0.5) * (1.0 if fmod(t, 0.18) < 0.12 else 0.0) * exp(-t * 4.0)
		"oleada":
			return (sin(TAU * (240.0 * t + 150.0 * t * t)) * 0.5 + sin(TAU * 120.0 * t) * 0.2) * sin(PI * t / d)
		"seleccion":
			return sin(TAU * 880.0 * t) * exp(-t * 60.0)
		"confirmar":
			return sin(TAU * 660.0 * t) * exp(-t * 30.0) + sin(TAU * 990.0 * t) * _pulso(t, 0.065, 32.0)
		"ambiente_sala":
			return sin(TAU * 60.0 * t) * 0.24 + sin(TAU * 120.0 * t) * 0.08 + bajo * 0.9
		"ambiente_arena":
			return sin(TAU * 48.0 * t) * 0.24 + sin(TAU * 72.0 * t) * 0.08 + sin(TAU * 96.0 * t) * 0.05 * (0.7 + 0.3 * sin(TAU * 0.5 * t)) + bajo * 0.3
		"ambiente_lobby":
			var notas := [220.0, 261.6256, 329.6276, 391.9954, 329.6276, 261.6256, 196.0, 164.8138]
			var fase := fmod(t, 1.0)
			var nota: float = notas[int(t) % notas.size()]
			var pad := sin(TAU * 55.0 * t) * 0.13 + sin(TAU * 110.0 * t) * 0.05
			return pad + (sin(TAU * nota * fase) + sin(TAU * nota * 2.0 * fase) * 0.15) * exp(-fase * 5.0) * minf(fase / 0.025, 1.0) * minf((1.0 - fase) / 0.04, 1.0) * 0.17
	return 0.0

func _importar_disparo() -> void:
	var original := AudioStreamWAV.load_from_file("C:/Users/a/Downloads/Juego.Disparos.wav")
	assert(original != null)
	var inicio := int(original.mix_rate * 1.845)
	var final := int(original.mix_rate * 2.48)
	var datos := original.data.slice(inicio * 2, final * 2)
	var pico := 0.001
	for i in range(datos.size() / 2):
		pico = maxf(pico, absf(datos.decode_s16(i * 2) / 32768.0))
	for i in range(datos.size() / 2):
		var t := float(i) / original.mix_rate
		var fundido := minf(t / 0.002, 1.0) * minf((0.635 - t) / 0.035, 1.0)
		datos.encode_s16(i * 2, int(datos.decode_s16(i * 2) * 0.85 / pico * maxf(fundido, 0.0)))
	var audio := AudioStreamWAV.new()
	audio.format = original.format
	audio.mix_rate = original.mix_rate
	audio.stereo = original.stereo
	audio.data = datos
	assert(audio.save_to_wav(CARPETA + "disparo.wav") == OK)