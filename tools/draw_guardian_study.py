#!/usr/bin/env python3
"""Render and pixel-clean an original dark-fantasy guardian."""

from pathlib import Path
import math
import struct
import zlib

OUT = Path(__file__).resolve().parents[1] / "assets" / "guardian_study"
CLEAR = (0, 0, 0, 0)
STEEL = ["#14171a", "#1b2223", "#25302d", "#314039", "#405246", "#536854", "#6e8167", "#8e9c7e", "#b0ba9b", "#d0d1b1", "#e8dfc0"]
DARK_STEEL = ["#11151a", "#192027", "#232d31", "#304043", "#405454", "#58706a", "#7b8e7f", "#a2b09a"]
CLOTH = ["#160f18", "#24111e", "#371526", "#4d1d30", "#67263b", "#833348", "#a34656", "#bf6066", "#d8887b"]
GOLD = ["#2a211e", "#403126", "#614b31", "#866b3e", "#aa8e50", "#c8ac68", "#e2cd8b"]
LEATHER = ["#1a1519", "#2b1e22", "#493027", "#694733", "#8e6443", "#b38a5f"]
BLADE = ["#1a2023", "#293638", "#3c4d4b", "#586c62", "#7f9280", "#a8b89c", "#d0d7ba", "#eee6c7"]
BAYER = ((0, 8, 2, 10), (12, 4, 14, 6), (3, 11, 1, 9), (15, 7, 13, 5))


def rgba(value):
    if isinstance(value, tuple):
        return value
    value = value.lstrip("#")
    return tuple(int(value[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def inside(x, y, points):
    result = False
    for a, b in zip(points, points[1:] + points[:1]):
        if (a[1] > y) != (b[1] > y) and x < (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1]) + a[0]:
            result = not result
    return result


def segment_distance(x, y, a, b):
    dx, dy = b[0] - a[0], b[1] - a[1]
    length2 = dx * dx + dy * dy
    t = 0 if not length2 else max(0, min(1, ((x - a[0]) * dx + (y - a[1]) * dy) / length2))
    px, py = a[0] + t * dx, a[1] + t * dy
    return math.hypot(x - px, y - py), t, px, py


class Canvas:
    def __init__(self, width=160, height=160, background=CLEAR):
        self.width = width
        self.height = height
        self.pixels = bytearray(rgba(background) * width * height)

    def set(self, x, y, value):
        if 0 <= x < self.width and 0 <= y < self.height:
            i = (y * self.width + x) * 4
            self.pixels[i:i + 4] = bytes(rgba(value))

    def ramp(self, palette, value, x, y):
        position = max(0, min(0.9999, value)) * (len(palette) - 1)
        index = int(position)
        fraction = position - index
        if fraction > (BAYER[y % 4][x % 4] + 0.5) / 16:
            index = min(len(palette) - 1, index + 1)
        self.set(x, y, palette[index])

    def rect(self, x0, y0, x1, y1, value):
        for y in range(max(0, y0), min(self.height - 1, y1) + 1):
            for x in range(max(0, x0), min(self.width - 1, x1) + 1):
                self.set(x, y, value)

    def line(self, points, value, width=1):
        for a, b in zip(points, points[1:]):
            x0, y0 = a
            x1, y1 = b
            dx, sx = abs(x1 - x0), 1 if x0 < x1 else -1
            dy, sy = -abs(y1 - y0), 1 if y0 < y1 else -1
            error = dx + dy
            while True:
                radius = width // 2
                self.rect(x0 - radius, y0 - radius, x0 + radius, y0 + radius, value)
                if x0 == x1 and y0 == y1:
                    break
                e2 = error * 2
                if e2 >= dy:
                    error += dy
                    x0 += sx
                if e2 <= dx:
                    error += dx
                    y0 += sy

    def ellipse(self, cx, cy, rx, ry, palette, light=0.0):
        for y in range(int(cy - ry - 1), int(cy + ry + 2)):
            for x in range(int(cx - rx - 1), int(cx + rx + 2)):
                nx, ny = (x - cx) / rx, (y - cy) / ry
                q = nx * nx + ny * ny
                if q > 1:
                    continue
                if q > 0.86:
                    self.set(x, y, palette[0])
                    continue
                nz = math.sqrt(max(0, 1 - q))
                shade = 0.38 - nx * 0.25 - ny * 0.23 + nz * 0.28 + light
                self.ramp(palette, shade, x, y)

    def capsule(self, a, b, radius, palette, light=0.0):
        min_x = math.floor(min(a[0], b[0]) - radius - 1)
        max_x = math.ceil(max(a[0], b[0]) + radius + 1)
        min_y = math.floor(min(a[1], b[1]) - radius - 1)
        max_y = math.ceil(max(a[1], b[1]) + radius + 1)
        for y in range(min_y, max_y + 1):
            for x in range(min_x, max_x + 1):
                distance, _, px, py = segment_distance(x, y, a, b)
                if distance > radius:
                    continue
                if distance > radius - 1.2:
                    self.set(x, y, palette[0])
                    continue
                nx, ny = (x - px) / radius, (y - py) / radius
                nz = math.sqrt(max(0, 1 - nx * nx - ny * ny))
                self.ramp(palette, 0.4 - nx * 0.23 - ny * 0.22 + nz * 0.25 + light, x, y)

    def poly(self, points, palette, base=0.5, fold=0.0, phase=0.0, outline=True):
        min_x = max(0, math.floor(min(p[0] for p in points)))
        max_x = min(self.width - 1, math.ceil(max(p[0] for p in points)))
        min_y = max(0, math.floor(min(p[1] for p in points)))
        max_y = min(self.height - 1, math.ceil(max(p[1] for p in points)))
        cx = (min_x + max_x) / 2
        cy = (min_y + max_y) / 2
        rx = max(1, (max_x - min_x) / 2)
        ry = max(1, (max_y - min_y) / 2)
        for y in range(min_y, max_y + 1):
            for x in range(min_x, max_x + 1):
                if not inside(x, y, points):
                    continue
                edge = min(segment_distance(x, y, a, b)[0] for a, b in zip(points, points[1:] + points[:1]))
                if outline and edge < 0.8:
                    self.set(x, y, palette[0])
                    continue
                shade = base + (cx - x) / rx * 0.14 + (cy - y) / ry * 0.17
                if fold:
                    shade += math.sin(x * 0.55 + y * 0.12 + phase) * fold
                self.ramp(palette, shade, x, y)

    def blit(self, source, x, y, scale=1, target_size=None, silhouette=False):
        width = target_size or source.width * scale
        height = target_size or source.height * scale
        for dy in range(height):
            sy = dy * source.height // height
            for dx in range(width):
                sx = dx * source.width // width
                i = (sy * source.width + sx) * 4
                pixel = tuple(source.pixels[i:i + 4])
                if pixel[3]:
                    self.set(x + dx, y + dy, "#17171b" if silhouette else pixel)

    def save(self, path):
        path.parent.mkdir(parents=True, exist_ok=True)
        raw = b"".join(b"\0" + bytes(self.pixels[y * self.width * 4:(y + 1) * self.width * 4]) for y in range(self.height))
        def chunk(kind, data):
            return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xffffffff)
        header = struct.pack(">IIBBBBB", self.width, self.height, 8, 6, 0, 0, 0)
        path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


FONT = {
    "A":["010","101","111","101","101"],"B":["110","101","110","101","110"],"C":["011","100","100","100","011"],
    "D":["110","101","101","101","110"],"E":["111","100","110","100","111"],"F":["111","100","110","100","100"],
    "G":["011","100","101","101","011"],"H":["101","101","111","101","101"],"I":["111","010","010","010","111"],
    "J":["001","001","001","101","010"],"K":["101","101","110","101","101"],"L":["100","100","100","100","111"],
    "M":["101","111","111","101","101"],"N":["101","111","111","111","101"],"O":["010","101","101","101","010"],
    "P":["110","101","110","100","100"],"Q":["010","101","101","111","011"],"R":["110","101","110","101","101"],
    "S":["011","100","010","001","110"],"T":["111","010","010","010","010"],"U":["101","101","101","101","111"],
    "V":["101","101","101","101","010"],"W":["101","101","111","111","101"],"X":["101","101","010","101","101"],
    "Y":["101","101","010","010","010"],"Z":["111","001","010","100","111"]," ":["000","000","000","000","000"],
}


def text(c, value, x, y, fill, scale=2):
    for char in value:
        for row, line in enumerate(FONT.get(char, FONT[" "])):
            for col, bit in enumerate(line):
                if bit == "1":
                    c.rect(x + col * scale, y + row * scale, x + (col + 1) * scale - 1, y + (row + 1) * scale - 1, fill)
        x += 4 * scale


def lean(source, amount):
    result = Canvas(source.width, source.height)
    for y in range(source.height):
        shift = round((source.height - y) * amount)
        for x in range(source.width):
            i = (y * source.width + x) * 4
            if source.pixels[i + 3]:
                target = x + shift
                if target < result.width:
                    j = (y * result.width + target) * 4
                    result.pixels[j:j + 4] = source.pixels[i:i + 4]
    return result


def guardian():
    c = Canvas()

    # Long rear sword and its subdued metallic reflection.
    c.poly([(54, 78), (13, 43), (6, 34), (12, 36), (60, 72)], DARK_STEEL, 0.54)
    c.poly([(50, 73), (14, 42), (10, 37), (16, 42), (56, 71)], BLADE, 0.66, outline=False)
    c.line([(14, 39), (51, 70)], BLADE[7])
    c.line([(18, 47), (43, 68)], BLADE[3])
    c.line([(27, 46), (30, 48)], BLADE[6])
    c.line([(38, 58), (41, 60)], BLADE[6])

    # Cape: broad cloth masses with directional folds and a torn hem.
    c.poly([(61, 49), (47, 52), (39, 69), (34, 88), (26, 111), (24, 133), (33, 140), (42, 134), (49, 144), (57, 136), (64, 141), (70, 119), (72, 82)], CLOTH, 0.42, 0.16, 1.2)
    c.poly([(52, 56), (44, 70), (40, 91), (32, 119), (34, 133), (40, 128), (46, 135), (50, 117), (55, 85), (63, 60)], CLOTH, 0.58, 0.1, 2.0, outline=False)
    c.line([(46, 65), (41, 86), (37, 107), (34, 125)], CLOTH[7])
    c.line([(55, 64), (50, 88), (51, 109), (46, 129)], CLOTH[5], 2)
    c.line([(62, 71), (59, 99), (62, 121), (58, 134)], CLOTH[6])
    c.line([(29, 132), (34, 136), (40, 131)], CLOTH[4])
    for x, y in [(38, 88), (36, 96), (33, 107), (49, 94), (47, 102), (55, 117), (40, 124), (57, 129), (30, 126)]:
        c.set(x, y, CLOTH[6])
        c.set(x + 1, y + 1, CLOTH[3])

    # Wide planted legs, modelled as separate armour volumes.
    c.capsule((68, 94), (55, 119), 10, DARK_STEEL, -0.03)
    c.capsule((55, 119), (45, 145), 8, DARK_STEEL, -0.04)
    c.ellipse(55, 120, 8, 5, STEEL, -0.1)
    c.line([(49, 119), (55, 117), (61, 119)], STEEL[7])
    c.poly([(37, 142), (46, 140), (55, 146), (56, 151), (48, 155), (31, 154), (28, 150)], DARK_STEEL, 0.46)
    c.line([(34, 148), (46, 145), (52, 148)], STEEL[6], 2)
    c.line([(34, 153), (49, 153)], STEEL[1])

    c.capsule((83, 94), (98, 119), 11, STEEL, 0.0)
    c.capsule((98, 119), (111, 145), 8, DARK_STEEL, 0.04)
    c.ellipse(98, 120, 9, 5, STEEL, 0.02)
    c.line([(92, 119), (98, 117), (104, 119)], STEEL[8])
    c.line([(94, 123), (101, 124)], STEEL[3])
    c.poly([(105, 141), (114, 140), (124, 146), (131, 150), (128, 154), (113, 155), (104, 151)], DARK_STEEL, 0.5)
    c.line([(110, 146), (117, 145), (126, 150)], STEEL[6], 2)
    c.line([(114, 154), (128, 153)], STEEL[1])

    # Tattered waist layers and leather suspension.
    c.poly([(60, 86), (81, 82), (99, 89), (100, 105), (91, 114), (83, 108), (76, 118), (67, 110), (56, 114), (52, 99)], CLOTH, 0.45, 0.11, 0.4)
    c.poly([(66, 90), (75, 88), (75, 108), (69, 112), (63, 106)], CLOTH, 0.62, 0.06, 1.0, outline=False)
    c.poly([(82, 88), (91, 90), (94, 104), (88, 108), (83, 103)], CLOTH, 0.52, 0.06, 2.2, outline=False)
    c.line([(68, 92), (68, 104)], CLOTH[7])
    c.line([(86, 92), (89, 101)], CLOTH[6])
    c.poly([(57, 83), (79, 79), (99, 84), (100, 91), (77, 91), (57, 89)], LEATHER, 0.47)
    c.line([(62, 84), (78, 82), (94, 85)], LEATHER[4])
    c.ellipse(79, 86, 5, 5, GOLD, 0.12)
    c.rect(78, 84, 80, 87, GOLD[6])
    c.line([(79, 91), (77, 105), (80, 116)], CLOTH[6], 2)
    c.line([(82, 91), (85, 104), (84, 111)], CLOTH[3], 2)

    # Breastplate and articulated lower plates.
    c.poly([(60, 56), (77, 50), (94, 55), (103, 69), (100, 86), (91, 100), (73, 102), (58, 91), (53, 72)], DARK_STEEL, 0.45)
    c.poly([(66, 57), (78, 53), (90, 57), (96, 69), (94, 82), (86, 93), (75, 96), (64, 87), (60, 72)], STEEL, 0.57, outline=False)
    c.poly([(76, 55), (85, 56), (91, 64), (90, 77), (84, 88), (77, 91), (73, 81), (73, 66)], STEEL, 0.73, outline=False)
    c.line([(69, 57), (65, 68), (67, 81), (74, 91)], STEEL[8], 2)
    c.line([(76, 55), (76, 68), (79, 79), (77, 88)], STEEL[9])
    c.line([(92, 61), (96, 69), (94, 78)], STEEL[3], 2)
    c.line([(61, 81), (68, 84)], STEEL[2])
    c.line([(64, 88), (74, 93)], STEEL[3])
    c.line([(75, 97), (88, 94)], STEEL[7])
    c.line([(70, 100), (88, 98)], STEEL[2], 2)
    c.ellipse(65, 63, 2, 2, GOLD, 0.2)
    c.line([(85, 61), (88, 63)], STEEL[10])
    c.line([(67, 73), (69, 75)], STEEL[4])
    c.line([(87, 83), (90, 80)], STEEL[9])
    c.line([(71, 65), (73, 63)], STEEL[5])
    c.line([(82, 72), (84, 70)], STEEL[10])

    # Rear arm, elbow cop and sword fist.
    c.capsule((59, 64), (49, 78), 6, DARK_STEEL, -0.02)
    c.poly([(44, 59), (52, 53), (63, 52), (71, 58), (68, 64), (57, 67), (47, 64)], STEEL, 0.5)
    c.poly([(47, 58), (55, 55), (64, 55), (68, 58), (57, 60)], STEEL, 0.72, outline=False)
    c.line([(47, 58), (55, 54), (64, 55)], STEEL[8], 2)
    c.line([(47, 64), (57, 66), (66, 63)], STEEL[3])
    c.ellipse(49, 78, 8, 7, DARK_STEEL, 0.0)
    c.capsule((48, 79), (51, 86), 6, LEATHER, 0.02)
    c.line([(47, 77), (56, 83)], GOLD[2], 3)
    c.line([(46, 75), (57, 82)], GOLD[5])
    c.ellipse(51, 83, 6, 5, LEATHER, 0.08)
    c.line([(49, 81), (54, 83)], LEATHER[5])

    # Flat-topped greathelm with a cross visor and separate faceplate.
    c.poly([(68, 45), (68, 22), (72, 12), (78, 7), (88, 7), (95, 13), (98, 24), (98, 46), (92, 57), (77, 58)], DARK_STEEL, 0.5)
    c.poly([(73, 42), (73, 22), (77, 13), (83, 10), (88, 11), (91, 18), (92, 39), (86, 46), (78, 47)], STEEL, 0.66, outline=False)
    c.poly([(82, 10), (87, 10), (89, 20), (89, 37), (85, 43), (82, 34)], STEEL, 0.82, outline=False)
    c.line([(74, 15), (80, 10), (88, 10), (94, 16)], STEEL[8], 2)
    c.line([(73, 22), (73, 35)], STEEL[7])
    c.line([(83, 12), (83, 32)], STEEL[10])
    c.line([(94, 23), (95, 35)], STEEL[4])
    c.line([(69, 35), (80, 37), (91, 35), (98, 37)], DARK_STEEL[2], 2)
    c.poly([(70, 40), (80, 38), (94, 39), (100, 46), (96, 56), (86, 62), (75, 59), (70, 52)], DARK_STEEL, 0.38)
    c.poly([(79, 45), (87, 42), (95, 44), (95, 51), (89, 57), (82, 56)], STEEL, 0.48, outline=False)
    c.poly([(69, 38), (81, 40), (95, 38), (99, 41), (94, 45), (81, 46), (70, 44)], DARK_STEEL, 0.08, outline=False)
    c.line([(83, 18), (83, 51)], DARK_STEEL[0], 2)
    c.line([(77, 41), (81, 42)], CLOTH[6])
    c.set(81, 42, STEEL[10])
    c.line([(89, 47), (92, 50), (89, 54)], STEEL[8])
    c.line([(75, 51), (79, 54)], DARK_STEEL[1])
    c.line([(87, 58), (92, 56)], DARK_STEEL[0])
    c.set(96, 45, STEEL[9])
    c.set(73, 26, STEEL[8])

    # Gorget and the forward shoulder/arm assembly.
    c.poly([(66, 57), (78, 53), (93, 55), (99, 62), (90, 68), (73, 66)], DARK_STEEL, 0.45)
    c.line([(72, 57), (82, 56), (92, 59)], STEEL[8])
    c.poly([(86, 59), (96, 52), (108, 55), (116, 63), (111, 69), (99, 72), (88, 67)], STEEL, 0.5)
    c.poly([(91, 58), (98, 55), (107, 57), (112, 62), (101, 63), (92, 62)], STEEL, 0.74, outline=False)
    c.line([(89, 58), (97, 54), (107, 56), (113, 61)], STEEL[9], 2)
    c.line([(89, 66), (99, 69), (109, 66)], STEEL[4])
    c.line([(94, 55), (92, 60)], STEEL[10])
    c.capsule((102, 70), (115, 82), 7, DARK_STEEL, 0.0)
    c.ellipse(114, 82, 9, 8, STEEL, 0.0)
    c.capsule((115, 83), (124, 88), 7, LEATHER, 0.04)
    c.line([(113, 78), (120, 82)], STEEL[7])
    c.line([(118, 84), (123, 87)], LEATHER[5])

    # Convex shield with a restrained sun-wheel engraving and chipped rim.
    c.poly([(115, 59), (133, 61), (147, 72), (151, 91), (147, 109), (137, 124), (124, 133), (111, 125), (103, 111), (101, 88), (105, 69)], DARK_STEEL, 0.42)
    c.poly([(117, 64), (132, 65), (143, 74), (146, 91), (142, 106), (134, 118), (124, 126), (114, 120), (108, 108), (106, 88), (109, 72)], STEEL, 0.53, outline=False)
    c.poly([(119, 69), (131, 69), (139, 77), (141, 91), (138, 103), (131, 113), (124, 119), (117, 114), (112, 104), (111, 88), (113, 76)], DARK_STEEL, 0.42, outline=False)
    c.line([(109, 70), (117, 64), (132, 65), (142, 74)], STEEL[9], 2)
    c.line([(106, 82), (108, 104), (115, 119), (124, 126)], STEEL[6], 2)
    c.line([(146, 82), (146, 94), (141, 108)], DARK_STEEL[1], 2)
    c.ellipse(125, 91, 11, 14, GOLD, -0.1)
    c.ellipse(125, 91, 7, 10, DARK_STEEL, 0.1)
    c.line([(125, 73), (125, 81)], GOLD[4], 2)
    c.line([(125, 102), (125, 111)], GOLD[3], 2)
    c.line([(112, 91), (118, 91)], GOLD[3], 2)
    c.line([(132, 91), (139, 91)], GOLD[4], 2)
    c.line([(116, 80), (120, 84)], GOLD[4])
    c.line([(132, 99), (136, 103)], GOLD[3])
    c.ellipse(125, 91, 3, 4, GOLD, 0.22)
    c.line([(113, 73), (117, 69)], STEEL[10])
    c.line([(137, 71), (140, 75)], STEEL[7])
    c.line([(111, 100), (114, 103)], STEEL[5])
    c.line([(135, 112), (131, 116)], STEEL[6])
    c.line([(120, 79), (123, 77)], STEEL[4])
    c.line([(132, 85), (135, 82)], STEEL[5])
    c.line([(118, 106), (121, 109)], STEEL[3])
    c.line([(130, 66), (133, 67)], STEEL[10])
    c.poly([(101, 88), (105, 84), (107, 89), (104, 94)], DARK_STEEL, 0.1, outline=False)
    c.poly([(139, 121), (145, 113), (142, 120), (136, 126)], DARK_STEEL, 0.1, outline=False)

    # Chainmail and tiny nicks are clustered only at exposed joints.
    for x, y in [(59, 72), (61, 74), (59, 76), (63, 76), (96, 76), (98, 78), (96, 80), (100, 80), (64, 95), (66, 97), (90, 94), (92, 96)]:
        c.set(x, y, STEEL[6] if (x + y) % 3 else DARK_STEEL[1])
    for x, y in [(48, 119), (52, 123), (101, 128), (105, 132), (71, 89), (89, 67), (113, 84), (137, 97)]:
        c.set(x, y, STEEL[8])
        c.set(x + 1, y, STEEL[2])

    return lean(c, 0.05)


def preview(sprite):
    c = Canvas(1200, 680, "#10151a")
    text(c, "GUARDIAN STUDY", 32, 26, "#d0d1b1", 4)
    c.rect(28, 72, 555, 638, "#171b20")
    c.rect(590, 72, 1171, 638, "#171b20")
    c.blit(sprite, 52, 126, scale=3)
    c.rect(72, 606, 529, 608, "#30332f")
    text(c, "DETAIL", 52, 86, "#b0ba9b", 2)
    c.blit(sprite, 710, 284, target_size=96)
    c.rect(890, 220, 1046, 396, "#b9b5a6")
    c.blit(sprite, 920, 284, target_size=96, silhouette=True)
    c.rect(694, 396, 822, 398, "#30332f")
    c.rect(904, 396, 1032, 398, "#30332f")
    text(c, "GAME SCALE", 662, 450, "#b0ba9b", 2)
    text(c, "SILHOUETTE", 888, 450, "#b0ba9b", 2)
    c.save(OUT / "guardian_preview.png")


def main():
    sprite = guardian()
    sprite.save(OUT / "guardian.png")
    preview(sprite)
    print(f"Saved volume-rendered guardian to {OUT}")


if __name__ == "__main__":
    main()
