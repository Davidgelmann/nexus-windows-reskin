#!/usr/bin/env python3
"""Erzeugt Icons, Mauszeiger, Sperrbilder und das Startsymbol des Windows-Reskins.

Farben und Logo stammen aus nexus-os. Die Originale in source/nexus-os werden nur
gelesen. Aufruf: python3 source/build_assets.py
Benötigt: pip install cairosvg pillow, dazu llvm-rc und lld-link aus LLVM
"""
import io
import json
import math
import re
import shutil
import struct
import subprocess
import tempfile
from pathlib import Path

import cairosvg
from PIL import Image

HERE = Path(__file__).resolve().parent
KIT = HERE.parent
ORIGINALS = HERE / "nexus-os"
ASSETS = KIT / "assets"

# Farbrollen aus DarkPalette.qml und LightPalette.qml.
INK, PANEL, HOVER = "#0f1416", "#182023", "#222c30"
LIGHT, MUTED, EDGE = "#edf2f3", "#a5b3b9", "#73848b"
TEAL, TEAL_DEEP, RIBBON = "#56cfc4", "#0b6e69", "#0c454e"
DANGER = "#b3261e"
# Das Blau des Hintergrundbilds, aufgehellt, damit kleine Symbole auch auf Dunkel zu sehen sind.
BLUE, BLUE_DEEP = "#7d9bff", "#4460cc"


def svg(body, size):
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {size} {size}">{body}</svg>'


def render(source, pixels):
    data = cairosvg.svg2png(bytestring=source.encode(), output_width=pixels, output_height=pixels)
    return Image.open(io.BytesIO(data)).convert("RGBA")


def dib(image):
    """32-Bit-Bitmap mit Maske, wie .ico und .cur sie erwarten."""
    w, h = image.size
    r, g, b, a = image.transpose(Image.Transpose.FLIP_TOP_BOTTOM).split()
    pixels = Image.merge("RGBA", (b, g, r, a)).tobytes()
    stride = (w + 31) // 32 * 4
    alpha = a.tobytes()
    mask = bytearray(stride * h)
    for y in range(h):
        for x in range(w):
            if alpha[y * w + x] == 0:
                mask[y * stride + x // 8] |= 0x80 >> (x % 8)
    header = struct.pack("<IiiHHIIiiII", 40, w, h * 2, 1, 32, 0, len(pixels) + len(mask), 0, 0, 0, 0)
    return header + pixels + bytes(mask)


def container(images, hotspot=None, packed=False):
    """Baut eine .ico-Datei oder, mit hotspot in Bruchteilen der Größe, eine .cur-Datei."""
    kind = 1 if hotspot is None else 2
    head, blobs, offset = struct.pack("<HHH", 0, kind, len(images)), b"", 6 + 16 * len(images)
    for image in images:
        n = image.width
        if packed or n == 256 and hotspot is None:
            buffer = io.BytesIO()
            image.save(buffer, "PNG")
            blob = buffer.getvalue()
        else:
            blob = dib(image)
        a, b = (1, 32) if hotspot is None else (round(hotspot[0] * n), round(hotspot[1] * n))
        head += struct.pack("<BBBBHHII", n % 256, n % 256, 0, 0, a, b, len(blob), offset)
        offset += len(blob)
        blobs += blob
    return head + blobs


def chunk(name, data):
    return name + struct.pack("<I", len(data)) + data + b"\0" * (len(data) % 2)


def animation(frames, jiffies):
    """Baut eine .ani-Datei. Ein Jiffy ist 1/60 Sekunde."""
    header = struct.pack("<9I", 36, len(frames), len(frames), 0, 0, 0, 0, jiffies, 1)
    body = b"ACON" + chunk(b"anih", header) + chunk(b"LIST", b"fram" + b"".join(chunk(b"icon", f) for f in frames))
    return b"RIFF" + struct.pack("<I", len(body)) + body


# --- Icons, 256er Raster -----------------------------------------------------

DEFS = f"""<defs>
<linearGradient id="tile" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{HOVER}"/><stop offset="1" stop-color="{INK}"/></linearGradient>
<linearGradient id="glass" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{TEAL}"/><stop offset="1" stop-color="#2a9b93"/></linearGradient>
<linearGradient id="back" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{TEAL_DEEP}"/><stop offset="1" stop-color="{RIBBON}"/></linearGradient>
<linearGradient id="rim" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#e6fffb" stop-opacity="0.9"/><stop offset="1" stop-color="#e6fffb" stop-opacity="0.1"/></linearGradient>
<linearGradient id="blue" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{BLUE}"/><stop offset="1" stop-color="{BLUE_DEEP}"/></linearGradient>
<linearGradient id="paper" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffffff"/><stop offset="1" stop-color="#cfdadd"/></linearGradient>
</defs>"""

FOLDER = """<path d="M4 58a26 26 0 0 1 26-26h62a26 26 0 0 1 19 8l20 20h95a26 26 0 0 1 26 26v100H4z" fill="#1b857d"/>
<rect x="4" y="82" width="248" height="144" rx="26" fill="url(#glass)"/>
<rect x="8" y="86" width="240" height="136" rx="22" fill="none" stroke="url(#rim)" stroke-width="8"/>"""


def mark(x, y, scale):
    """Das N aus nexus-mark.svg, unverändert, nur verschoben und skaliert."""
    text = (ORIGINALS / "logos/nexus-mark.svg").read_text()
    inner = re.sub(r"<title>.*?</title>|<!--.*?-->", "", re.search(r"<svg[^>]*>(.*)</svg>", text, re.S)[1])
    return f'<g transform="translate({x} {y}) scale({scale}) translate(-128 -128)">{inner}</g>'


BIN = f"""<path d="M56 84h144l-13 132a24 24 0 0 1-24 22H93a24 24 0 0 1-24-22z" fill="url(#tile)" stroke="{EDGE}" stroke-width="8"/>
<path d="M104 124l5 76M152 124l-5 76" stroke="{MUTED}" stroke-width="14" stroke-linecap="round"/>"""
LID = f"""<path d="M100 56V46a16 16 0 0 1 16-16h24a16 16 0 0 1 16 16v10" fill="none" stroke="{EDGE}" stroke-width="14"/>
<rect x="34" y="56" width="188" height="30" rx="15" fill="{LIGHT}" stroke="{EDGE}" stroke-width="6"/>"""

ICONS = {
    "folder": FOLDER,
    "user-folder": FOLDER + f'<g fill="{INK}"><circle cx="128" cy="126" r="25"/><path d="M78 206a50 44 0 0 1 100 0z"/></g>',
    "this-pc": f"""<path d="M100 196h56l10 34H90z" fill="{MUTED}"/><rect x="62" y="220" width="132" height="24" rx="12" fill="{LIGHT}" stroke="{EDGE}" stroke-width="6"/>
<rect x="11" y="19" width="234" height="178" rx="28" fill="url(#tile)" stroke="{EDGE}" stroke-width="14"/><rect x="11" y="19" width="234" height="178" rx="28" fill="none" stroke="{LIGHT}" stroke-width="8"/>""" + mark(128, 108, 1.0),
    "network": f"""<path d="M128 62L52 194H204z" fill="none" stroke="{EDGE}" stroke-width="26" stroke-linejoin="round"/>
<g fill="url(#glass)" stroke="{TEAL_DEEP}" stroke-width="8"><circle cx="128" cy="58" r="46"/><circle cx="54" cy="194" r="46"/><circle cx="202" cy="194" r="46"/></g>""",
    "recycle-empty": BIN + LID,
    "recycle-full": f"""<g fill="url(#glass)" stroke="{TEAL_DEEP}" stroke-width="6"><rect x="68" y="22" width="62" height="80" rx="10" transform="rotate(-12 99 62)"/>
<rect x="124" y="16" width="62" height="86" rx="10" transform="rotate(10 155 59)"/></g>""" + BIN
    + f'<rect x="34" y="70" width="188" height="28" rx="14" fill="{LIGHT}" stroke="{EDGE}" stroke-width="6"/>',
}
ICON_SIZES = (16, 20, 24, 32, 40, 48, 64, 96, 256)

# --- App-Icons, 256er Raster --------------------------------------------------

# Die Kachel stammt aus nexus-logo.svg, Blau und Petrol aus dem Hintergrundbild.
TILES = {"dark": (HOVER, INK), "navy": ("#2b3f80", "#121b38"), "teal": ("#14716c", "#0a3239")}
APP_SIZES = (16, 20, 24, 32, 40, 48, 64, 256)


def glyph(name, accent):
    """Ein Zeichen aus source/glyphs: Linien von Lucide oder Marken von Simple Icons."""
    text = (HERE / f"glyphs/{name}.svg").read_text()
    parts = re.findall(r"<(?:path|rect|circle|line|polyline|polygon|ellipse)\b[^>]*?/>", text, re.S)
    if "lucide" not in text:
        return f'<g transform="translate(128 128) scale(5.6) translate(-12 -12)" fill="{LIGHT}">{"".join(parts)}</g>'
    parts = [part.replace("/>", f' stroke="{TEAL if i in accent else LIGHT}"/>') for i, part in enumerate(parts)]
    return (f'<g transform="translate(128 128) scale(6.4) translate(-12 -12)" fill="none" stroke-width="2.4"'
            f' stroke-linecap="round" stroke-linejoin="round">{"".join(parts)}</g>')


def app_icon(app):
    top, bottom = TILES[app["tile"]]
    if app["glyph"] == "files":
        drawing = f'<g transform="translate(128 128) scale(0.62) translate(-128 -134)">{FOLDER}</g>'
    else:
        drawing = glyph(app["glyph"], app["accent"])
    return f"""{DEFS}<defs><linearGradient id="app" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{top}"/><stop offset="1" stop-color="{bottom}"/></linearGradient></defs>
<rect x="8" y="8" width="240" height="240" rx="60" fill="url(#app)"/>
<rect x="10" y="10" width="236" height="236" rx="58" fill="none" stroke="{EDGE}" stroke-opacity="0.45" stroke-width="4"/>{drawing}"""


def png(image):
    buffer = io.BytesIO()
    image.save(buffer, "PNG", optimize=True)
    return buffer.getvalue()


def build_apps():
    folder = ASSETS / "apps"
    folder.mkdir(exist_ok=True)
    for app in json.loads((KIT / "windhawk/apps.json").read_text()):
        source = svg(app_icon(app), 256)
        images = [render(source, n) for n in APP_SIZES]
        (folder / f"{app['icon']}.ico").write_bytes(container(images, packed=True))
        (folder / f"{app['icon']}.png").write_bytes(png(render(source, 128)))


# --- Symbole des Explorers ----------------------------------------------------

SHELL_SIZES = (16, 20, 24, 32, 40, 48, 64, 96, 256)
MONITOR = f"""<path d="M100 190h56l10 40H90z" fill="{MUTED}"/><rect x="62" y="218" width="132" height="24" rx="12" fill="{MUTED}"/>
<rect x="6" y="16" width="244" height="182" rx="28" fill="url(#blue)"/><rect x="34" y="150" width="188" height="22" rx="11" fill="{LIGHT}"/>"""
ARROW = f"""<path d="M128 24v124M66 92l62 62 62-62" fill="none" stroke="url(#glass)" stroke-width="42" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M30 228h196" stroke="{TEAL}" stroke-width="40" stroke-linecap="round"/>"""
PAGE = f"""<path d="M62 6h92l66 66v154a24 24 0 0 1-24 24H62a24 24 0 0 1-24-24V30A24 24 0 0 1 62 6z" fill="url(#paper)" stroke="{EDGE}" stroke-width="10"/>
<path d="M154 6v42a24 24 0 0 0 24 24h42z" fill="{EDGE}"/>"""
LINES = f'<path d="M78 116h100M78 156h100M78 196h62" stroke="{TEAL_DEEP}" stroke-width="20" stroke-linecap="round"/>'
PICTURE = f"""<rect x="6" y="22" width="244" height="212" rx="34" fill="url(#blue)"/><circle cx="182" cy="84" r="25" fill="{LIGHT}"/>
<path d="M30 206l66-86a14 14 0 0 1 22 0l38 48 16-18a14 14 0 0 1 21 0l37 46a10 10 0 0 1-8 16H38a10 10 0 0 1-8-10z" fill="{LIGHT}"/>"""
NOTE = """<path d="M104 178V76l84-20v100" fill="none" stroke="{0}" stroke-width="20" stroke-linejoin="round"/>
<circle cx="84" cy="178" r="29" fill="{0}"/><circle cx="168" cy="158" r="29" fill="{0}"/>"""
MUSIC = '<circle cx="128" cy="128" r="122" fill="url(#glass)"/>' + NOTE.format(INK)
FILM = f"""<rect x="6" y="26" width="244" height="204" rx="34" fill="url(#blue)"/><path d="M96 78v100a10 10 0 0 0 15 8l84-50a10 10 0 0 0 0-16l-84-50a10 10 0 0 0-15 8z" fill="{LIGHT}"/>
<g fill="{LIGHT}"><rect x="28" y="52" width="26" height="30" rx="7"/><rect x="28" y="113" width="26" height="30" rx="7"/><rect x="28" y="174" width="26" height="30" rx="7"/></g>"""
HOUSE = f"""<path d="M42 122v96a24 24 0 0 0 24 24h124a24 24 0 0 0 24-24v-96L128 44z" fill="url(#glass)"/>
<path d="M22 126L128 30l106 96" fill="none" stroke="{TEAL}" stroke-width="32" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M100 242v-58a28 28 0 0 1 56 0v58z" fill="{INK}"/>"""
GALLERY = f'<rect x="52" y="6" width="198" height="172" rx="30" fill="{TEAL}"/><g transform="translate(0 46) scale(0.82)"><rect x="-8" y="8" width="272" height="240" rx="46" fill="{INK}"/>{PICTURE}</g>'
CLOUD = '<path d="M72 206a58 58 0 0 1-6-116 74 74 0 0 1 140 18 50 50 0 0 1-8 98z" fill="url(#blue)"/>'
DISK = f"""<rect x="8" y="62" width="240" height="138" rx="32" fill="url(#paper)" stroke="{EDGE}" stroke-width="12"/>
<path d="M40 154h92" stroke="{EDGE}" stroke-width="18" stroke-linecap="round"/><circle cx="200" cy="154" r="19" fill="#17a398"/>"""
SYSTEM_DISK = f'<g transform="translate(0 40)">{DISK}</g><rect x="14" y="8" width="112" height="112" rx="28" fill="{INK}" stroke="{LIGHT}" stroke-width="8"/>' + mark(70, 64, 0.6)
ZIP = FOLDER + f'<path d="M128 90v132" stroke="{INK}" stroke-width="34" stroke-dasharray="17 15"/>'


def symbol(name):
    text = (HERE / f"glyphs/{name}.svg").read_text()
    return "".join(re.findall(r"<(?:path|rect|circle|line|polyline)\b[^>]*?/>", text, re.S))


def on_folder(name):
    """Ein Ordner mit einem Zeichen von Lucide."""
    return (FOLDER + f'<g transform="translate(128 154) scale(5) translate(-12 -12)" fill="none" stroke="{INK}"'
            f' stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round">{symbol(name)}</g>')


def pair(name):
    """Klein nur das Zeichen, groß der Ordner damit."""
    return (f'<g transform="translate(128 128) scale(11) translate(-12 -12)" fill="none" stroke="#35b0a6" stroke-width="2.8"'
            f' stroke-linecap="round" stroke-linejoin="round">{symbol(name)}</g>', on_folder(name))


def on_page(body, scale=0.56):
    return PAGE + f'<g transform="translate(129 158) scale({scale}) translate(-128 -128)">{body}</g>'


def gear():
    return f'<g transform="translate(128 128) scale(9.5) translate(-12 -12)" fill="none" stroke="{TEAL_DEEP}" stroke-width="2.8">{symbol("settings")}</g>'


# Nummern der Symbole in Windows. Ein Paar steht für: bis 24 Pixel, darüber.
# Klein zeigt Windows bei Desktop, Downloads und Co. nur das Motiv. So bleibt es auch hier.
DESKTOP, DOWNLOADS, DOCUMENTS, PICTURES, SOUNDS, VIDEOS = (
    (MONITOR, on_folder("monitor")), (ARROW, on_folder("download")), (PAGE + LINES, on_folder("file-text")),
    (PICTURE, on_folder("image")), (MUSIC, on_folder("music")), (FILM, on_folder("clapperboard")))
IMAGERES = (
    dict.fromkeys((3, 4, 5, 10, 123, 162, 1020, 1023), FOLDER)
    | {183: DESKTOP, 184: DOWNLOADS, 112: DOCUMENTS, 113: PICTURES, 108: SOUNDS, 189: VIDEOS}
    | {1002: PAGE + LINES, 1003: PICTURE, 1004: MUSIC, 1005: FILM}
    | {181: pair("users"), 178: pair("users"), 115: pair("star"), 185: pair("link"), 186: pair("gamepad-2"),
       18: pair("search"), 1025: pair("search"), 117: pair("history"), 1040: (CLOUD, on_folder("cloud")), 1043: CLOUD, 174: ZIP}
    | dict.fromkeys((30, 32, 33, 35), DISK) | {36: SYSTEM_DISK, 109: ICONS["this-pc"], 54: ICONS["recycle-full"], 55: ICONS["recycle-empty"]}
    | {2: PAGE} | dict.fromkeys((19, 90, 102), PAGE + LINES) | dict.fromkeys((67, 68, 69), on_page(gear()))
    | dict.fromkeys((70, 71, 72, 83, 122, 132), PICTURE) | {131: on_page(MUSIC), 133: on_page(FILM), 134: on_page(FILM)})
SHELL32 = {1: PAGE, 4: FOLDER, 5: FOLDER, 9: DISK, 51380: HOUSE, 51586: GALLERY, 16823: PICTURE, 16824: on_page(MUSIC), 16825: on_page(FILM)}


def build_library(name, bodies):
    """Baut eine Datei ohne Programmcode, nur mit Icons unter den Nummern von Windows."""
    with tempfile.TemporaryDirectory() as work:
        lines = []
        for number, body in bodies.items():
            small, large = body if isinstance(body, tuple) else (body, body)
            images = [render(svg(DEFS + (small if n <= 24 else large), 256), n) for n in SHELL_SIZES]
            (Path(work) / f"{number}.ico").write_bytes(container(images, packed=True))
            lines.append(f'{number} ICON "{number}.ico"')
        (Path(work) / "icons.rc").write_text("\n".join(lines))
        subprocess.run(["llvm-rc", "/fo", "icons.res", "icons.rc"], cwd=work, check=True)
        subprocess.run(["lld-link", "/dll", "/noentry", "/machine:x64", "/Brepro", "/out:icons.dll", "icons.res"], cwd=work, check=True)
        shutil.copyfile(Path(work) / "icons.dll", ASSETS / f"icons/{name}.dll")


# --- Mauszeiger, 32er Raster --------------------------------------------------

CURSOR_SIZES = (32, 48, 64, 96, 128)
ANIMATED_SIZES = (32, 48, 64)


def line(path, width=2.0):
    """Dunkle Linie mit heller Kante: auf jedem Untergrund sichtbar."""
    common = f'd="{path}" fill="none" stroke-linecap="round" stroke-linejoin="round"'
    return f'<path {common} stroke="{LIGHT}" stroke-width="{width + 2.4}"/><path {common} stroke="{INK}" stroke-width="{width}"/>'


ARROW = f'<path d="M4 3.4V23.6L9.9 18.2L18.4 17.6Z" fill="{INK}" stroke="{LIGHT}" stroke-width="1.9" stroke-linejoin="round"/>'
RESIZE = "M16 5V27M11.5 9.5L16 5L20.5 9.5M11.5 22.5L16 27L20.5 22.5"
HAND_PARTS = [
    "M12.4 5.2V19", "M16.2 13.4V19", "M19.8 14.2V19", "M23.2 15.4V20", "M7.6 17.2L11.6 21.6",
]


def turned(body, angle):
    return f'<g transform="rotate({angle} 16 16)">{body}</g>'


def hand():
    palm = "M10.4 18H25V21.5A6.6 6.6 0 0 1 18.4 28H17A7 7 0 0 1 11.4 25L8.6 21Z"
    out = ""
    for colour, extra in ((LIGHT, 1.9), (INK, 0)):
        out += "".join(f'<path d="{p}" stroke="{colour}" stroke-width="{3.2 + extra}" stroke-linecap="round" fill="none"/>' for p in HAND_PARTS)
        out += f'<path d="{palm}" fill="{colour}" stroke="{colour}" stroke-width="{extra}" stroke-linejoin="round"/>'
    return out + f'<path d="M14.3 15.5V19M18 16V19M21.5 16.8V19" stroke="{MUTED}" stroke-width="0.7" stroke-linecap="round"/>'


def ring(cx, cy, radius, width, phase):
    """Drehender Bogen in der Akzentfarbe, denn er zeigt Aktivität."""
    length = 2 * math.pi * radius
    return f"""<circle cx="{cx}" cy="{cy}" r="{radius}" fill="none" stroke="{LIGHT}" stroke-width="{width + 1.8}"/>
<circle cx="{cx}" cy="{cy}" r="{radius}" fill="none" stroke="{INK}" stroke-width="{width}"/>
<circle cx="{cx}" cy="{cy}" r="{radius}" fill="none" stroke="{TEAL}" stroke-width="{width * 0.8}" stroke-linecap="round"
 stroke-dasharray="{length * 0.3} {length}" transform="rotate({phase} {cx} {cy})"/>"""


def badge(inner):
    return f'<circle cx="23" cy="23" r="7" fill="{INK}" stroke="{LIGHT}" stroke-width="1.6"/>{inner}'


CURSORS = {
    "arrow": (ARROW, (4, 3)),
    "help": (ARROW + badge(f'<path d="M20.9 21.4A2.2 2.2 0 1 1 23.2 23.6V24.3" fill="none" stroke="{TEAL}" stroke-width="1.7" stroke-linecap="round"/><circle cx="23.2" cy="26.9" r="1.05" fill="{TEAL}"/>'), (4, 3)),
    "pin": (ARROW + badge(f'<path d="M23 27.6C20.6 24.8 20 23.6 20 22.2A3 3 0 0 1 26 22.2C26 23.6 25.4 24.8 23 27.6Z" fill="{TEAL}"/>'), (4, 3)),
    "person": (ARROW + badge(f'<g fill="{TEAL}"><circle cx="23" cy="21" r="2"/><path d="M19.4 26.6A3.6 3.2 0 0 1 26.6 26.6Z"/></g>'), (4, 3)),
    "crosshair": (line("M16 4V28M4 16H28", 1.4), (16, 16)),
    "ibeam": (line("M12 5.5C14.5 5.5 16 6.5 16 8.5C16 6.5 17.5 5.5 20 5.5M16 8.5V23.5M12 26.5C14.5 26.5 16 25.5 16 23.5C16 25.5 17.5 26.5 20 26.5", 1.5), (16, 16)),
    "pen": (f'<path d="M4 4L6.4 12.2L20.6 26.4A3.4 3.4 0 0 0 26.4 20.6L12.2 6.4Z" fill="{INK}" stroke="{LIGHT}" stroke-width="1.9" stroke-linejoin="round"/><path d="M17.8 23.6L23.6 17.8" stroke="{TEAL}" stroke-width="2"/>', (4, 4)),
    "no": (f'<circle cx="16" cy="16" r="10" fill="none" stroke="{LIGHT}" stroke-width="5.4"/><path d="M9 9L23 23" stroke="{LIGHT}" stroke-width="5.4"/>'
           f'<circle cx="16" cy="16" r="10" fill="none" stroke="{DANGER}" stroke-width="3"/><path d="M9 9L23 23" stroke="{DANGER}" stroke-width="3"/>', (16, 16)),
    "size-ns": (line(RESIZE), (16, 16)),
    "size-we": (turned(line(RESIZE), 90), (16, 16)),
    "size-nwse": (turned(line(RESIZE), -45), (16, 16)),
    "size-nesw": (turned(line(RESIZE), 45), (16, 16)),
    "size-all": (line("M16 4V28M4 16H28M12.8 7.2L16 4L19.2 7.2M12.8 24.8L16 28L19.2 24.8M7.2 12.8L4 16L7.2 19.2M24.8 12.8L28 16L24.8 19.2", 1.8), (16, 16)),
    "up": (line("M16 4V27M10 10L16 4L22 10", 2.2), (16, 4)),
    "hand": (hand(), (12.4, 4)),
}
FRAMES = 18
ANIMATED = {
    "working": (lambda phase: ARROW + ring(23, 23, 5.4, 2.6, phase), (4, 3)),
    "busy": (lambda phase: ring(16, 16, 9.5, 4, phase), (16, 16)),
}


def build_lockscreen(mode):
    """Das Hintergrundbild mit dem Schriftzug aus dem Repository unten links."""
    picture = Image.open(ORIGINALS / f"wallpapers/nexus-{mode}.png").convert("RGB")
    logo = cairosvg.svg2png(url=str(ORIGINALS / f"logos/nexus-wordmark-{mode}.svg"), output_width=460)
    logo = Image.open(io.BytesIO(logo)).convert("RGBA")
    picture.paste(logo, (300, 1660), logo)
    picture.save(ASSETS / f"wallpapers/nexus-lockscreen-{mode}.png")


def main():
    for mode in ("dark", "light"):
        shutil.copyfile(ORIGINALS / f"wallpapers/nexus-{mode}.png", ASSETS / f"wallpapers/nexus-{mode}.png")
        build_lockscreen(mode)

    for name, body in ICONS.items():
        source = svg(DEFS + body, 256)
        (HERE / "icons").mkdir(exist_ok=True)
        (HERE / f"icons/{name}.svg").write_text(source + "\n")
        (ASSETS / f"icons/{name}.ico").write_bytes(container([render(source, n) for n in ICON_SIZES]))
    logo = (ORIGINALS / "logos/nexus-logo.svg").read_text()
    (ASSETS / "icons/nexus.ico").write_bytes(container([render(logo, n) for n in ICON_SIZES]))
    build_apps()
    build_library("nexus-symbole", IMAGERES)
    build_library("nexus-shell", SHELL32)
    for name, body in {"zip": ZIP, "document": PAGE, "drive": DISK}.items():
        (ASSETS / f"icons/{name}.ico").write_bytes(container([render(svg(DEFS + body, 256), n) for n in SHELL_SIZES], packed=True))
    render(logo, 96).save(ASSETS / "start/nexus-start.png")

    for name, (body, spot) in CURSORS.items():
        source, hotspot = svg(body, 32), (spot[0] / 32, spot[1] / 32)
        (ASSETS / f"cursors/nexus-{name}.cur").write_bytes(container([render(source, n) for n in CURSOR_SIZES], hotspot))
    for name, (draw, spot) in ANIMATED.items():
        hotspot = (spot[0] / 32, spot[1] / 32)
        frames = [container([render(svg(draw(360 * i / FRAMES), 32), n) for n in ANIMATED_SIZES], hotspot) for i in range(FRAMES)]
        (ASSETS / f"cursors/nexus-{name}.ani").write_bytes(animation(frames, 3))


if __name__ == "__main__":
    main()
