"""Run in a fresh Blender background process. Blender +Y maps to Godot -Z."""

from math import cos, pi, sin, tau
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils import Euler, Vector


ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "models"
BLACK, RUBBER, SLATE = "111325", "24243b", "404567"
WHITE, SILVER, GOLD = "fff8de", "abbcd0", "ffcb39"
LIGHT, RED = "dbffff", "ff304d"
KIRO = ("ff7228", "be3437", "ffaf41", GOLD)
LUMA = ("27e0c6", "067c9e", "90fff1", "8b68f0")


def rgba(code):
    return (*[v / 255 for v in bytes.fromhex(code)], 1.0)


def rotate(point, rotation, center):
    return Euler(rotation).to_matrix() @ Vector(point) + Vector(center)


class Model:
    """One colored surface per independently movable part."""

    def __init__(self):
        self.verts = []
        self.faces = []
        self.paint = []

    def face(self, indices, color):
        self.faces.append(indices)
        self.paint.append(color)

    def loft(self, rings, color, cap=None):
        width = len(rings[0])
        start = len(self.verts)
        for ring in rings:
            self.verts.extend(ring)
        ends = cap or (color(0, 0) if callable(color) else color)
        self.face(list(range(start, start + width)), ends)
        for i in range(len(rings) - 1):
            for j in range(width):
                a = start + i * width + j
                b = start + i * width + (j + 1) % width
                self.face([a, b, b + width, a + width], color(i, j) if callable(color) else color)
        self.face(list(range(len(self.verts) - width, len(self.verts))), ends)

    def box(self, center, size, color, rotation=(0, 0, 0)):
        x, y, z = Vector(size) / 2
        self.loft([[rotate((a, b, h), rotation, center)
                    for a, b in [(-x, -y), (x, -y), (x, y), (-x, y)]] for h in (-z, z)], color)

    def hull(self, sections, color, offset=0, cap=None):
        rings = []
        for y, w, low, high in sections:
            cut = min(w * .28, (high - low) * .32)
            corners = [(-w + cut, low), (w - cut, low), (w, low + cut), (w, high - cut),
                       (w - cut, high), (-w + cut, high), (-w, high - cut), (-w, low + cut)]
            rings.append([(x + offset, y, z) for x, z in corners])
        self.loft(rings, color, cap)

    def lathe(self, center, profile, color, sides=12, rotation=(0, 0, 0), cap=None):
        self.loft([[rotate((radius * cos(tau * j / sides), radius * sin(tau * j / sides), z),
                           rotation, center) for j in range(sides)] for z, radius in profile], color, cap)

    def oval(self, center, size, color, rotation=(0, 0, 0), sides=10):
        x, y, z = size
        self.loft([[rotate((x * cos(tau * j / sides) * r, y * sin(tau * j / sides) * r, z * h),
                           rotation, center) for j in range(sides)]
                   for h, r in [(-.92, .43), (-.5, .89), (.15, 1), (.73, .72), (.96, .32)]], color)

    def export(self, name):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.verts, [], self.faces)
        colors = mesh.color_attributes.new(name="Paint", type="BYTE_COLOR", domain="CORNER")
        for polygon, paint in zip(mesh.polygons, self.paint):
            for index in polygon.loop_indices:
                colors.data[index].color_srgb = rgba(paint)
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        bm.to_mesh(mesh)
        bm.free()
        mesh.update()
        mesh.materials.append(material)
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.export_scene.gltf(
            filepath=str(OUTPUT / (name + ".glb")), export_format="GLB", use_selection=True,
            export_texcoords=False, export_animations=False, export_vertex_color="ACTIVE",
            export_materials="NONE", export_active_vertex_color_when_no_material=True,
        )
        print(name, len(mesh.loop_triangles), "triangles")
        return obj


def wheel():
    m = Model()
    m.lathe((0, 0, 0), [(-.235, .33), (-.164, .42), (.139, .42), (.211, .395), (.235, .33)],
            lambda i, j: BLACK if i in (0, 3) else (RUBBER if j % 4 else "1d1e30"), 16, (0, pi / 2, 0))
    # Only +X faces out; the left wheels are turned around on the kart.
    m.lathe((0, 0, 0), [(.235, .284), (.247, .27), (.25, .228), (.25, .215)],
            lambda i, j: [SLATE, WHITE, SILVER][i], 14, (0, pi / 2, 0), BLACK)
    for i in range(3):
        m.box((.255, 0, 0), (.018, .44, .043), SILVER, (i * pi / 3, 0, 0))
    m.lathe((0, 0, 0), [(.262, .09), (.276, .077)], GOLD, 8, (0, pi / 2, 0))
    return m.export("wheel")


def chassis(name, colors, fins):
    m = Model()
    paint, shadow, bright, stripe = colors
    m.hull([(-1.62, .71, .19, .4), (-1.21, .83, .14, .45), (.75, .8, .14, .36),
            (1.67, .84, .18, .33), (1.78, .65, .2, .29)], BLACK)
    m.hull([(-1.54, .74, .38, .67), (-1.26, .8, .32, .83), (-.59, .69, .23, .75),
            (.52, .65, .25, .7), (1.12, .61, .25, .67), (1.66, .7, .3, .49)],
           lambda i, j: shadow if j in (0, 1, 7) else bright if j in (3, 5) else paint, cap=paint)
    m.hull([(-.7, .52, .55, 1.04), (-.53, .57, .55, 1.12), (-.24, .53, .36, .92)], RUBBER)
    m.hull([(.63, .46, .61, .9), (.82, .46, .62, .86), (1.41, .35, .52, .62)], paint)
    m.hull([(.75, .31, .78, .913), (1.39, .17, .5, .66), (1.67, .1, .42, .51)], stripe)
    for side in (-1, 1):
        m.box((side * .075, 1.098, .787), (.027, .4, .022), WHITE, (-.373, 0, 0))
    m.box((0, 1.68, .375), (1.05, .08, .12), BLACK)
    m.box((0, 1.727, .41), (.67, .02, .038), LIGHT)
    m.box((0, 1.726, .24), (1.32, .087, .055), stripe)
    m.box((0, -1.558, .52), (1.39, .07, .18), BLACK)
    for y in (-1.04, 1.0):
        m.lathe((0, y, .41), [(-.9, .085), (.9, .085)], SLATE, 6, (0, pi / 2, 0))
    for side in (-1, 1):
        x = side * .83
        m.hull([(-.65, .18, .21, .61), (-.28, .29, .19, .78), (.53, .22, .18, .59),
                (.74, .1, .25, .45)], lambda i, j: stripe if j in (2, 6) else paint, x)
        m.box((side * 1.07, -.03, .39), (.027, .42, .15), BLACK, (0, 0, side * .09))
        m.box((side * 1.01, 0, .233), (.22, 1.18, .072), BLACK)
        for j in range(3):
            m.box((x, -.2 + j * .133, .77 - j * .032), (.32, .068, .026), RUBBER, (-.23, 0, 0))
        m.hull([(.9, .13, .4, .6), (1.38, .275, .33, .67), (1.66, .18, .3, .57)], paint, side * .65)
        m.box((side * .62, 1.657, .46), (.397, .06, .143), BLACK, (0, side * .13, 0))
        m.box((side * .62, 1.69, .475), (.336, .027, .059), LIGHT, (0, side * .13, 0))
        m.box((side * .875, 1.47, .248), (.167, .448, .12), stripe, (.06, 0, side * .18))
        m.box((side * .51, -1.6, .54), (.34, .036, .091), RED, (0, side * .13, 0))
        m.box((side * .51, -1.624, .557), (.31, .02, .028), "fff3a7", (0, side * .13, 0))
        m.lathe((side * .37, -1.55, .294), [(-.05, .148), (.13, .125), (.135, .094)],
                lambda i, j: SLATE if i == 0 else SILVER, 10, (pi / 2, 0, 0), BLACK)
        m.lathe((side * .37, -1.55, .294), [(.136, .06), (.14, .06)], bright, 9, (pi / 2, 0, 0))
        m.box((side * .48, -1.14, .918), (.088, .23, .556), BLACK, (.36, 0, 0))
        if fins:
            m.hull([(-1.65, .044, .86, 1.43), (-1.42, .084, .71, 1.24), (-.87, .073, .59, .78)], stripe, side * .855)
            m.box((side * .645, -1.34, 1.106), (.95, .324, .102), paint, (-.2, side * -.215, 0))
        else:
            m.box((side * 1.02, -1.32, 1.17), (.095, .55, .26), paint, (-.22, 0, 0))
            m.box((side * .755, -1.32, 1.213), (.17, .41, .042), stripe, (-.16, 0, 0))
    if not fins:
        m.box((0, -1.32, 1.149), (2.045, .422, .114), BLACK, (-.16, 0, 0))
        m.box((0, -1.54, 1.188), (1.95, .041, .052), WHITE)
    else:
        m.box((0, -1.32, 1.017), (1.05, .336, .104), RUBBER, (-.2, 0, 0))
    for i in (-1, 0, 1):
        m.box((i * .099, -1.612, .519), (.061, .026, .094), GOLD, (0, .32, 0))
    return m.export(name)


def driver(name, colors, long_ears):
    m = Model()
    paint, shadow, bright, stripe = colors
    m.oval((0, .012, .945), (.43, .38, .426), RUBBER)
    m.lathe((0, .622, 1.032), [(-.04, .26), (.032, .26)], BLACK, 12, (1.02, 0, 0))
    for side in (-1, 1):
        m.oval((side * .389, .251, .98), (.165, .38, .165), paint, (.22, 0, side * .13), 8)
        m.oval((side * .283, .548, 1.077), (.16, .17, .166), WHITE, sides=8)
    head = [(1.16, .34), (1.25, .508), (1.454, .615), (1.756, .595),
            (1.943, .505), (2.052, .343), (2.1, .16)]
    m.lathe((0, -.052, 0), head, lambda i, j: [BLACK, shadow, paint, paint, bright, bright][i],
            16, cap=bright)
    m.lathe((0, -.052, 0), [(1.372, .588), (1.445, .62)], WHITE, 16)
    # A curved, recessed visor rather than a flat face texture.
    angles = [i * 1.42 / 7 for i in range(-7, 8)]
    visor = [(1.345, .607), (1.427, .65), (1.71, .647), (1.83, .591), (1.852, .583)]
    m.loft([[(r * sin(a), -.052 + r * cos(a), z) for a in angles]
            for z, r in visor], lambda i, j: [BLACK, "121a33", "213555", SILVER][i], BLACK)
    for side in (-1, 1):
        m.oval((side * .207, .562, 1.565), (.059, .028, .128), LIGHT, (0, side * .05, -side * .31), 6)
        m.box((side * .35, .49, 1.734), (.188, .012, .025), "779bbc", (0, 0, -side * .58))
        m.box((side * .332, .515, 1.44), (.096, .04, .032), stripe, (0, 0, -side * .55))
        m.lathe((side * .57, -.047, 1.58), [(0, .195), (.057, .205), (.102, .16)],
                BLACK, 12, (0, side * pi / 2, 0), WHITE)
        m.lathe((side * .57, -.047, 1.58), [(.103, .113), (.115, .088)], stripe, 10, (0, side * pi / 2, 0))
        if long_ears:
            m.oval((side * .272, -.145, 2.247), (.144, .121, .483), paint, (.23, side * .29, 0))
            m.oval((side * .282, -.052, 2.293), (.087, .048, .35), stripe, (.23, side * .29, 0))
            m.oval((side * .29, -.255, 2.29), (.062, .024, .338), WHITE, (.23, side * .29, 0))
        else:
            for depth, radius, col in [(0, .226, paint), (.139, .144, stripe), (-.138, .133, shadow)]:
                m.loft([[(side * .335 - radius, -.18 + depth, 1.944), (side * .335 + radius, -.18 + depth, 1.944),
                         (side * (.497 if not depth else .46), -.21 + depth, 2.382 if not depth else 2.279)],
                        [(side * .335 - radius, .02 + depth, 1.91), (side * .335 + radius, .02 + depth, 1.91),
                         (side * (.497 if not depth else .46), -.11 + depth, 2.382 if not depth else 2.279)]], col)
    m.lathe((0, -.505, 1.661), [(0, .201), (.15, .193)], shadow, 12, (pi / 2, 0, 0))
    for i in range(3):
        m.box(((i - 1) * .082, -.667, 1.658), (.049, .022, .149), WHITE, (0, .28, 0))
    return m.export(name)


def palm():
    m = Model()
    trunk = [(0, 0, .26), (2.5, .02, .21), (4.6, .25, .176), (6.34, .84, .163)]
    m.loft([[(x + r * cos(tau * i / 6), r * sin(tau * i / 6), z) for i in range(6)]
            for z, x, r in trunk], lambda i, j: ("82423d", "ae5f36", "d79043")[i])
    for i in range(9):
        a = i * 2.4
        rising = i % 2
        top = (.84, 0, 6.27)
        # Eight triangles per frond, including the underside visible from the road.
        base = len(m.verts)
        for length, width, height in [(0, 0, 0), (1.48, -.62, .5), (1.5, 0, .77), (1.48, .62, .5),
                                     (1.5, 0, .42), (3.14, 0, -.42)]:
            m.verts.append(rotate((length, width, height + rising * length * .41), (0, 0, a), top))
        for j in range(4):
            b, c = base + 1 + j, base + 1 + (j + 1) % 4
            color = rising + j % 2
            m.face([base, b, c], ("0b7b71", "12a680", "40c981")[color])
            m.face([c, b, base + 5], ("12a680", "4bc880", "98e354")[color])
    return m.export("palm")


def lighthouse():
    m = Model()
    m.lathe((0, 0, 0), [(0, 2.65), (1.2, 2.55), (1.4, 2.13), (5.7, 1.93), (9.8, 1.7),
                       (14.1, 1.53), (14.65, 2.13), (15.06, 2.13), (15.1, 1.38), (17.3, 1.38),
                       (17.4, 1.95), (18.75, .28)], lambda i, j: [
                           SLATE, WHITE, WHITE, "fc472b", WHITE, SLATE, BLACK, RED,
                           GOLD if j % 2 else "ffffbc", BLACK, "fc472b"][i], 12)
    for i in range(8):
        m.box((1.374 * cos(i * pi / 4), 1.374 * sin(i * pi / 4), 16.2), (.137, .137, 2.29), BLACK)
    m.lathe((0, 0, 0), [(18.7, .113), (20, .09)], BLACK, 6)
    return m.export("lighthouse")


def balloon():
    m = Model()
    m.lathe((0, 0, 0), [(0, .84), (1, .99), (3.7, 2.85), (6, 3.64), (7.7, 3.48),
                       (9.5, 2.49), (10.36, .95)], lambda i, j: GOLD if i == 0 else (WHITE if j % 2 else "fb4553"), 16)
    m.box((0, 0, -1.36), (1.29, 1.29, 1.16), "a75b31")
    for s in (-1, 1):
        m.box((.56 * s, 0, -.4), (.085, .1, 1.01), BLACK)
    return m.export("balloon")


if not bpy.app.background or bpy.data.filepath:
    raise RuntimeError("Use a fresh Blender --background --factory-startup process.")
OUTPUT.mkdir(exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
material = bpy.data.materials.new("Race paint")
material.use_nodes = True
attribute = material.node_tree.nodes.new("ShaderNodeVertexColor")
attribute.layer_name = "Paint"
material.node_tree.links.new(attribute.outputs["Color"], material.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
tire = wheel()
for index, (pilot, colors) in enumerate([("kiro", KIRO), ("luma", LUMA)]):
    x = index * 4
    chassis(pilot + "_body", colors, index == 1).location.x = x
    driver(pilot + "_pilot", colors, index == 1).location.x = x
    for side in (-1, 1):
        for y in (-1.04, 1):
            instance = tire.copy()
            bpy.context.collection.objects.link(instance)
            instance.location = (x + side * .962, y, .42)
            instance.rotation_euler.z = pi if side == -1 else 0
bpy.data.objects.remove(tire, do_unlink=True)
palm().location = (-5, -3, 0)
lighthouse().location = (11, -9, 0)
balloon().location = (-7, -18, 9)
if "--save-blend" in sys.argv:
    source = ROOT / "art" / "overflux.blend"
    if source.exists():
        raise FileExistsError("Do not overwrite an edited Blender source.")
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == "VIEW_3D":
                area.spaces.active.shading.color_type = "VERTEX"
    bpy.ops.wm.save_as_mainfile(filepath=str(source), compress=True)
