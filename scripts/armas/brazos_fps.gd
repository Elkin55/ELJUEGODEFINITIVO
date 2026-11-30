extends Node3D

## Brazos de primera persona (viewmodel).
##
## Los brazos cuelgan de la camara, no del cuerpo: es como lo hacen los
## shooters y es lo que permite colocarlos exactamente donde se quieren
## ver. El arma va enganchada al hueso de la muneca derecha, asi que
## sigue a la mano sola. Encima de eso van los movimientos: bamboleo al
## andar, patada al disparar, recarga e inspeccion.

const HUESO_MANO := "Wrist.R"
const DEDOS := ["Index", "Middle", "Ring", "Little"]

## Cada arma con su postura y su comportamiento.
const ARMAS := [
	{   # 0 PUNO
		"escena": "", "largo": 0.0,
		"pos": Vector3(0.05, -0.125, 0.035), "giro": Vector3(0.0, 0.0, 0.0),
		"culata": Vector3.ZERO, "patada": 0.05, "dos": true,
	},
	{   # 1 CUCHILLO
		"escena": "", "largo": 0.0,
		"pos": Vector3(0.06, -0.12, 0.02), "giro": Vector3(-6.0, 0.0, 0.0),
		"culata": Vector3.ZERO, "patada": 0.04, "dos": false,
	},
	{   # 2 PISTOLA
		"escena": "res://modelos/armas/Gun_Pistol.fbx", "largo": 0.21,
		"pos": Vector3(0.05, -0.115, 0.02), "giro": Vector3(-3.0, 0.0, 0.0),
		"culata": Vector3(0.0, 0.4, -1.1), "patada": 0.055, "dos": false,
	},
	{   # 3 ESCOPETA (modelo de rifle)
		"escena": "res://modelos/armas/Gun_Rifle.fbx", "largo": 0.62,
		"pos": Vector3(0.03, -0.13, 0.03), "giro": Vector3(-2.0, 0.0, 0.0),
		"culata": Vector3(0.0, 0.4, -3.0), "patada": 0.10, "dos": true,
	},
	{   # 4 AMETRALLADORA (modelo SMG)
		"escena": "res://modelos/armas/Gun_SMG_Ammo.fbx", "largo": 0.44,
		"pos": Vector3(0.04, -0.125, 0.025), "giro": Vector3(-2.0, 0.0, 0.0),
		"culata": Vector3(0.0, 0.4, -2.2), "patada": 0.03, "dos": true,
	},
]

@export var modelo: Node3D
## Colocacion del modelo de brazos respecto a la camara.
@export var sitio_brazos := Vector3(0.05, -0.115, 0.02)
@export var giro_brazos := Vector3(0.0, 180.0, 0.0)
@export var largo_brazo := 0.54     ## para escalar el rig a medida humana
@export var curva_dedos := 38.0
@export var curva_pulgar := 22.0
@export var eje_dedos := Vector3(0.0, 0.0, 1.0)
## Retoque fino del agarre, en vivo desde el inspector. Se suma a la
## posicion de culata del arma activa; va en unidades del rig (1 ~ 5.6 cm).
@export var ajuste_arma := Vector3.ZERO
@export var ajuste_giro := Vector3.ZERO

var esqueleto: Skeleton3D
var enganche: BoneAttachment3D
var piezas: Array = []
var material: StandardMaterial3D

var arma_actual := 0
var dos_manos := true
var recargando := false
var desfase := Vector3.ZERO
var balanceo := 0.0
var jugador: CharacterBody3D


func _ready() -> void:
	jugador = owner as CharacterBody3D
	if modelo == null:
		modelo = get_node_or_null("Modelo")
	if modelo == null:
		push_warning("[brazos] falta el modelo de brazos")
		return
	esqueleto = _buscar_esqueleto(modelo)
	if esqueleto == null:
		push_warning("[brazos] el modelo no trae esqueleto")
		return
	_ajustar_escala()
	modelo.position = sitio_brazos
	modelo.rotation_degrees = giro_brazos
	_crear_enganche()
	_cargar_armas()


func _buscar_esqueleto(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for h in n.get_children():
		var r := _buscar_esqueleto(h)
		if r != null:
			return r
	return null


func _ajustar_escala() -> void:
	## El rig viene en unidades de Blender: el brazo mide casi 10 en vez
	## de medio metro. Se mide hombro->codo->muneca y se escala a medida.
	var i_sup := esqueleto.find_bone("UpperArm.R")
	var i_inf := esqueleto.find_bone("LowArm.R")
	var i_man := esqueleto.find_bone(HUESO_MANO)
	if i_sup < 0 or i_inf < 0 or i_man < 0:
		return
	var a := esqueleto.get_bone_global_rest(i_sup).origin
	var b := esqueleto.get_bone_global_rest(i_inf).origin
	var c := esqueleto.get_bone_global_rest(i_man).origin
	var medido := a.distance_to(b) + b.distance_to(c)
	if medido > 0.0001:
		modelo.scale = Vector3.ONE * (largo_brazo / medido)


func _crear_enganche() -> void:
	var i := esqueleto.find_bone(HUESO_MANO)
	if i < 0:
		push_warning("[brazos] no encuentro el hueso %s" % HUESO_MANO)
		return
	enganche = BoneAttachment3D.new()
	enganche.name = "Mano"
	esqueleto.add_child(enganche)
	enganche.bone_name = HUESO_MANO


func _process(p: float) -> void:
	_cerrar_mano("R", 1.0)
	if dos_manos:
		_cerrar_mano("L", -1.0)
	_colocar_arma()
	_bambolear(p)


func _colocar_arma() -> void:
	## Se reaplica cada cuadro para poder afinar el agarre en vivo desde
	## el inspector sin reiniciar la partida.
	if arma_actual < 0 or arma_actual >= piezas.size():
		return
	var pieza = piezas[arma_actual]
	if pieza == null:
		return
	pieza.position = ARMAS[arma_actual]["culata"] + ajuste_arma
	pieza.rotation_degrees = ajuste_giro


func _bambolear(p: float) -> void:
	## El arma se mueve con el paso. Cuanto mas rapido vas, mas se nota.
	var v := 0.0
	if jugador != null and jugador.has_method("velocidad_plana"):
		v = jugador.velocidad_plana()
	balanceo += p * (5.0 + v * 0.7)
	var fuerza: float = minf(v / 11.0, 1.3)
	var vaiven := Vector3(sin(balanceo) * 0.014, absf(cos(balanceo)) * 0.010, 0.0) * fuerza
	modelo.position = modelo.position.lerp(sitio_brazos + desfase + vaiven, 14.0 * p)


# -------------------------------------------------------------------- dedos
func _cerrar_mano(lado: String, signo: float) -> void:
	for dedo in DEDOS:
		for falange in range(1, 4):
			_curvar("%s%d.%s" % [dedo, falange, lado], curva_dedos * signo)
	for falange in range(1, 4):
		_curvar("Thumb%d.%s" % [falange, lado], curva_pulgar * signo)


func _curvar(hueso: String, grados: float) -> void:
	var i := esqueleto.find_bone(hueso)
	if i < 0:
		return
	var reposo := esqueleto.get_bone_rest(i).basis.get_rotation_quaternion()
	esqueleto.set_bone_pose_rotation(
		i, reposo * Quaternion(eje_dedos.normalized(), deg_to_rad(grados)))


# -------------------------------------------------------------------- armas
func _cargar_armas() -> void:
	material = _material_armas()
	for datos in ARMAS:
		if datos["escena"] == "":
			piezas.append(null)
			continue
		var esc: PackedScene = load(datos["escena"])
		if esc == null:
			piezas.append(null)
			continue
		var pieza := esc.instantiate() as Node3D
		var donde: Node3D = enganche if enganche != null else modelo
		donde.add_child(pieza)
		_escalar(pieza, datos["largo"])
		pieza.position = datos["culata"]
		pieza.visible = false
		_pintar(pieza)
		piezas.append(pieza)


func _material_armas() -> StandardMaterial3D:
	## Las tres armas comparten el atlas Batch1. El ORM trae tres mapas
	## en un PNG: oclusion en rojo, rugosidad en verde y metal en azul.
	const BASE := "res://modelos/armas/T_Guns_Batch1_"
	var m := StandardMaterial3D.new()

	var color := load(BASE + "BaseColor.png") as Texture2D
	if color != null:
		m.albedo_texture = color

	var normal := load(BASE + "Normal.png") as Texture2D
	if normal != null:
		m.normal_enabled = true
		m.normal_texture = normal

	var orm := load(BASE + "ORM.png") as Texture2D
	if orm != null:
		m.ao_enabled = true
		m.ao_texture = orm
		m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.ao_light_affect = 0.5
		m.roughness_texture = orm
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.metallic = 1.0
		m.metallic_texture = orm
		m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		m.metallic_specular = 0.6

	var emisivo := load(BASE + "Emissive.png") as Texture2D
	if emisivo != null:
		m.emission_enabled = true
		m.emission_texture = emisivo
		m.emission = Color(0.4, 0.95, 1.0)
		m.emission_energy_multiplier = 1.2

	return m


func _escalar(pieza: Node3D, largo: float) -> void:
	# Hay que medir con las transformaciones internas aplicadas: estos
	# FBX traen escala 100 metida en los hijos.
	var caja: Variant = _caja(pieza, Transform3D.IDENTITY)
	if caja == null:
		return
	var tam: Vector3 = caja.size
	var mayor: float = maxf(tam.x, maxf(tam.y, tam.z))
	if mayor <= 0.0001:
		return
	# El arma cuelga del hueso, que ya viene con la escala del rig
	# encima. Hay que compensarla o el arma sale de un centimetro.
	var rig: float = modelo.scale.x if modelo != null and modelo.scale.x > 0.0 else 1.0
	pieza.scale = Vector3.ONE * (largo / mayor / rig)


func _caja(n: Node, acum: Transform3D) -> Variant:
	var aqui := acum
	if n is Node3D:
		aqui = acum * (n as Node3D).transform
	var total = null
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		total = aqui * (n as MeshInstance3D).get_aabb()
	for h in n.get_children():
		var sub = _caja(h, aqui)
		if sub == null:
			continue
		total = sub if total == null else (total as AABB).merge(sub)
	return total


func _pintar(n: Node) -> void:
	if n is MeshInstance3D:
		n.material_override = material
	for h in n.get_children():
		_pintar(h)


# ------------------------------------------------------------------ publico
func mostrar_arma(indice: int) -> void:
	arma_actual = indice
	for i in range(piezas.size()):
		if piezas[i] != null:
			piezas[i].visible = (i == indice)
	if indice < 0 or indice >= ARMAS.size():
		return
	var d: Dictionary = ARMAS[indice]
	dos_manos = d["dos"]
	sitio_brazos = d["pos"]
	if modelo != null:
		modelo.rotation_degrees = giro_brazos + d["giro"]
	# Sacarla: entra desde abajo en vez de aparecer de golpe.
	desfase = Vector3(0.0, -0.20, 0.10)
	var t := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "desfase", Vector3.ZERO, 0.22)


func patada() -> void:
	if recargando or arma_actual >= ARMAS.size():
		return
	var fuerza: float = ARMAS[arma_actual]["patada"]
	var t := create_tween().set_trans(Tween.TRANS_QUAD)
	t.tween_property(self, "desfase",
		Vector3(0.0, fuerza * 0.35, fuerza), 0.035).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "desfase", Vector3.ZERO, 0.11).set_ease(Tween.EASE_IN_OUT)


func recargar() -> void:
	## Baja el arma, golpe seco del cargador y vuelta a la postura.
	if recargando or arma_actual < 2:
		return
	recargando = true
	var t := create_tween().set_trans(Tween.TRANS_CUBIC)
	t.tween_property(self, "desfase", Vector3(-0.03, -0.13, 0.06), 0.22) \
		.set_ease(Tween.EASE_OUT)
	t.tween_interval(0.18)
	t.tween_property(self, "desfase", Vector3(0.0, -0.17, 0.02), 0.09) \
		.set_ease(Tween.EASE_IN)
	t.tween_interval(0.1)
	t.tween_property(self, "desfase", Vector3.ZERO, 0.25).set_ease(Tween.EASE_IN_OUT)
	await t.finished
	recargando = false


func inspeccionar() -> void:
	## Gira el arma para verla. Puro adorno, pero da gusto.
	if recargando:
		return
	recargando = true
	var t := create_tween().set_trans(Tween.TRANS_CUBIC)
	t.tween_property(self, "desfase", Vector3(-0.05, 0.04, 0.12), 0.3) \
		.set_ease(Tween.EASE_OUT)
	t.tween_property(modelo, "rotation_degrees:y", giro_brazos.y + 55.0, 0.4)
	t.tween_interval(0.12)
	t.tween_property(modelo, "rotation_degrees:y", giro_brazos.y, 0.3)
	t.parallel().tween_property(self, "desfase", Vector3.ZERO, 0.3) \
		.set_ease(Tween.EASE_IN_OUT)
	await t.finished
	recargando = false


func ocupado() -> bool:
	return recargando
