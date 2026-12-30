extends Node3D

## Las manos del operador sobre la consola.
##
## Cada flecha del teclado es un boton fisico de la mesa, y la mano que le
## toca va a pulsarlo de verdad: la yema del indice llega al boton, el
## boton se hunde y la mano vuelve a su sitio. Izquierda y abajo son de la
## mano izquierda; derecha y arriba, de la derecha.
##
## Usa el mismo rig que los brazos de la arena (arms_rig.glb) pero no su
## script: brazos_fps.gd esta construido alrededor de un arma que cuelga de
## la mano, y aqui lo que manda es el punto que hay que tocar. Por eso el
## brazo se resuelve al reves, por IK de dos huesos desde la mano.
##
## Cuelga del nivel y no de la camara: la cabeza gira con el raton y las
## manos tienen que seguir apoyadas en la mesa.

const DEDOS := ["f_index", "f_middle", "f_ring", "f_pinky"]
const TEXTURA := preload("res://modelos/arms_gloves_01.png")

## Boton y mano de cada salida, en el orden de PaqueteFiltro.Destino.
const BOTONES := ["Boton_Izq", "Boton_Arriba", "Boton_Der", "Boton_Abajo"]
const LADO := ["L", "R", "R", "L"]

@export var escenario: Node3D
@export var modelo: Node3D
## Donde caen los hombros. Quedan por debajo y detras del encuadre.
@export var hombros := Vector3(0.0, 1.20, 1.26)
## Yema del indice en reposo, mano derecha; la izquierda es su espejo.
@export var reposo := Vector3(0.42, 1.19, 0.74)
## Un poco mas grande que en la arena: alarga el alcance y se lee mejor.
@export var escala := 1.15
@export var tiempo_ida := 0.09
@export var tiempo_pulsado := 0.06
@export var tiempo_vuelta := 0.24
@export var hundido := 0.022

var esqueleto: Skeleton3D
var botones: Array[Node3D] = []
var _alto_boton: Array[Vector3] = []
var _materiales: Array[StandardMaterial3D] = []
var _guia := -1
var _reloj := 0.0
## Estado de cada mano: desde donde sale, adonde va y cuanto lleva.
var _mano := {}
var _cubierto := 0.0   ## 1 = las dos manos delante de la cara
var _reposos := {}


func _ready() -> void:
	esqueleto = modelo.find_children("*", "Skeleton3D", true, false)[0]
	for malla: MeshInstance3D in modelo.find_children("*", "MeshInstance3D", true, false):
		var guante := StandardMaterial3D.new()
		guante.albedo_texture = TEXTURA
		guante.roughness = 0.85
		malla.material_override = guante
	# El rig mira a +Z y tiene el origen en los pies.
	modelo.rotation = Vector3(0.0, PI, 0.0)
	modelo.scale = Vector3.ONE * escala
	var a := esqueleto.get_bone_global_rest(esqueleto.find_bone("upper_arm.R")).origin
	var b := esqueleto.get_bone_global_rest(esqueleto.find_bone("upper_arm.L")).origin
	modelo.position = hombros - modelo.basis * ((a + b) * 0.5)
	for lado: String in ["L", "R"]:
		_medir(lado)
		var signo := 1.0 if lado == "R" else -1.0
		_mano[lado] = {"desde": Vector3.ZERO, "boton": -1, "va": 0.0, "indice": 0.0,
			"casa": reposo * Vector3(signo, 1.0, 1.0), "tween": null}
	for nombre: String in BOTONES:
		var boton := escenario.find_child(nombre, true, false) as MeshInstance3D
		botones.append(boton)
		_alto_boton.append(boton.position)
		# Material propio: la guia hace latir un boton y no los otros.
		var mat := boton.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
		boton.set_surface_override_material(0, mat)
		_materiales.append(mat)
	var gestor := get_tree().get_first_node_in_group("gestor_filtro") as GestorFiltro
	if gestor == null:
		push_warning("[manos] no hay gestor: las manos no reaccionaran")
		return
	gestor.boton_pulsado.connect(pulsar)
	gestor.guia_cambiada.connect(func(destino: int) -> void: _guia = destino)


func _medir(lado: String) -> void:
	## Marco de la mano en reposo: nudillos, indice y palma. De aqui sale
	## todo giro de muneca y de dedos, sin angulos escritos a ojo.
	var mano := _global(esqueleto, "hand." + lado)
	var indice := _global(esqueleto, "f_index.01." + lado).origin
	var menique := _global(esqueleto, "f_pinky.01." + lado).origin
	var y := ((indice + menique) * 0.5 - mano.origin).normalized()
	var x := (indice - menique)
	x = (x - y * x.dot(y)).normalized()
	# Hacia la palma. El signo cambia porque una mano es espejo de la otra.
	var palma := y.cross(x) if lado == "L" else x.cross(y)
	_reposos[lado] = {"marco": Basis(x, y, x.cross(y)), "palma": palma,
		"mano": mano.basis.orthonormalized()}


static func _global(e: Skeleton3D, hueso: String) -> Transform3D:
	return e.get_bone_global_rest(e.find_bone(hueso))


func pulsar(destino: int) -> void:
	var m: Dictionary = _mano[LADO[destino]]
	# Si la mano venia de otro boton, sale desde donde este ahora.
	m["desde"] = _objetivo(LADO[destino]) - (m["casa"] as Vector3)
	m["boton"] = destino
	if m["tween"] != null:
		(m["tween"] as Tween).kill()
	m["va"] = 0.0
	var t := create_tween()
	m["tween"] = t
	t.tween_method(func(v: float) -> void: m["va"] = v, 0.0, 1.0, tiempo_ida) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(_hundir.bind(destino))
	t.tween_interval(tiempo_pulsado)
	t.tween_callback(func() -> void: m["desde"] = Vector3.ZERO)
	t.tween_method(func(v: float) -> void: m["va"] = v, 1.0, 0.0, tiempo_vuelta) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func cubrirse() -> void:
	## La explosion final: suelta la mesa y se protege la cara.
	create_tween().tween_property(self, "_cubierto", 1.0, 0.16) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _hundir(destino: int) -> void:
	var boton := botones[destino]
	var alto := _alto_boton[destino]
	var t := boton.create_tween()
	boton.position = alto - boton.basis.y.normalized() * hundido
	_materiales[destino].emission_energy_multiplier = 2.0
	t.tween_interval(tiempo_pulsado)
	t.tween_property(boton, "position", alto, 0.12)
	t.parallel().tween_property(_materiales[destino], "emission_energy_multiplier", 0.55, 0.25)


func _objetivo(lado: String) -> Vector3:
	## Punto (en coordenadas de este nodo) al que va la yema del indice.
	var m: Dictionary = _mano[lado]
	var signo := 1.0 if lado == "R" else -1.0
	var va: float = m["va"]
	var quieta: Vector3 = (m["casa"] as Vector3) + (m["desde"] as Vector3)
	quieta.y += sin(_reloj * 1.7 + signo) * 0.004
	quieta = quieta.lerp(Vector3(0.13 * signo, 1.72, 1.08), _cubierto)
	if int(m["boton"]) < 0:
		return quieta
	var boton := botones[int(m["boton"])]
	var toque := to_local(boton.global_position) + Vector3(0.0, 0.036, 0.025)
	# Un arco corto: la mano se levanta y cae sobre el boton.
	return quieta.lerp(toque, va) + Vector3.UP * sin(PI * va) * 0.035


func _process(delta: float) -> void:
	_reloj += delta
	for lado: String in ["L", "R"]:
		_posar(lado)
	for i in range(_materiales.size()):
		if i == _guia:
			_materiales[i].emission_energy_multiplier = 1.5 + sin(_reloj * 7.0)
		elif _guia >= 0:
			_materiales[i].emission_energy_multiplier = 0.25
	if _guia < 0 and _materiales.size() > 0 and _materiales[0].emission_energy_multiplier < 0.3:
		for mat in _materiales:
			mat.emission_energy_multiplier = 0.55


func _posar(lado: String) -> void:
	var m: Dictionary = _mano[lado]
	var signo := 1.0 if lado == "R" else -1.0
	var va: float = m["va"]
	var yema := _objetivo(lado)
	# Dedos: en reposo caen sueltos; al pulsar el indice se estira y los
	# otros tres se recogen para no tocar los botones vecinos.
	for dedo: String in DEDOS:
		var cierre := lerpf(12.0, 3.0, va) if dedo == "f_index" else lerpf(15.0, 48.0, va)
		for falange in range(1, 4):
			_curvar("%s.0%d.%s" % [dedo, falange, lado], cierre, lado)
	# La mano: palma abajo, nudillos al frente y un poco hacia el centro.
	var frente := Vector3(-0.22 * signo, lerpf(-0.06, -0.34, va), -0.9).normalized()
	frente = frente.lerp(Vector3(-0.3 * signo, 0.93, -0.1), _cubierto).normalized()
	var pulgar := Vector3(-signo, 0.0, 0.0)
	pulgar = (pulgar - frente * pulgar.dot(frente)).normalized()
	var deseado := Basis(pulgar, frente, pulgar.cross(frente))
	var r: Dictionary = _reposos[lado]
	var giro_mano: Basis = deseado * (r["marco"] as Basis).inverse() * (r["mano"] as Basis)
	# Dos vueltas: la primera coloca la muneca y mide donde cae la yema; la
	# segunda corrige la diferencia.
	var muneca := yema - frente * 0.17
	for vuelta in range(2):
		_resolver_brazo(lado, muneca, Vector3(0.75 * signo, -0.55, 0.35))
		_girar_hueso("hand." + lado, giro_mano)
		var punta := esqueleto.get_bone_global_pose(esqueleto.find_bone("f_index.03." + lado))
		var en_nodo := _al_nodo(punta.origin + punta.basis.y.normalized() * 0.024)
		muneca += yema - en_nodo


func _al_nodo(p: Vector3) -> Vector3:
	return to_local(esqueleto.global_transform * p)


func _al_esqueleto(p: Vector3) -> Vector3:
	return esqueleto.global_transform.affine_inverse() * to_global(p)


func _resolver_brazo(lado: String, muneca: Vector3, codo: Vector3) -> void:
	var sup := "upper_arm." + lado
	var inf := "forearm." + lado
	var a := esqueleto.get_bone_global_pose(esqueleto.find_bone(sup)).origin
	var destino := _al_esqueleto(muneca)
	var l1 := _global(esqueleto, sup).origin.distance_to(_global(esqueleto, inf).origin)
	var l2 := _global(esqueleto, inf).origin.distance_to(_global(esqueleto, "hand." + lado).origin)
	var linea := destino - a
	var d := clampf(linea.length(), absf(l1 - l2) + 0.01, l1 + l2 - 0.002)
	var eje := linea.normalized()
	var polo := esqueleto.global_basis.inverse() * (global_basis * codo)
	polo = (polo - eje * polo.dot(eje)).normalized()
	var coseno := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var punto_codo := a + eje * (l1 * coseno) + polo * (l1 * sqrt(1.0 - coseno * coseno))
	_apuntar(sup, punto_codo - a)
	_apuntar(inf, a + eje * d - punto_codo)


func _apuntar(hueso: String, hacia: Vector3) -> void:
	## Lleva el eje Y del hueso a esa direccion (espacio del esqueleto),
	## girando lo minimo desde su reposo para no retorcer la malla.
	var i := esqueleto.find_bone(hueso)
	var padre := esqueleto.get_bone_global_pose(esqueleto.get_bone_parent(i)).basis
	var rep := esqueleto.get_bone_rest(i).basis.orthonormalized()
	var local := (padre.inverse() * hacia).normalized()
	esqueleto.set_bone_pose_rotation(i,
		Quaternion(rep.y, local) * rep.get_rotation_quaternion())


func _girar_hueso(hueso: String, en_nodo: Basis) -> void:
	var i := esqueleto.find_bone(hueso)
	var padre := esqueleto.get_bone_global_pose(esqueleto.get_bone_parent(i)).basis
	var en_esqueleto := esqueleto.global_basis.inverse() * global_basis * en_nodo
	esqueleto.set_bone_pose_rotation(i,
		(padre.inverse() * en_esqueleto).orthonormalized().get_rotation_quaternion())


func _curvar(hueso: String, grados: float, lado: String) -> void:
	## Cierra la falange hacia la palma medida en _medir().
	var i := esqueleto.find_bone(hueso)
	var base := esqueleto.get_bone_global_rest(i).basis.orthonormalized()
	var palma: Vector3 = _reposos[lado]["palma"]
	var eje := (base.inverse() * base.y.cross(palma)).normalized()
	esqueleto.set_bone_pose_rotation(i,
		esqueleto.get_bone_rest(i).basis.get_rotation_quaternion()
		* Quaternion(eje, deg_to_rad(grados)))
