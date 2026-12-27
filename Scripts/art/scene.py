"""biblioteca's shelf, made in Blender: paper books, and iPads, Kindles and Mac minis standing in as books.

    python3 Scripts/art/textures.py TEXTURES
    blender -b --factory-startup -P Scripts/art/scene.py -- splash|shelf|icon TEXTURES OUT WIDTH HEIGHT SAMPLES

One unit is 10 cm, and the devices have their real sizes. `splash` frames the middle bay for the splash
screen; `shelf` frames a long stretch for the banner of the first page and of Settings; `icon` is the β of the
application icon, a PNG for Scripts/make-icon.py.
"""

from __future__ import annotations

import math
import random
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

VIEW, TEXTURES, OUT, WIDTH, HEIGHT, SAMPLES = sys.argv[sys.argv.index("--") + 1:]
TEXTURES = Path(TEXTURES)

GAP = 0.014
SHELF_HEIGHT, SHELF_DEPTH, BOARD = 2.78, 2.1, 0.13
FRONT = -0.22  # the edge of the boards, before the spines
BOOK_DEPTH = 1.5
PIXELS_PER_UNIT = 640  # as in textures.py
CORNER_STEPS = 14

ALUMINIUM, GRAPHITE, BLACK, PORT = "#d3d5d8", "#5a5c61", "#0c0c0e", "#050506"
WALL, PAGES = "#30507f", "#efe6d2"

LETTER_FONT = "/Library/Fonts/ParachuteFonts/PF CENTRO SLAB PRO/PFCentroSlabPro-Black.otf"

# width, height, thickness, corner radius
IPAD = (1.785, 2.476, 0.056, 0.17)
IPAD_MINI = (1.348, 1.954, 0.063, 0.15)
KINDLE = (1.27, 1.76, 0.081, 0.09)
MINI = (1.27, 1.27, 0.50, 0.27)
OLD_MINI = (1.97, 1.97, 0.36, 0.30)

LEFT = ["book:quijote", "kindle-face", "book:eyre", "ipad-edge", "book:faust", "book:commedia", "mini-edge", "book:iliad", "book:dracula", "ipad-edge", "book:candide", "book:moby", "mini-edge",
        "book:antigone", "book:pinocchio", "kindle-edge", "book:germinal", "book:havelaar"]
MIDDLE = ["book:odyssey", "book:hamlet", "ipad-edge", "book:faust", "book:commedia", "ipad-face",
          "book:quijote", "old-mini-edge", "book:kobzar", "stack", "kindle-face", "book:lusiadas",
          "kindle-edge", "book:middlemarch", "lean:walden"]
RIGHT = ["book:frankenstein", "book:decameron", "old-mini-edge", "book:iliad", "ipad-library", "book:eyre",
         "book:pinocchio", "kindle-edge", "book:dracula", "mini-edge", "book:havelaar", "book:moby", "ipad-edge", "book:antigone",
         "book:odyssey", "kindle-edge", "book:candide", "book:hamlet", "book:quijote"]


# MARK: Materials

def linear(color: str) -> tuple[float, ...]:
    channels = [int(color[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return (*(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in channels), 1)


def material(color: str = "#ffffff", rough: float = 0.6, metal: float = 0, coat: float = 0) -> bpy.types.Material:
    made = bpy.data.materials.new("material")
    made.use_nodes = True
    shader = made.node_tree.nodes["Principled BSDF"]
    for name, value in (("Base Color", linear(color)), ("Roughness", rough), ("Metallic", metal), ("Coat Weight", coat)):
        shader.inputs[name].default_value = value
    return made


def image(name: str) -> bpy.types.Image:
    return bpy.data.images.load(str(TEXTURES / f"{name}.png"), check_existing=True)


def pictured(name: str, rough: float, glow: float = 0, weave: bool = False) -> bpy.types.Material:
    """A picture as a surface: cloth with `weave`, a lit screen with `glow`."""
    made = material(rough=rough)
    nodes, links = made.node_tree.nodes, made.node_tree.links
    shader, picture = nodes["Principled BSDF"], nodes.new("ShaderNodeTexImage")
    picture.image = image(name)
    links.new(picture.outputs[0], shader.inputs["Base Color"])
    if glow:
        links.new(picture.outputs[0], shader.inputs["Emission Color"])
        shader.inputs["Emission Strength"].default_value = glow
    if weave:
        roughen(made, scale=150, strength=0.16)
    return made


def roughen(made: bpy.types.Material, scale: float, strength: float) -> None:
    nodes, links = made.node_tree.nodes, made.node_tree.links
    place, noise, bump = (nodes.new(f"ShaderNode{kind}") for kind in ("TexCoord", "TexNoise", "Bump"))
    noise.inputs["Scale"].default_value = scale
    bump.inputs["Strength"].default_value = strength
    bump.inputs["Distance"].default_value = 0.01
    links.new(place.outputs["Object"], noise.inputs["Vector"])
    links.new(noise.outputs[0], bump.inputs["Height"])
    links.new(bump.outputs[0], nodes["Principled BSDF"].inputs["Normal"])


def cloth_like(name: str) -> bpy.types.Material:
    """Plain cloth in the colour of a spine, for the boards of its book."""
    picture = image(name)
    width, height = picture.size
    start = 4 * (width * (height // 3) + 3)  # a third of the way up: clear of the bands and of the label
    made = material(rough=0.75)
    channels = picture.pixels[start:start + 3]
    color = "#" + "".join(f"{round(c * 255):02x}" for c in channels)
    made.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = linear(color)
    roughen(made, scale=150, strength=0.16)
    return made


def walnut(upright: bool) -> bpy.types.Material:
    made = material(rough=0.42, coat=0.12)
    nodes, links = made.node_tree.nodes, made.node_tree.links
    place, stretch, noise, ramp = (nodes.new(f"ShaderNode{kind}") for kind in ("TexCoord", "Mapping", "TexNoise", "ValToRGB"))
    stretch.inputs["Scale"].default_value = (8, 3, 0.35) if upright else (0.35, 3, 8)
    noise.inputs["Scale"].default_value = 3
    noise.inputs["Detail"].default_value = 9
    noise.inputs["Distortion"].default_value = 0.7
    for stop, (position, color) in zip(ramp.color_ramp.elements, ((0.3, "#4a2c1a"), (0.74, "#94613a"))):
        stop.position, stop.color = position, linear(color)
    links.new(place.outputs["Object"], stretch.inputs[0])
    links.new(stretch.outputs[0], noise.inputs[0])
    links.new(noise.outputs[0], ramp.inputs[0])
    links.new(ramp.outputs[0], nodes["Principled BSDF"].inputs["Base Color"])
    return made


# MARK: Shapes

def group() -> bpy.types.Object:
    empty = bpy.data.objects.new("group", None)
    bpy.context.scene.collection.objects.link(empty)
    return empty


def mesh(points, faces, surface, parent=None, uv=None, smooth=False) -> bpy.types.Object:
    data = bpy.data.meshes.new("mesh")
    data.from_pydata(points, [], faces)
    data.update()
    if uv:
        layer = data.uv_layers.new()
        for loop in data.loops:
            layer.data[loop.index].uv = uv[loop.vertex_index]
    if smooth:
        data.polygons.foreach_set("use_smooth", [True] * len(data.polygons))
    made = bpy.data.objects.new("mesh", data)
    data.materials.append(surface)
    bpy.context.scene.collection.objects.link(made)
    made.parent = parent
    return made


def bevel(made: bpy.types.Object, width: float, segments: int = 3) -> None:
    modifier = made.modifiers.new("bevel", "BEVEL")
    modifier.width, modifier.segments, modifier.limit_method = width, segments, "ANGLE"


def box(x, y, z, surface, parent=None, edge=0.008) -> bpy.types.Object:
    """A box between two values on each axis."""
    points = [(a, b, c) for a in x for b in y for c in z]
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    made = mesh(points, faces, surface, parent)
    if edge:
        bevel(made, edge)
    return made


def outline(width: float, height: float, radius: float) -> list[tuple[float, float]]:
    """A rectangle with round corners, standing on z = 0 and centred on x = 0."""
    corners = ((width / 2 - radius, height - radius, 0), (radius - width / 2, height - radius, 90),
               (radius - width / 2, radius, 180), (width / 2 - radius, radius, 270))
    return [(x + radius * math.cos(math.radians(start + 90 * step / CORNER_STEPS)),
             z + radius * math.sin(math.radians(start + 90 * step / CORNER_STEPS)))
            for x, z, start in corners for step in range(CORNER_STEPS + 1)]


def slab(width, height, thickness, radius, surface, parent, edge=0.012, front=0.0) -> bpy.types.Object:
    """A plate with round corners, its face at y = `front` towards the viewer."""
    ring = outline(width, height, radius)
    count = len(ring)
    points = [(x, y, z) for y in (front, front + thickness) for x, z in ring]
    sides = [(i, (i + 1) % count, (i + 1) % count + count, i + count) for i in range(count)]
    made = mesh(points, [tuple(reversed(range(count))), tuple(range(count, 2 * count)), *sides], surface, parent)
    data = made.data
    data.polygons.foreach_set("use_smooth", [len(polygon.vertices) == 4 for polygon in data.polygons])
    bevel(made, edge)
    return made


def screen(width, height, radius, surface, parent, front) -> None:
    """A picture with round corners."""
    ring = outline(width, height, radius)
    mesh([(x, front, z) for x, z in ring], [tuple(reversed(range(len(ring))))], surface, parent,
         uv=[(x / width + 0.5, z / height) for x, z in ring])


# MARK: Books

def book(name: str) -> tuple[bpy.types.Object, float, float]:
    """A book with a round back towards the viewer, centred on x = 0; also its thickness and height."""
    picture = image(name)
    width, height = (side / PIXELS_PER_UNIT for side in picture.size)
    whole, cover, board, columns = group(), cloth_like(name), 0.028, 24
    curve = [(i / columns, -0.2 * width * math.sqrt(max(0, 1 - (2 * i / columns - 1) ** 2))) for i in range(columns + 1)]
    points = [(width * (share - 0.5), y, z) for z in (0, height) for share, y in curve]
    uv = [(share, end) for end in (0, 1) for share, _ in curve]
    faces = [(i, i + 1, i + columns + 2, i + columns + 1) for i in range(columns)]
    back = mesh(points, faces, pictured(name, rough=0.7, weave=True), whole, uv, smooth=True)
    solid = back.modifiers.new("solid", "SOLIDIFY")
    solid.thickness, solid.offset = board, -1
    for left in (-width / 2, width / 2 - board):
        box((left, left + board), (0, BOOK_DEPTH), (0, height), cover, whole)
    box((board - width / 2, width / 2 - board), (0.01, BOOK_DEPTH - 0.04), (0.035, height - 0.035),
        material(PAGES, rough=0.9), whole, edge=0)
    return whole, width, height


# MARK: Devices

def tablet(size, picture: str | None) -> bpy.types.Object:
    """An iPad, its screen towards the viewer."""
    width, height, thickness, radius = size
    whole, bezel = group(), 0.085
    slab(width, height, thickness, radius, material(ALUMINIUM, rough=0.32, metal=1), whole)
    glass = group()
    glass.parent, glass.location.z = whole, 0.01
    slab(width - 0.02, height - 0.02, 0.006, radius - 0.01, material(BLACK, rough=0.08, coat=1), glass, 0.002, -0.004)
    if picture:
        face = group()
        face.parent, face.location.z = whole, bezel
        screen(width - 2 * bezel, height - 2 * bezel, radius - 0.07, pictured(picture, 0.25, glow=0.3), face, -0.006)
    for top in (0.32, 0.52):  # the volume buttons, on the long side
        box((-width / 2 - 0.006, -width / 2 + 0.01), (0.016, thickness - 0.016), (height - top - 0.15, height - top),
            material(ALUMINIUM, rough=0.3, metal=1), whole, edge=0.004)
    return whole


def kindle(picture: str | None) -> bpy.types.Object:
    """A Kindle: thin borders at three sides of the page and a broad one under it."""
    width, height, thickness, radius = KINDLE
    whole, side, foot = group(), 0.1, 0.24
    slab(width, height, thickness, radius, material("#1c1c1f", rough=0.55), whole, edge=0.022)
    if picture:
        page = group()
        page.parent, page.location.z = whole, foot
        screen(width - 2 * side, height - foot - side, 0.008, pictured(picture, 0.8, glow=0.12), page, -0.002)
    box((-width / 2 - 0.003, -width / 2 + 0.01), (0.026, 0.054), (0.3, 0.42), material("#3a3a3e", rough=0.4), whole, 0.002)
    return whole


def port(parent, along: float, across: float, length: float, width: float) -> None:
    """A dark hole in the side of a Mac mini that faces its local +z."""
    hole = group()
    hole.parent = parent
    hole.matrix_local = Matrix.Translation((along, across - width / 2, 0))
    slab(length, 0.012, width, 0.0055, material(PORT, rough=0.5), hole, edge=min(width * 0.45, 0.014))


def mac_mini(size, surface: str) -> bpy.types.Object:
    """A Mac mini on its back, its front on top (local +z); `lay` and `stand` turn it to the viewer."""
    width, height, thickness, radius = size
    whole = group()
    slab(width, height, thickness, radius, material(surface, rough=0.34, metal=1), whole, edge=0.03)
    front = group()
    front.parent, front.location.z = whole, height - 0.008
    middle = thickness / 2
    if size is MINI:
        port(front, -0.30, middle, 0.10, 0.036)
        port(front, -0.12, middle, 0.10, 0.036)
        port(front, 0.30, middle, 0.045, 0.045)
    else:
        port(front, 0.36, middle, 0.27, 0.03)  # the card slot of the older one is a slit
    lamp = material("#ffffff", rough=0.4)
    lamp.node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = linear("#fff4dc")
    lamp.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 5
    box((width * 0.33, width * 0.33 + 0.018), (middle - 0.009, middle + 0.009), (0, 0.012), lamp, front, edge=0.004)
    return whole


def turned(device: bpy.types.Object, turn: Matrix) -> bpy.types.Object:
    holder = group()
    device.parent = holder
    device.matrix_local = turn
    return holder


def edgewise(device, size) -> bpy.types.Object:
    """A tablet shown by its long side, like a very thin book pulled out a little, centred on x = 0."""
    width, _, thickness, _ = size
    return turned(device, Matrix.Translation((thickness / 2, width / 2 - 0.14, 0)) @ Matrix.Rotation(math.pi / 2, 4, "Z"))


def lay(device, height: float) -> bpy.types.Object:
    """A Mac mini lying flat, its front towards the viewer at y = 0."""
    return turned(device, Matrix.Translation((0, height, 0)) @ Matrix.Rotation(math.pi / 2, 4, "X"))


def stand(device, size) -> bpy.types.Object:
    """A Mac mini on its side with its front towards the viewer, like a book."""
    width, height, thickness, _ = size
    flat = lay(device, height)
    return turned(flat, Matrix.Translation((thickness / 2, 0, width / 2)) @ Matrix.Rotation(-math.pi / 2, 4, "Y"))


# MARK: The shelf

def stack() -> tuple[bpy.types.Object, float]:
    """Books and Mac minis lying on each other."""
    pile, level, length = group(), 0.0, 2.36
    for name in ("miserables", OLD_MINI, "emma", MINI):
        if isinstance(name, str):
            item, thickness, height = book(name)
            item.rotation_euler = (0, -math.pi / 2, 0)
            item.location = (height / 2, 0.02, level + thickness / 2)
        else:
            thickness = name[2]
            item = lay(mac_mini(name, ALUMINIUM), name[1])
            item.location = (-0.05 if name is OLD_MINI else 0.12, 0.05, level)
            item.rotation_euler = (0, 0, -0.03 if name is OLD_MINI else 0.10)
        item.parent = pile
        level += thickness + 0.004
    return pile, length


def leaning(name: str) -> tuple[bpy.types.Object, float]:
    """A book resting on the one at its left."""
    whole, width, height = book(name)
    angle = math.radians(9)
    whole.rotation_euler = (0, -angle, 0)
    span = width * math.cos(angle) + height * math.sin(angle)
    holder = group()
    whole.parent = holder
    whole.location = (span / 2 - width / 2 * math.cos(angle), 0, width / 2 * math.sin(angle))
    return holder, span


def facing(device, width: float) -> tuple[bpy.types.Object, float]:
    """A tablet with its screen out, tilted back a little."""
    device.rotation_euler = (-0.06, 0, 0)
    return turned(device, device.rotation_euler.to_matrix().to_4x4()), width + 0.05


def item(kind: str) -> tuple[bpy.types.Object, float]:
    """Something for the shelf, centred on x = 0, and the room it takes."""
    kind, _, name = kind.partition(":")
    match kind:
        case "book": return book(name)[:2]
        case "lean": return leaning(name)
        case "stack": return stack()
        case "ipad-face": return facing(tablet(IPAD, "screen-voyage"), IPAD[0])
        case "ipad-library": return facing(tablet(IPAD_MINI, "screen-library"), IPAD_MINI[0])
        case "kindle-face": return facing(kindle("screen-reader"), KINDLE[0])
        case "ipad-edge": return edgewise(tablet(IPAD, None), IPAD), IPAD[2] + 0.02
        case "kindle-edge": return edgewise(kindle(None), KINDLE), KINDLE[2] + 0.02
        case "mini-edge": return stand(mac_mini(MINI, ALUMINIUM), MINI), MINI[2] + 0.02
        case "old-mini-edge": return stand(mac_mini(OLD_MINI, ALUMINIUM), OLD_MINI), OLD_MINI[2] + 0.02
    raise ValueError(f"nothing called {kind} goes on the shelf")


def fill(names: list[str], left: float) -> float:
    """Stands the things side by side from `left`; returns where they end."""
    for name in names:
        made, width = item(name)
        depth = 0.1 if name.endswith("face") or name == "ipad-library" else random.uniform(0, 0.09)
        made.location = (left + width / 2, depth, 0)
        left += width + GAP
    return left


def build() -> tuple[float, float]:
    """Three bays of a shelf; returns the ends of the middle one."""
    random.seed(4)
    upright, lying = walnut(True), walnut(False)
    end = fill(MIDDLE, 0)
    fill(RIGHT, end + BOARD + 0.06)
    before = group()
    known = set(bpy.data.objects)
    length = fill(LEFT, 0)
    before.location.x = -length - BOARD - 0.06
    for made in set(bpy.data.objects) - known:
        if made.parent is None:
            made.parent = before
    reach, depth = (-14, end + 14), (FRONT, SHELF_DEPTH)
    for floor in (0, SHELF_HEIGHT + BOARD, -SHELF_HEIGHT):
        box(reach, depth, (floor - BOARD, floor), lying)
    for x in (-BOARD - 0.03, end + 0.03):
        box((x, x + BOARD), depth, (0, SHELF_HEIGHT), upright)
    box(reach, (SHELF_DEPTH, SHELF_DEPTH + 0.1), (-4, 6), material(WALL, rough=0.9), edge=0)
    return 0, end


# MARK: Light and camera

def light(place, target, power, size, color, size_y=None) -> None:
    data = bpy.data.lights.new("light", "AREA")
    data.energy, data.size, data.color = power, size, color
    if size_y:
        data.shape, data.size_y = "RECTANGLE", size_y
    made = bpy.data.objects.new("light", data)
    made.location = place
    made.rotation_euler = (Vector(target) - Vector(place)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(made)


def camera(place, target, width: float) -> None:
    """A camera that sees `width` units across at its target."""
    data = bpy.data.cameras.new("camera")
    data.angle = 2 * math.atan(width / 2 / (Vector(target) - Vector(place)).length)
    made = bpy.data.objects.new("camera", data)
    made.location = place
    made.rotation_euler = (Vector(target) - Vector(place)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(made)
    bpy.context.scene.camera = made


# MARK: The icon

def letter(body: str, height: float) -> float:
    """A letter standing on z = 0 and centred on x = 0; returns half its width."""
    curve = bpy.data.curves.new("letter", "FONT")
    curve.body, curve.font = body, bpy.data.fonts.load(LETTER_FONT)
    curve.size, curve.extrude, curve.bevel_depth, curve.bevel_resolution, curve.resolution_u = 3, 0.26, 0.035, 5, 32
    made = bpy.data.objects.new("letter", curve)
    bpy.context.scene.collection.objects.link(made)
    curve.materials.append(material("#fbf3e6", rough=0.38, coat=0.25))
    made.rotation_euler = (math.pi / 2, 0, 0)
    bpy.context.view_layer.update()
    scale = height / made.dimensions.y
    made.scale = (scale, scale, 1)
    bpy.context.view_layer.update()
    corners = [made.matrix_world @ Vector(corner) for corner in made.bound_box]
    left, right = min(c.x for c in corners), max(c.x for c in corners)
    made.location.x -= (left + right) / 2
    made.location.z -= min(c.z for c in corners)
    return (right - left) / 2


def icon() -> None:
    """The β with a book leaning on it, over nothing but their shadow: Scripts/make-icon.py adds the tile.

    The letter, the light and the camera are those of the icons of Zetesis and AnaZetesis.
    """
    half = letter("β", 3.05)
    thing, width, _ = book("icon")
    lean, touch = math.radians(15), 2.3  # how far up the letter the book rests
    foot = half + touch * math.tan(lean) + 0.02
    thing.rotation_euler = (0, -lean, 0)
    thing.location = (foot + width / 2 * math.cos(lean), -0.2, width / 2 * math.sin(lean))
    wall = box((-20, 20), (0.42, 0.5), (-20, 20), material(), edge=0)
    wall.is_shadow_catcher = True
    scene = bpy.context.scene
    scene.render.film_transparent, scene.view_settings.exposure = True, 0.35
    scene.view_settings.look = "AgX - Medium High Contrast"
    scene.render.image_settings.file_format, scene.render.image_settings.color_mode = "PNG", "RGBA"
    surround("#ffffff", 0.75)
    middle = (foot + width * math.cos(lean) - half) / 2
    light((-4.5, -6, 7), (0, 0, 1), 900, 2.2, (1, 0.96, 0.9))
    light((6, -6, 2), (0, 0, 0.4), 160, 5, (0.9, 0.95, 1))
    camera((middle + 0.9, -14, 3.0), (middle, 0, 1.5), 4.04)


def surround(color: str, strength: float) -> None:
    world = bpy.data.worlds.new("world")
    bpy.context.scene.world = world
    world.use_nodes = True
    background = world.node_tree.nodes["Background"]
    background.inputs[0].default_value, background.inputs[1].default_value = linear(color), strength


def renderer() -> None:
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples, scene.cycles.use_denoising = int(SAMPLES), True
    scene.render.resolution_x, scene.render.resolution_y = int(WIDTH), int(HEIGHT)
    scene.render.image_settings.file_format, scene.render.image_settings.quality = "JPEG", 90
    scene.view_settings.view_transform, scene.view_settings.look = "AgX", "AgX - High Contrast"
    scene.view_settings.exposure = -0.1
    preferences = bpy.context.preferences.addons["cycles"].preferences
    preferences.compute_device_type = "METAL"
    preferences.get_devices()
    for device in preferences.devices:
        device.use = device.type == "METAL"
    scene.cycles.device = "GPU"


def main() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    renderer()
    if VIEW == "icon":
        icon()
    else:
        shelf()
    bpy.context.scene.render.filepath = OUT
    bpy.ops.render.render(write_still=True)


def shelf() -> None:
    left, right = build()
    middle = (left + right) / 2
    surround("#dfe6f2", 0.4)
    light((middle - 6, -7, 6), (middle, 0, 1.2), 1100, 4, (1, 0.93, 0.84))
    light((middle + 7, -8, 2.5), (middle, 0, 1.2), 380, 6, (0.82, 0.9, 1))
    # A warm strip under the upper board, on the wall and the tops of the books.
    light((middle, 0.9, SHELF_HEIGHT - 0.02), (middle, 1.2, 0), 130, 26, (1, 0.78, 0.52), 0.12)
    if VIEW == "splash":
        camera((middle, -13, 1.75), (middle, 0, 1.36), right - left + 0.75)
    else:
        camera((middle, -24, 1.8), (middle, 0, 1.33), 24.6)


main()
