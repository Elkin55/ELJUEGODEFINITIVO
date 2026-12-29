"""Genera el escenario y los iconos del modo Filtro.

Escribe dos archivos: modelos/CabinaFiltro.glb y modelos/IconosFiltro.glb.

Uso: abrir en Blender (Scripting > Run Script) o, sin ventana:
    blender --background --python tools/cabina_filtro.py -- RUTA_PROYECTO

Trabaja en una escena propia llamada "CabinaFiltro": no borra lo que haya
en las demas escenas del archivo abierto.

Coordenadas de Blender: Z arriba y el operador mirando a +Y. Al exportar,
(x, y, z) pasa a ser (x, z, -y) en Godot. El ojo esta en (0, -1.55, 1.62).

El .blend no se guarda dentro del proyecto: Godot intentaria importarlo.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

ESCENA = "CabinaFiltro"

# clave: (nombre, color, rugosidad, metal, emision, alfa)
MATERIALES = {
    "pared": ("Pared", (0.30, 0.36, 0.44), 0.8, 0.0, 0.0, 1.0),
    "panel": ("Panel", (0.42, 0.49, 0.58), 0.7, 0.0, 0.0, 1.0),
    "suelo": ("Suelo", (0.16, 0.19, 0.24), 0.6, 0.1, 0.0, 1.0),
    "junta": ("Junta", (0.08, 0.10, 0.13), 0.9, 0.0, 0.0, 1.0),
    "metal": ("Metal", (0.34, 0.38, 0.44), 0.45, 0.4, 0.0, 1.0),
    "oscuro": ("Oscuro", (0.035, 0.042, 0.055), 0.7, 0.1, 0.0, 1.0),
    "goma": ("Goma", (0.07, 0.08, 0.10), 0.9, 0.0, 0.0, 1.0),
    "liston": ("Liston", (0.20, 0.23, 0.28), 0.8, 0.0, 0.0, 1.0),
    "lampara": ("Lampara", (0.85, 0.93, 1.00), 0.5, 0.0, 1.6, 1.0),
    "led": ("Led", (0.35, 0.75, 0.80), 0.5, 0.0, 0.8, 1.0),
    # Un color por salida, los mismos de PaqueteFiltro.COLOR_DESTINO.
    "cian": ("AcentoCian", (0.00, 0.94, 0.82), 0.5, 0.0, 0.55, 1.0),
    "rojo": ("AcentoRojo", (1.00, 0.16, 0.20), 0.5, 0.0, 0.55, 1.0),
    "ambar": ("AcentoAmbar", (1.00, 0.62, 0.06), 0.5, 0.0, 0.55, 1.0),
    "magenta": ("AcentoMag", (1.00, 0.18, 0.53), 0.5, 0.0, 0.55, 1.0),
    "brasa": ("Brasa", (1.00, 0.30, 0.04), 0.9, 0.0, 2.2, 1.0),
    "vidrio": ("Vidrio", (0.30, 0.90, 0.88), 0.1, 0.0, 0.15, 0.22),
    # Los iconos van en blanco y gris: el color delataria la respuesta.
    "icono": ("IconoClaro", (0.90, 0.93, 0.97), 0.6, 0.0, 0.35, 1.0),
    "icono_osc": ("IconoOscuro", (0.10, 0.13, 0.18), 0.7, 0.0, 0.0, 1.0),
}

_mats = {}


# --------------------------------------------------------------- utilidades
def preparar():
    vieja = bpy.data.scenes.get(ESCENA)
    if vieja is not None:
        for obj in list(vieja.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
        escena = vieja
    else:
        escena = bpy.data.scenes.new(ESCENA)
    for ventana in bpy.context.window_manager.windows:
        ventana.scene = escena
    for clave, (nombre, color, rug, metal, emi, alfa) in MATERIALES.items():
        mat = bpy.data.materials.get(nombre) or bpy.data.materials.new(nombre)
        mat.use_nodes = True
        # Por tipo y no por nombre: el nombre del nodo cambia con el idioma.
        bsdf = next(n for n in mat.node_tree.nodes
                    if n.bl_idname == "ShaderNodeBsdfPrincipled")
        campos = {"Base Color": (*color, 1.0), "Roughness": rug,
                  "Metallic": metal, "Emission Color": (*color, 1.0),
                  "Emission Strength": emi, "Alpha": alfa}
        for campo, valor in campos.items():
            if campo in bsdf.inputs:
                bsdf.inputs[campo].default_value = valor
        if alfa < 1.0 and hasattr(mat, "surface_render_method"):
            mat.surface_render_method = "BLENDED"
        mat.diffuse_color = (*color, alfa)
        _mats[clave] = mat
    return escena


class Pieza:
    """Acumula primitivas en una sola malla con varios materiales."""

    def __init__(self, nombre, origen=(0, 0, 0), giro=None):
        self.nombre = nombre
        self.origen = Vector(origen)
        self.giro = giro or Matrix.Identity(4)
        self.bm = bmesh.new()
        self.claves = []

    def _mat(self, caras, clave, suave=False):
        if clave not in self.claves:
            self.claves.append(clave)
        i = self.claves.index(clave)
        for c in caras:
            c.material_index = i
            c.smooth = suave

    def _meter(self, bm2, matriz, clave, suave=False):
        malla = bpy.data.meshes.new("tmp")
        bm2.transform(matriz)
        bm2.to_mesh(malla)
        bm2.free()
        antes = len(self.bm.faces)
        self.bm.from_mesh(malla)
        bpy.data.meshes.remove(malla)
        self.bm.faces.ensure_lookup_table()
        self._mat(self.bm.faces[antes:], clave, suave)

    def caja(self, centro, tam, clave, rot=None, bisel=0.0):
        b = bmesh.new()
        bmesh.ops.create_cube(b, size=1.0)
        bmesh.ops.scale(b, vec=tam, verts=b.verts)
        if bisel > 0.0:
            bmesh.ops.bevel(b, geom=list(b.edges), offset=bisel, segments=2,
                            profile=0.7, affect="EDGES")
        self._meter(b, Matrix.Translation(centro) @ (rot or Matrix.Identity(4)), clave)

    def cilindro(self, centro, radio, alto, clave, rot=None, lados=32,
                 radio2=None, tapas=True):
        b = bmesh.new()
        bmesh.ops.create_cone(b, cap_ends=tapas, segments=lados, radius1=radio,
                              radius2=radio if radio2 is None else radio2, depth=alto)
        self._meter(b, Matrix.Translation(centro) @ (rot or Matrix.Identity(4)),
                    clave, suave=lados > 16 and not tapas)

    def aro(self, centro, radio, grosor, clave, rot=None, lados=40):
        b = bmesh.new()
        n = 8
        filas = []
        for i in range(lados):
            a = math.tau * i / lados
            fila = []
            for k in range(n):
                t = math.tau * k / n
                r = radio + grosor * math.cos(t)
                fila.append(b.verts.new((r * math.cos(a), r * math.sin(a),
                                         grosor * math.sin(t))))
            filas.append(fila)
        for i in range(lados):
            for k in range(n):
                j, m = (i + 1) % lados, (k + 1) % n
                b.faces.new((filas[i][k], filas[j][k], filas[j][m], filas[i][m]))
        self._meter(b, Matrix.Translation(centro) @ (rot or Matrix.Identity(4)),
                    clave, suave=True)

    def prisma(self, puntos, centro, grosor, clave, rot=None):
        """Extruye un contorno 2D (x, y) antihorario a lo largo de Z."""
        b = bmesh.new()
        abajo = [b.verts.new((x, y, -grosor / 2)) for x, y in puntos]
        arriba = [b.verts.new((x, y, grosor / 2)) for x, y in puntos]
        b.faces.new(arriba)
        b.faces.new(list(reversed(abajo)))
        n = len(puntos)
        for i in range(n):
            j = (i + 1) % n
            b.faces.new((abajo[i], abajo[j], arriba[j], arriba[i]))
        self._meter(b, Matrix.Translation(centro) @ (rot or Matrix.Identity(4)), clave)

    def crear(self, escena):
        malla = bpy.data.meshes.new(self.nombre)
        self.bm.to_mesh(malla)
        self.bm.free()
        for clave in self.claves:
            malla.materials.append(_mats[clave])
        obj = bpy.data.objects.new(self.nombre, malla)
        obj.matrix_world = Matrix.Translation(self.origen) @ self.giro
        escena.collection.objects.link(obj)
        return obj


def rx(g):
    return Matrix.Rotation(math.radians(g), 4, "X")


def rz(g):
    return Matrix.Rotation(math.radians(g), 4, "Z")


# ---------------------------------------------------------------- escenario
def cabina(escena):
    p = Pieza("Cabina")
    p.caja((0, -1.4, -0.05), (4.0, 3.6, 0.10), "suelo")
    p.caja((0, -1.4, 2.80), (4.0, 3.6, 0.10), "pared")
    p.caja((-1.98, -1.4, 1.35), (0.10, 3.6, 2.9), "pared")
    p.caja((1.98, -1.4, 1.35), (0.10, 3.6, 2.9), "pared")
    p.caja((0, -3.15, 1.35), (4.0, 0.10, 2.9), "pared")
    # Marco de la ventana: fino, en el borde del campo de vision.
    p.caja((0, 0.24, 0.48), (4.0, 0.16, 0.96), "pared")
    p.caja((0, 0.22, 0.98), (4.0, 0.24, 0.06), "metal", bisel=0.015)
    p.caja((0, 0.24, 2.62), (4.0, 0.16, 0.36), "pared")
    p.caja((-1.86, 0.24, 1.7), (0.20, 0.20, 1.6), "metal", bisel=0.02)
    p.caja((1.86, 0.24, 1.7), (0.20, 0.20, 1.6), "metal", bisel=0.02)
    p.crear(escena)


# La mesa esta inclinada hacia el operador para que los botones se vean.
MESA_CENTRO = Vector((0.0, -0.76, 1.15))
MESA_GIRO = 14.0
BOTONES = {
    "Boton_Izq": ((-0.25, 0.0), "ambar", 90),
    "Boton_Arriba": ((0.0, 0.135), "cian", 0),
    "Boton_Der": ((0.25, 0.0), "magenta", -90),
    "Boton_Abajo": ((0.0, -0.135), "rojo", 180),
}


def consola(escena):
    giro = rx(MESA_GIRO)
    p = Pieza("Consola", MESA_CENTRO, giro)
    p.caja((0, 0, -0.05), (2.7, 0.62, 0.10), "metal", bisel=0.02)
    p.caja((0, 0.0, 0.003), (0.86, 0.50, 0.012), "oscuro", bisel=0.004)
    for lado in (-1, 1):
        p.caja((lado * 0.86, 0.04, 0.003), (0.62, 0.40, 0.012), "oscuro", bisel=0.004)
        for k in range(4):
            p.caja((lado * (0.64 + k * 0.12), 0.14, 0.014), (0.07, 0.05, 0.015),
                   "liston", bisel=0.004)
            p.cilindro((lado * (0.64 + k * 0.12), 0.02, 0.018), 0.022, 0.03, "metal",
                       lados=16)
        p.caja((lado * 0.82, -0.09, 0.012), (0.42, 0.02, 0.010), "led")
    p.crear(escena)
    pie = Pieza("Consola_Pie")
    pie.caja((0, -0.62, 0.53), (2.6, 0.40, 1.02), "pared", bisel=0.02)
    pie.crear(escena)

    flecha = [(-0.018, -0.042), (0.018, -0.042), (0.018, 0.002),
              (0.045, 0.002), (0.0, 0.050), (-0.045, 0.002), (-0.018, 0.002)]
    for nombre, ((x, y), color, angulo) in BOTONES.items():
        b = Pieza(nombre, MESA_CENTRO + giro @ Vector((x, y, 0.012)), giro)
        b.caja((0, 0, 0.016), (0.205, 0.118, 0.034), color, bisel=0.010)
        b.prisma(flecha, (0, 0, 0.0345), 0.006, "oscuro", rot=rz(angulo))
        b.crear(escena)


def nave(escena):
    p = Pieza("Nave")
    p.caja((0, 7.0, -0.05), (15.0, 14.6, 0.10), "suelo")
    for i in range(-3, 4):
        p.caja((i * 2.0, 7.0, 0.002), (0.03, 14.6, 0.006), "junta")
    for i in range(7):
        p.caja((0, 1.0 + i * 2.0, 0.002), (15.0, 0.03, 0.006), "junta")
    p.caja((0, 7.0, 5.65), (15.0, 14.6, 0.10), "pared")
    for lado in (-1, 1):
        p.caja((lado * 7.4, 7.0, 2.8), (0.10, 14.6, 5.7), "pared")
        for i in range(6):
            p.caja((lado * 7.32, 1.6 + i * 2.3, 2.9), (0.08, 2.1, 3.6), "panel", bisel=0.03)
        # Lamparas a lo largo del pasillo: dan la direccion de la cinta.
        for i in range(4):
            p.caja((lado * 2.1, 4.4 + i * 2.4, 5.45), (0.24, 1.7, 0.06), "lampara")
    p.caja((0, 14.2, 2.8), (15.0, 0.10, 5.7), "pared")
    for i in range(-3, 4):
        p.caja((i * 2.05, 14.12, 2.9), (1.9, 0.08, 3.8), "panel", bisel=0.03)
    p.crear(escena)

    r = Pieza("Racks")
    for lado in (-1, 1):
        for i in range(5):
            y = 5.4 + i * 1.7
            x = lado * 4.5
            r.caja((x, y, 1.35), (1.3, 1.45, 2.7), "metal", bisel=0.03)
            cara = x - lado * 0.66
            r.caja((cara, y, 1.40), (0.03, 1.25, 2.35), "oscuro")
            for k in range(7):
                z = 0.45 + k * 0.31
                r.caja((cara - lado * 0.02, y, z), (0.03, 1.15, 0.22), "liston")
                r.caja((cara - lado * 0.04, y - 0.42, z), (0.02, 0.16, 0.05), "led")
    r.crear(escena)


ALTO_CINTA = 1.15


def cinta(escena):
    p = Pieza("Cinta")
    z = ALTO_CINTA
    p.caja((0, 7.4, z - 0.10), (1.12, 8.4, 0.18), "goma")
    for lado in (-1, 1):
        p.caja((lado * 0.62, 7.4, z - 0.04), (0.12, 8.4, 0.26), "metal", bisel=0.02)
        p.caja((lado * 0.62, 7.4, z + 0.095), (0.035, 8.4, 0.012), "lampara")
        for i in range(5):
            p.caja((lado * 0.52, 3.8 + i * 1.8, (z - 0.2) / 2), (0.10, 0.10, z - 0.2), "metal")
    # Portal: un marco con la boca oscura, para ver salir los paquetes.
    p.caja((0, 11.9, 1.35), (2.7, 0.9, 2.7), "metal", bisel=0.05)
    p.caja((0, 11.44, 1.75), (1.7, 0.04, 1.35), "oscuro")
    for lado in (-1, 1):
        p.caja((lado * 0.92, 11.42, 1.75), (0.08, 0.05, 1.50), "lampara")
    p.caja((0, 11.42, 2.48), (1.92, 0.05, 0.08), "lampara")
    # Mesa de desvio: el punto desde el que salen los cuatro caminos.
    p.cilindro((0, 2.62, z - 0.10), 0.74, 0.18, "metal", lados=48)
    p.cilindro((0, 2.62, z - 0.005), 0.62, 0.02, "goma", lados=48)
    p.aro((0, 2.62, z + 0.005), 0.68, 0.016, "lampara")
    p.cilindro((0, 2.62, (z - 0.2) / 2), 0.26, z - 0.2, "metal", lados=24)
    p.crear(escena)

    # Los listones van aparte: Godot los desplaza en bucle de 0.5 m y la
    # cinta parece correr. El hueco entre ellos tiene que ser ese paso.
    l = Pieza("Cinta_Listones")
    for i in range(16):
        l.caja((0, 3.55 + i * 0.5, z - 0.006), (1.06, 0.07, 0.014), "liston")
    l.crear(escena)


def rampa(p, destino, color):
    """Tramo corto desde la mesa de desvio hasta la boca lateral."""
    a = Vector((0, 2.62, 0))
    d = Vector((destino[0], destino[1], 0)) - a
    largo = d.length - 0.70
    ang = math.degrees(math.atan2(d.y, d.x))
    medio = a + d.normalized() * (0.70 + largo / 2)
    giro = rz(ang)
    p.caja((medio.x, medio.y, ALTO_CINTA - 0.10), (largo, 0.86, 0.16), "goma", rot=giro)
    for lado in (-1, 1):
        borde = medio + giro @ Vector((0, lado * 0.47, 0))
        p.caja((borde.x, borde.y, ALTO_CINTA - 0.04), (largo, 0.09, 0.24), "metal",
               rot=giro, bisel=0.015)
        p.caja((borde.x, borde.y, ALTO_CINTA + 0.085), (largo, 0.035, 0.012), color, rot=giro)


def salidas(escena):
    """Cuatro bocas con cuatro siluetas distintas, no solo cuatro colores."""
    # IZQUIERDA, cuarentena: jaula cuadrada con franjas de peligro.
    destino = (-2.55, 3.05)
    p = Pieza("Salida_Izq")
    rampa(p, destino, "ambar")
    m = Matrix.Translation((*destino, 0)) @ rz(38)

    def en(pos):
        return m @ Vector(pos)

    g = rz(38)
    p.caja(en((0, 0.75, 1.55)), (1.60, 0.10, 1.70), "oscuro", rot=g)
    for lado in (-1, 1):
        p.caja(en((lado * 0.80, 0.35, 1.30)), (0.12, 0.90, 2.60), "metal", rot=g, bisel=0.02)
    p.caja(en((0, 0.35, 2.52)), (1.72, 0.90, 0.16), "metal", rot=g, bisel=0.02)
    p.caja(en((0, 0.35, 0.50)), (1.72, 0.90, 1.00), "metal", rot=g, bisel=0.02)
    for k in range(6):
        p.caja(en((-0.62 + k * 0.25, 0.60, 1.72)), (0.045, 0.045, 1.45), "liston", rot=g)
    for k in range(9):
        clave = "ambar" if k % 2 == 0 else "oscuro"
        z = 1.08 + k * 0.17
        for lado in (-1, 1):
            p.caja(en((lado * 0.80, -0.115, z)), (0.13, 0.03, 0.17), clave, rot=g)
    for k in range(10):
        clave = "ambar" if k % 2 == 0 else "oscuro"
        p.caja(en((-0.783 + k * 0.174, -0.115, 2.52)), (0.174, 0.03, 0.17), clave, rot=g)
    p.crear(escena)

    # DERECHA, cifrado: camara acorazada redonda.
    destino = (2.55, 3.05)
    p = Pieza("Salida_Der")
    rampa(p, destino, "magenta")
    m = Matrix.Translation((*destino, 0)) @ rz(-38)
    g = rz(-38)
    cara = g @ rx(90)
    p.caja(en((0, 0.50, 1.35)), (1.90, 0.80, 2.70), "metal", rot=g, bisel=0.05)
    p.cilindro(en((0, 0.09, 1.68)), 0.70, 0.04, "oscuro", rot=cara, lados=48)
    p.aro(en((0, 0.06, 1.68)), 0.76, 0.07, "magenta", rot=cara)
    p.aro(en((0, 0.04, 1.68)), 0.89, 0.045, "liston", rot=cara)
    for k in range(12):
        a = math.tau * k / 12
        p.cilindro(en((math.cos(a) * 0.89, -0.01, 1.68 + math.sin(a) * 0.89)),
                   0.045, 0.08, "panel", rot=cara, lados=12)
    p.crear(escena)

    # ARRIBA, red interna: tubo transparente que sube.
    p = Pieza("Salida_Arriba")
    p.aro((0, 2.80, 2.28), 0.66, 0.07, "cian")
    for z in (3.3, 4.2, 5.1):
        p.aro((0, 2.80, z), 0.63, 0.035, "cian")
    for k in range(4):
        a = math.tau * (k + 0.5) / 4
        p.caja((math.cos(a) * 0.66, 2.80 + math.sin(a) * 0.66, 3.95),
               (0.05, 0.05, 3.3), "metal")
    p.crear(escena)
    v = Pieza("Tubo_Vidrio")
    v.cilindro((0, 2.80, 3.95), 0.60, 3.3, "vidrio", tapas=False)
    v.crear(escena)

    # ABAJO, incinerador: horno abierto justo delante de la mesa.
    p = Pieza("Salida_Abajo")
    cy, an, fo, al = 1.30, 1.50, 0.86, 0.80
    p.caja((0, cy + fo / 2, al / 2), (an, 0.10, al), "metal", bisel=0.02)
    p.caja((0, cy - fo / 2, al / 2), (an, 0.10, al), "metal", bisel=0.02)
    for lado in (-1, 1):
        p.caja((lado * an / 2, cy, al / 2), (0.10, fo + 0.10, al), "metal", bisel=0.02)
        p.caja((lado * an / 2, cy, al + 0.01), (0.09, fo + 0.08, 0.035), "rojo")
    for s in (-1, 1):
        p.caja((0, cy + s * fo / 2, al + 0.01), (an, 0.09, 0.035), "rojo")
    p.crear(escena)
    b = Pieza("Horno_Brasas")
    b.caja((0, cy, 0.42), (an - 0.10, fo - 0.10, 0.04), "brasa")
    b.crear(escena)


def rotulos(escena):
    """Placa con la flecha del teclado. El texto lo pone Godot (Label3D)."""
    flecha = [(-0.045, -0.11), (0.045, -0.11), (0.045, 0.0), (0.115, 0.0),
              (0.0, 0.12), (-0.115, 0.0), (-0.045, 0.0)]
    for x, y, z, ancho, giro, color, angulo in (
            (-2.55, 2.75, 2.74, 1.95, 25, "ambar", 90),
            (2.55, 2.75, 2.74, 1.50, -25, "magenta", -90),
            (0.0, 2.02, 2.30, 1.75, 0, "cian", 0),
            (0.0, 1.82, 0.965, 1.75, 0, "rojo", 180)):
        p = Pieza("Rotulo", (x, y, z), rz(giro))
        p.caja((0, 0, 0), (ancho, 0.05, 0.32), "oscuro", bisel=0.015)
        p.caja((0, -0.022, -0.145), (ancho - 0.04, 0.02, 0.022), color)
        p.prisma(flecha, (-ancho / 2 + 0.19, -0.032, 0.015), 0.02, color,
                 rot=rx(90) @ rz(angulo))
        p.crear(escena)


# ------------------------------------------------------------------- iconos
def iconos(escena):
    """Una silueta por tipo de archivo, de unos 0.5 m, mirando al operador.

    Se construyen de pie: el plano del dibujo es XZ y el frente es -Y.
    """
    de_pie = rx(90)

    def nuevo(nombre):
        return Pieza("Icono_" + nombre)

    def hoja(p):
        p.prisma([(-0.19, -0.25), (0.19, -0.25), (0.19, 0.13), (0.07, 0.25),
                  (-0.19, 0.25)], (0, 0, 0.27), 0.05, "icono", rot=de_pie)
        p.prisma([(0.07, 0.13), (0.19, 0.13), (0.07, 0.25)], (0, -0.03, 0.27),
                 0.02, "icono_osc", rot=de_pie)

    # PROGRAMA: engranaje.
    p = nuevo("Programa")
    pts = []
    dientes = 8
    for k in range(dientes):
        for f, r in ((0.00, 0.19), (0.22, 0.19), (0.30, 0.265), (0.70, 0.265), (0.78, 0.19)):
            a = math.tau * (k + f) / dientes
            pts.append((math.cos(a) * r, math.sin(a) * r))
    p.prisma(pts, (0, 0, 0.27), 0.07, "icono", rot=de_pie)
    p.cilindro((0, -0.036, 0.27), 0.095, 0.02, "icono_osc", rot=de_pie, lados=24)
    p.crear(escena)

    # DOCUMENTO: hoja con renglones.
    p = nuevo("Documento")
    hoja(p)
    for k, largo in enumerate((0.16, 0.27, 0.27, 0.20)):
        p.caja((-0.135 + largo / 2, -0.03, 0.40 - k * 0.085), (largo, 0.02, 0.028), "icono_osc")
    p.crear(escena)

    # IMAGEN: marco con montanas y sol.
    p = nuevo("Imagen")
    p.caja((0, 0, 0.27), (0.56, 0.05, 0.44), "icono", bisel=0.012)
    p.caja((0, -0.026, 0.27), (0.47, 0.01, 0.35), "icono_osc")
    p.prisma([(-0.22, -0.16), (0.10, -0.16), (-0.06, 0.07)], (0, -0.036, 0.27), 0.02,
             "icono", rot=de_pie)
    p.prisma([(-0.01, -0.16), (0.22, -0.16), (0.11, 0.00)], (0, -0.040, 0.27), 0.02,
             "icono", rot=de_pie)
    p.cilindro((0.13, -0.036, 0.37), 0.045, 0.02, "icono", rot=de_pie, lados=20)
    p.crear(escena)

    # LLAVE.
    p = nuevo("Llave")
    p.aro((-0.17, 0, 0.27), 0.105, 0.036, "icono", rot=de_pie)
    p.caja((0.10, 0, 0.27), (0.36, 0.06, 0.065), "icono", bisel=0.01)
    p.caja((0.16, 0, 0.20), (0.055, 0.06, 0.12), "icono", bisel=0.01)
    p.caja((0.25, 0, 0.19), (0.055, 0.06, 0.15), "icono", bisel=0.01)
    p.crear(escena)

    # CERTIFICADO: hoja con sello y cintas.
    p = nuevo("Certificado")
    p.caja((0, 0, 0.30), (0.56, 0.05, 0.38), "icono", bisel=0.012)
    for k, largo in enumerate((0.36, 0.36, 0.20)):
        p.caja((-0.20 + largo / 2, -0.03, 0.41 - k * 0.075), (largo, 0.02, 0.026), "icono_osc")
    for lado in (-1, 1):
        p.caja((0.16 + lado * 0.035, -0.045, 0.10), (0.05, 0.02, 0.17), "icono_osc",
               rot=Matrix.Rotation(math.radians(-lado * 12), 4, "Y"))
    p.cilindro((0.16, -0.05, 0.20), 0.085, 0.03, "icono_osc", rot=de_pie, lados=20)
    p.cilindro((0.16, -0.068, 0.20), 0.050, 0.02, "icono", rot=de_pie, lados=20)
    p.crear(escena)

    # DATOS: el cilindro clasico de base de datos.
    p = nuevo("Datos")
    for k in range(3):
        p.cilindro((0, 0, 0.11 + k * 0.165), 0.20, 0.13, "icono", lados=32)
        p.cilindro((0, 0, 0.19 + k * 0.165), 0.18, 0.035, "icono_osc", lados=32)
    p.crear(escena)

    # WEB: globo con meridianos.
    p = nuevo("Web")
    b = bmesh.new()
    bmesh.ops.create_uvsphere(b, u_segments=28, v_segments=16, radius=0.225)
    p._meter(b, Matrix.Translation((0, 0, 0.27)), "icono_osc", suave=True)
    p.aro((0, 0, 0.27), 0.232, 0.016, "icono")
    for dz in (-0.12, 0.12):
        p.aro((0, 0, 0.27 + dz), 0.200, 0.014, "icono")
    for g in (0, 60, 120):
        p.aro((0, 0, 0.27), 0.232, 0.014, "icono", rot=rz(g) @ de_pie)
    p.crear(escena)


# ----------------------------------------------------------------- exportar
def exportar(escena, ruta, prefijo_iconos):
    os.makedirs(os.path.dirname(ruta), exist_ok=True)
    capa = escena.view_layers[0]
    for obj in escena.objects:
        es_icono = obj.name.startswith("Icono_")
        obj.select_set(es_icono == prefijo_iconos, view_layer=capa)
    bpy.ops.export_scene.gltf(filepath=ruta, export_format="GLB", use_selection=True,
                              use_active_scene=True, export_apply=True, export_yup=True,
                              export_materials="EXPORT")
    print("escrito:", ruta)


def construir(raiz):
    escena = preparar()
    cabina(escena)
    consola(escena)
    nave(escena)
    cinta(escena)
    salidas(escena)
    rotulos(escena)
    iconos(escena)
    escena.view_layers[0].update()
    exportar(escena, os.path.join(raiz, "modelos", "CabinaFiltro.glb"), False)
    exportar(escena, os.path.join(raiz, "modelos", "IconosFiltro.glb"), True)
    # Solo para trabajar comodo en Blender: los iconos, a un lado.
    for i, obj in enumerate(o for o in escena.objects if o.name.startswith("Icono_")):
        obj.location = (-2.1 + i * 0.7, -4.5, 0.0)


if __name__ == "__main__":
    if "--" in sys.argv:
        RAIZ = sys.argv[sys.argv.index("--") + 1]
    else:
        # Ajusta la ruta si tu copia del repositorio esta en otro sitio.
        RAIZ = os.path.join(os.path.expanduser("~"), "Documents", "juegp")
    construir(RAIZ)
