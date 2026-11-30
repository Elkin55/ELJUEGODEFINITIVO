extends Node3D

## Brazos de primera persona (viewmodel).
##
## Los brazos cuelgan de la camara, no del cuerpo: es como lo hacen los
## shooters y es lo que permite colocarlos exactamente donde se quieren
## ver. El arma va enganchada al hueso de la muneca derecha, asi que
## sigue a la mano sola. Encima de eso van los movimientos: bamboleo al
## andar, patada al disparar, recarga e inspeccion.

## Rig arms_rig (estilo Rigify): hand.R, f_index.01.R, thumb.01.R...
const HUESO_MANO := "hand.R"
const HUESO_PALMA := "f_middle.01.R"
const BRAZO_SUP := "upper_arm."
const BRAZO_INF := "forearm."
const DEDOS := ["f_index", "f_middle", "f_ring", "f_pinky"]
const PULGAR := "thumb"

## Cada arma con su postura y su comportamiento.
##
## "largo"  metros de punta a punta del arma real
## "agarre" donde cae la empunadura, como fraccion desde la culata
##          (0.15 = casi en el extremo trasero, tipico de pistola)
## "alza"   cuanto sube la empunadura desde la base del arma (0..1)
const ARMAS := [
	{   # 0 PUNO
		"escena": "", "largo": 0.0, "agarre": 0.0, "alza": 0.0,
		"pos": Vector3(0.05, -0.125, 0.035),
		"patada": 0.05, "dos": true,
	},
	{   # 1 CUCHILLO
		"escena": "", "largo": 0.0, "agarre": 0.0, "alza": 0.0,
		"pos": Vector3(0.06, -0.12, 0.02),
		"patada": 0.04, "dos": false,
	},
	{   # 2 PISTOLA
		"escena": "res://modelos/armas/Gun_Pistol.fbx",
		"largo": 0.20, "agarre": 0.16, "alza": 0.30,
		"pos": Vector3(0.11, -0.17, -0.34),
		"patada": 0.055, "dos": false,
	},
	{   # 3 ESCOPETA (modelo de rifle)
		"escena": "res://modelos/armas/Gun_Rifle.fbx",
		"largo": 0.50, "agarre": 0.40, "alza": 0.26,
		"pos": Vector3(0.085, -0.175, 0.05),
		"patada": 0.10, "dos": true,
	},
	{   # 4 AMETRALLADORA (modelo SMG)
		"escena": "res://modelos/armas/Gun_SMG_Ammo.fbx",
		"largo": 0.38, "agarre": 0.34, "alza": 0.26,
		"pos": Vector3(0.08, -0.165, 0.04),
		"patada": 0.03, "dos": true,
	},
]

@export var modelo: Node3D
## Colocacion del modelo de brazos respecto a la camara.
@export var sitio_brazos := Vector3(0.05, -0.115, 0.02)
@export var giro_brazos := Vector3(0.0, 180.0, 0.0)  ## el rig mira al +Z
@export var largo_brazo := 0.56     ## para escalar el rig a medida humana
@export var escalar_rig := false    ## arms_rig ya viene en metros
## Pose del brazo, en grados SOBRE la pose de reposo. Son rotaciones
## locales (no poses globales): asi la malla se deforma como debe y el
## rig no se retuerce. Se afinan mirando, hueso por hueso.
@export var hombro_der := Vector3(0.22, -0.58, -0.78)
@export var antebrazo_der := Vector3(0.04, -0.12, -0.99)
@export var muneca_der := Vector3(0.0, -0.05, -1.0)
@export var hombro_izq := Vector3(-0.30, -0.58, -0.76)
@export var antebrazo_izq := Vector3(-0.06, -0.10, -0.99)
@export var muneca_izq := Vector3(0.0, -0.05, -1.0)
## Giro de la muneca respecto a la camara, para que la palma encare la
## empunadura en vez de quedar de canto.
@export var giro_mano := Vector3(0.0, 0.0, -90.0)
## Donde se ancla el hombro derecho respecto a la camara.
@export var sitio_hombro := Vector3(0.19, -0.14, 0.12)
## En este rig el hueso corre por su Y local y los dedos cierran girando
## sobre su Z local (medido en el esqueleto, no supuesto: los dedos se
## abren en abanico sobre Z, asi que el barrido de cierre es ese).
@export var curva_dedos := Vector3(85.0, 85.0, 60.0)
@export var curva_pulgar := Vector3(34.0, 30.0, 26.0)
@export var curva_indice := 0.6       ## el indice va al gatillo, cierra menos
@export var eje_dedos := Vector3(0.0, 0.0, 1.0)
@export var signo_dedos := 1.0
@export var signo_pulgar := -1.0
## Donde cae la empunadura dentro de la mano: 0 = muneca, 1 = nudillos.
@export var palma := 0.62
## Retoque fino del agarre, en vivo desde el inspector. Se suma a la
## posicion de culata del arma activa; va en unidades del rig (1 ~ 5.6 cm).
@export var ajuste_arma := Vector3.ZERO
@export var ajuste_giro := Vector3.ZERO
@export var invertir_canon := false   ## si el arma apunta hacia atras

var esqueleto: Skeleton3D
var enganche: BoneAttachment3D
var nudillos: BoneAttachment3D
var soporte: Node3D
var piezas: Array = []
var material: StandardMaterial3D

var arma_actual := 0
var dos_manos := true
var recargando := false
var desfase := Vector3.ZERO
var desfase_mano := Vector3.ZERO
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
	modelo.rotation_degrees = giro_brazos
	_medir_mano()
	_crear_enganche()
	soporte = Node3D.new()
	soporte.name = "Arma"
	add_child(soporte)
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
	if not escalar_rig:
		return
	var i_sup := esqueleto.find_bone(BRAZO_SUP + "R")
	var i_inf := esqueleto.find_bone(BRAZO_INF + "R")
	var i_man := esqueleto.find_bone(HUESO_MANO)
	if i_sup < 0 or i_inf < 0 or i_man < 0:
		return
	var a := esqueleto.get_bone_global_rest(i_sup).origin
	var b := esqueleto.get_bone_global_rest(i_inf).origin
	var c := esqueleto.get_bone_global_rest(i_man).origin
	var medido := a.distance_to(b) + b.distance_to(c)
	if medido > 0.0001:
		modelo.scale = Vector3.ONE * (largo_brazo / medido)


func _medir_mano() -> void:
	## Cada rig trae el origen donde le da la gana (este, en los pies).
	## En vez de colocar el modelo a ojo, se mide donde queda la mano en
	## reposo y se corre el modelo para que la mano caiga justo en el
	## punto que se pide. Asi cambiar de rig no obliga a retocar nada.
	# Con IK la mano va donde se le diga, asi que el modelo se ancla por
	# el HOMBRO: se coloca detras y a la derecha de la camara, como el
	# hombro de alguien que sostiene el arma.
	var i := esqueleto.find_bone(BRAZO_SUP + "R")
	if i < 0:
		return
	var reposo := esqueleto.get_bone_global_rest(i).origin
	# el esqueleto cuelga del modelo: paso el punto a espacio del modelo
	var esqueleto_en_modelo: Transform3D = \
		modelo.global_transform.affine_inverse() * esqueleto.global_transform
	var en_modelo: Vector3 = esqueleto_en_modelo * reposo
	# y de ahi al espacio de los brazos, con el giro y la escala puestos
	desfase_mano = modelo.basis * en_modelo


func _crear_enganche() -> void:
	var i := esqueleto.find_bone(HUESO_MANO)
	if i < 0:
		push_warning("[brazos] no encuentro el hueso %s" % HUESO_MANO)
		return
	enganche = BoneAttachment3D.new()
	enganche.name = "Mano"
	esqueleto.add_child(enganche)
	enganche.bone_name = HUESO_MANO
	if esqueleto.find_bone(HUESO_PALMA) >= 0:
		nudillos = BoneAttachment3D.new()
		nudillos.name = "Nudillos"
		esqueleto.add_child(nudillos)
		nudillos.bone_name = HUESO_PALMA


func _process(p: float) -> void:
	_posar_brazo("R", hombro_der, antebrazo_der, muneca_der)
	if dos_manos:
		_posar_brazo("L", hombro_izq, antebrazo_izq, muneca_izq)
	_cerrar_mano("R", 1.0)
	_brazo_izquierdo(dos_manos)
	if dos_manos:
		_cerrar_mano("L", -1.0)
	_colocar_arma()
	_bambolear(p)


func _posar_brazo(lado: String, sup: Vector3, inf: Vector3, mano: Vector3) -> void:
	## Pose del brazo con rotaciones LOCALES sobre el reposo.
	##
	## Antes esto era IK con set_bone_global_pose y deformaba la malla:
	## al imponer una base global se pierde la orientacion que el rig
	## espera y el brazo sale estirado y retorcido. Tres rotaciones
	## locales bien puestas dan la misma pose sin romper nada.
	_apuntar(BRAZO_SUP + lado, sup)
	_apuntar(BRAZO_INF + lado, inf)
	_apuntar("hand." + lado, mano)


func _apuntar(hueso: String, hacia_camara: Vector3) -> void:
	## Apunta el hueso en una direccion dada EN COORDENADAS DE CAMARA.
	## Es mas fiable que dar angulos de Euler a ojo: se dice "el antebrazo
	## va hacia adelante" y el resto lo calcula solo, sea cual sea la
	## orientacion que traiga el rig.
	var i := esqueleto.find_bone(hueso)
	if i < 0 or hacia_camara.length() < 0.0001:
		return
	var reposo := esqueleto.get_bone_rest(i)

	# direccion pedida, llevada al espacio del hueso padre
	var mundo: Vector3 = (global_transform.basis * hacia_camara).normalized()
	var padre := esqueleto.get_bone_parent(i)
	var base_padre: Basis = esqueleto.global_transform.basis
	if padre >= 0:
		base_padre = (esqueleto.global_transform * esqueleto.get_bone_global_pose(padre)).basis
	var en_padre: Vector3 = (base_padre.inverse() * mundo).normalized()

	# el hueso corre por su Y: giro que lleva su Y de reposo a la pedida
	var y_reposo: Vector3 = reposo.basis.y.normalized()
	var giro := Quaternion(y_reposo, en_padre)
	esqueleto.set_bone_pose_rotation(
		i, giro * reposo.basis.get_rotation_quaternion())


func _brazo_izquierdo(visible_izq: bool) -> void:
	## Con un arma de una mano el brazo izquierdo sobra y cruza la
	## pantalla. Se encoge su hueso raiz y desaparece entero.
	var i := esqueleto.find_bone(BRAZO_SUP + "L")
	if i < 0:
		return
	esqueleto.set_bone_pose_scale(i, Vector3.ONE if visible_izq else Vector3.ONE * 0.001)


func _colocar_arma() -> void:
	## El arma no cuelga del hueso: vive en el espacio de la camara, con
	## el canon ya apuntando al frente, y cada cuadro se mueve al punto
	## donde esta la mano. Asi el arma siempre apunta recto (el disparo
	## sale por donde se ve) y aun asi la mano la sujeta de verdad.
	if soporte == null or enganche == null:
		return
	# La empunadura no va en la muneca sino en la palma, que es el punto
	# entre la muneca y la raiz de los dedos. Ahi es donde cierra la mano.
	var punto := enganche.global_position
	if nudillos != null:
		punto = punto.lerp(nudillos.global_position, palma)
	soporte.position = to_local(punto) + ajuste_arma
	soporte.rotation_degrees = ajuste_giro


func _bambolear(p: float) -> void:
	## El arma se mueve con el paso. Cuanto mas rapido vas, mas se nota.
	var v := 0.0
	if jugador != null and jugador.has_method("velocidad_plana"):
		v = jugador.velocidad_plana()
	balanceo += p * (5.0 + v * 0.7)
	var fuerza: float = minf(v / 11.0, 1.3)
	var vaiven := Vector3(sin(balanceo) * 0.014, absf(cos(balanceo)) * 0.010, 0.0) * fuerza
	# el modelo se ancla por el hombro; la mano la lleva la IK
	var meta := sitio_hombro + vaiven * 0.4 - desfase_mano
	modelo.position = modelo.position.lerp(meta, 14.0 * p)


# -------------------------------------------------------------------- dedos
func _cerrar_mano(lado: String, signo: float) -> void:
	## Una mano que agarra no cierra todos los dedos igual: el indice se
	## queda en el gatillo y el pulgar cruza por encima oponiendose.
	for dedo in DEDOS:
		var mengua := curva_indice if dedo == "f_index" and lado == "R" else 1.0
		for falange in range(1, 4):
			_curvar("%s.0%d.%s" % [dedo, falange, lado],
				curva_dedos[falange - 1] * mengua * signo * signo_dedos)
	for falange in range(1, 4):
		_curvar("%s.0%d.%s" % [PULGAR, falange, lado],
			curva_pulgar[falange - 1] * signo * signo_pulgar)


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
		soporte.add_child(pieza)
		_encajar(pieza, datos)
		pieza.visible = false
		_pintar(pieza)
		piezas.append(pieza)


func _encajar(pieza: Node3D, datos: Dictionary) -> void:
	## Aqui esta la clave del agarre, y no se adivina nada: se mide la
	## caja del modelo, se averigua cual de sus tres ejes es el canon (el
	## mas largo), se gira ese eje hacia adelante y se corre el arma para
	## que la empunadura caiga en el origen, que es donde va la mano.
	## Sirve igual para cualquier FBX que llegue despues.
	var caja: Variant = _caja(pieza, Transform3D.IDENTITY)
	if caja == null:
		return
	var tam: Vector3 = (caja as AABB).size

	# Ordenar los ejes: el mas largo es el canon, el mas corto el ancho.
	var ejes := [0, 1, 2]
	ejes.sort_custom(func(a, b): return tam[a] > tam[b])
	var i_canon: int = ejes[0]
	var i_alto: int = ejes[1]
	var i_ancho: int = ejes[2]

	# Base que lleva el canon a -Z, el alto a +Y y el ancho a +X.
	var col := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	col[i_canon] = Vector3(0.0, 0.0, -1.0)
	col[i_alto] = Vector3(0.0, 1.0, 0.0)
	col[i_ancho] = Vector3(1.0, 0.0, 0.0)
	var base := Basis(col[0], col[1], col[2])
	if base.determinant() < 0.0:          # que no salga reflejada
		col[i_ancho] = -col[i_ancho]
		base = Basis(col[0], col[1], col[2])
	if invertir_canon:
		base = Basis(Vector3.UP, PI) * base

	var girada: AABB = Transform3D(base, Vector3.ZERO) * (caja as AABB)
	var largo: float = girada.size.z
	if largo <= 0.0001:
		return
	var f: float = float(datos["largo"]) / largo

	# Empunadura: centrada a lo ancho, algo por encima de la base del
	# arma, y a tantos por ciento del extremo trasero.
	var agarre := Vector3(
		girada.position.x + girada.size.x * 0.5,
		girada.position.y + girada.size.y * float(datos["alza"]),
		girada.end.z - largo * float(datos["agarre"]))

	pieza.basis = base.scaled(Vector3.ONE * f)
	pieza.position = -agarre * f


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

	# El mapa emisivo queda desactivado: en estos modelos cubre casi toda
	# la pieza, asi que encendido tinta el arma entera y tapa la textura
	# de color. El brillo lo pone el fogonazo del disparo.
	m.emission_enabled = false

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
		modelo.rotation_degrees = giro_brazos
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
