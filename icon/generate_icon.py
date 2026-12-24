"""Cooldown Bazaar icon: a market stall selling time. Same look as Uplink and Pecking Order.
`logo` has the ring and all the detail (store page); `game` is the simple one for the addon list.
Run: python generate_icon.py  (writes the SVGs beside it, then renders logo.png and the addon's Icon.tga
with Edge or Chrome; pass its path as the first argument if it isn't found)"""
import os, shutil, struct, subprocess, sys, tempfile, zlib
OUT = os.path.dirname(os.path.abspath(__file__))
L, D = "#F4B942", "#A9651D"

def fill(d, colour): return f'<path d="{d}" fill="{colour}"/>'
def box(x, y, w, h, colour, r=0): return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{colour}"/>'
def split(x, y, w, h): return box(x, y, w / 2, h, L) + box(x + w / 2, y, w / 2, h, D)

def awning(x, y, w, h, n):
    """n stripes, each ending in a half circle below y + h."""
    s = w / n
    return "".join(fill(f"M{x+i*s:g} {y}H{x+(i+1)*s:g}V{y+h}a{s/2:g} {s/2:g} 0 0 1 {-s:g} 0Z", (L, D)[i % 2]) for i in range(n))

def glass(x, top, bottom, w, neck):
    """Solid hourglass without caps, w and neck are half widths."""
    m, a = (top + bottom) / 2, (bottom - top) * .3
    right = f"H{x+w}C{x+w} {top+a:g} {x+neck} {m-12:g} {x+neck} {m:g}C{x+neck} {m+12:g} {x+w} {bottom-a:g} {x+w} {bottom}"
    left = f"H{x-w}C{x-w} {bottom-a:g} {x-neck} {m+12:g} {x-neck} {m:g}C{x-neck} {m-12:g} {x-w} {top+a:g} {x-w} {top}Z"
    return fill(f"M{x-w} {top}{right}{left}", L) + fill(f"M{x} {top}{right}H{x}Z", D)

def fine_glass(x, y, s):
    """Hourglass with caps, an outlined lower bulb and a heap of sand."""
    side = "C{0}27 16 {0}14 10 {0}7 3"
    return (f'<g transform="translate({x} {y}) scale({s})">' + box(-36, -50, 72, 11, L) + box(-36, 39, 72, 11, D)
            + fill("M-29 -32H29C29 -14 12 -8 5 0H-5C-12 -8 -29 -14 -29 -32Z", L) + fill("M0 -32H29C29 -14 12 -8 5 0H0Z", D)
            + f'<path d="M-27 34{side.format("-")}" fill="none" stroke="{L}" stroke-width="6"/>'
            + f'<path d="M27 34{side.format("")}" fill="none" stroke="{D}" stroke-width="6"/>'
            + fill("M-17 33C-15 22 -6 20 0 13C6 20 15 22 17 33Z", L) + "</g>")

LOGO = (awning(44, 40, 168, 38, 5) + box(52, 104, 11, 100, L) + box(193, 104, 11, 100, D) + split(44, 204, 168, 13)
        + fine_glass(110, 152, .88) + box(148, 189, 36, 10, D, 5) + box(148, 175, 36, 10, L, 5) + box(151, 161, 36, 10, D, 5))
GAME = awning(30, 30, 196, 22, 3) + glass(128, 98, 196, 58, 12) + split(30, 210, 196, 20)
# Not used: the game icon with coins, a little busier.
GAME_COINS = awning(30, 30, 196, 22, 3) + glass(88, 98, 196, 46, 10) + box(152, 170, 72, 26, L, 13) + box(152, 134, 72, 26, D, 13) + split(30, 210, 196, 20)

def svg(inner, centre, scale, ring):
    r, k = 111, 111 * .70711
    circle = (f'<path d="M{128-k:.1f} {128+k:.1f}A{r} {r} 0 0 1 {128+k:.1f} {128-k:.1f}" fill="none" stroke="{L}" stroke-width="7"/>'
              f'<path d="M{128+k:.1f} {128-k:.1f}A{r} {r} 0 0 1 {128-k:.1f} {128+k:.1f}" fill="none" stroke="{D}" stroke-width="7"/>') if ring else ""
    return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256">'
            '<radialGradient id="navy" cx=".4" cy=".35" r=".8"><stop offset="0" stop-color="#1B3050"/><stop offset="1" stop-color="#0A1422"/></radialGradient>'
            f'<rect width="256" height="256" fill="url(#navy)"/>{circle}'
            f'<g transform="translate(128 128) scale({scale}) translate({-centre[0]} {-centre[1]})">{inner}</g></svg>')

IMAGES = {"logo": svg(LOGO, (127, 121), .78, True), "game": svg(GAME, (128, 128), 1.08, False), "game-coins": svg(GAME_COINS, (128, 128), 1.08, False)}

def browser():
    found = sys.argv[1:2] + [shutil.which(n) for n in ("msedge", "chrome", "chromium")] + [
        r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe", r"C:\Program Files\Google\Chrome\Application\chrome.exe"]
    return next(p for p in found if p and os.path.exists(p))

def render(image, size, png):
    """Screenshots the SVG at size x size."""
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:
        page = os.path.join(tmp, "p.html")
        with open(page, "w") as f:
            f.write(f"<!doctype html><style>*{{margin:0}}svg{{display:block;width:{size}px;height:{size}px}}</style>{image}")
        # The window is larger than the image: browsers have a minimum window size.
        shot = os.path.join(tmp, "s.png")
        subprocess.run([browser(), "--headless", "--disable-gpu", f"--user-data-dir={tmp}/profile", "--hide-scrollbars",
                        f"--window-size={max(size, 600)},{max(size, 600)}", f"--screenshot={shot}", "file:///" + page.replace("\\", "/")],
                       check=True, capture_output=True, timeout=60)
        rows = [row[:size * 3] for row in read_png(shot)[:size]]
    if png:
        raw = zlib.compress(b"".join(b"\0" + r for r in rows), 9)
        def chunk(kind, data): return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
        with open(png, "wb") as f:
            f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 2, 0, 0, 0)) + chunk(b"IDAT", raw) + chunk(b"IEND", b""))
    return rows

def read_png(path):
    """Rows of RGB bytes from an 8-bit RGB(A) PNG."""
    data, at, idat = open(path, "rb").read(), 8, b""
    while at < len(data):
        n, kind = struct.unpack(">I4s", data[at:at + 8])
        body = data[at + 8:at + 8 + n]
        if kind == b"IHDR": w, h, _, colour = struct.unpack(">IIBB", body[:10])
        if kind == b"IDAT": idat += body
        at += n + 12
    bpp = {2: 3, 6: 4}[colour]
    raw, prev, rows = zlib.decompress(idat), bytearray(w * bpp), []
    for y in range(h):
        start = y * (w * bpp + 1)
        how, line = raw[start], bytearray(raw[start + 1:start + 1 + w * bpp])
        for i in range(len(line)):
            a, b, c = (line[i - bpp] if i >= bpp else 0), prev[i], (prev[i - bpp] if i >= bpp else 0)
            p = a + b - c
            paeth = min((abs(p - a), 0, a), (abs(p - b), 1, b), (abs(p - c), 2, c))[2]
            line[i] = (line[i] + (0, a, b, (a + b) // 2, paeth)[how]) & 255
        prev = line
        rows.append(bytes(v for i, v in enumerate(line) if i % bpp < 3))
    return rows

def write_tga(rows, path):
    """Uncompressed 32-bit TGA, bottom row first, what the game reads."""
    size = len(rows)
    with open(path, "wb") as f:
        f.write(struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, size, size, 32, 8))
        for row in reversed(rows):
            for x in range(0, size * 3, 3): f.write(bytes((row[x + 2], row[x + 1], row[x], 255)))

if __name__ == "__main__":
    for name in ("logo", "game"):
        with open(f"{OUT}/{name}.svg", "w", newline="\n") as f: f.write(IMAGES[name] + "\n")
    render(IMAGES["logo"], 1024, f"{OUT}/logo.png")
    write_tga(render(IMAGES["game"], 64, None), f"{OUT}/../addon/CooldownBazaar/Icon.tga")
