#!/usr/bin/env python3
"""Generate the original 48x48 unit sprites and a nearest-neighbour preview."""

from pathlib import Path
import struct
import zlib

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "units"
SIZE = 48
TRANSPARENT = (0, 0, 0, 0)
INK = "#111117"
DEEP = "#1b1b24"
STEEL_DARK = "#343943"
STEEL = "#59616b"
STEEL_LIGHT = "#899099"
STEEL_GLEAM = "#b6b9b5"
BONE_DARK = "#6d6759"
BONE = "#b7ad92"
BONE_LIGHT = "#ded2ae"
GOLD_DARK = "#67522d"
GOLD = "#b7934f"
GOLD_LIGHT = "#e0c779"
BLUE_DARK = "#253443"
BLUE = "#3f6172"
BLUE_LIGHT = "#6e95a2"
RED_DARK = "#422a2d"
RED = "#784044"
RED_LIGHT = "#b6665c"
GREEN_DARK = "#293d35"
GREEN = "#4f7660"
GREEN_LIGHT = "#94b58a"
PURPLE_DARK = "#342e42"
PURPLE = "#5e526e"
PURPLE_LIGHT = "#93809b"


def rgb(color):
    if isinstance(color, tuple):
        return color
    color = color.lstrip("#")
    return tuple(int(color[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


class Canvas:
    def __init__(self, width=SIZE, height=SIZE, background=TRANSPARENT):
        self.width = width
        self.height = height
        self.pixels = bytearray(rgb(background) * (width * height))

    def set(self, x, y, color):
        if 0 <= x < self.width and 0 <= y < self.height:
            offset = (y * self.width + x) * 4
            self.pixels[offset:offset + 4] = bytes(rgb(color))

    def rect(self, x0, y0, x1, y1, color):
        for y in range(max(0, y0), min(self.height - 1, y1) + 1):
            for x in range(max(0, x0), min(self.width - 1, x1) + 1):
                self.set(x, y, color)

    def line(self, points, color, width=1):
        for start, end in zip(points, points[1:]):
            x0, y0 = start
            x1, y1 = end
            dx = abs(x1 - x0)
            sx = 1 if x0 < x1 else -1
            dy = -abs(y1 - y0)
            sy = 1 if y0 < y1 else -1
            error = dx + dy
            while True:
                radius = width // 2
                self.rect(x0 - radius, y0 - radius, x0 + radius, y0 + radius, color)
                if x0 == x1 and y0 == y1:
                    break
                twice = 2 * error
                if twice >= dy:
                    error += dy
                    x0 += sx
                if twice <= dx:
                    error += dx
                    y0 += sy

    def poly(self, points, fill, outline=INK):
        min_y = max(0, min(y for _, y in points))
        max_y = min(self.height - 1, max(y for _, y in points))
        for y in range(min_y, max_y + 1):
            intersections = []
            for first, second in zip(points, points[1:] + points[:1]):
                x1, y1 = first
                x2, y2 = second
                if y1 == y2 or not min(y1, y2) <= y < max(y1, y2):
                    continue
                intersections.append(round(x1 + (y - y1) * (x2 - x1) / (y2 - y1)))
            intersections.sort()
            for index in range(0, len(intersections) - 1, 2):
                self.rect(intersections[index], y, intersections[index + 1], y, fill)
        if outline:
            self.line(points + [points[0]], outline)

    def blit(self, source, x, y, scale=1):
        for sy in range(source.height):
            for sx in range(source.width):
                offset = (sy * source.width + sx) * 4
                color = tuple(source.pixels[offset:offset + 4])
                if color[3]:
                    self.rect(x + sx * scale, y + sy * scale,
                              x + (sx + 1) * scale - 1, y + (sy + 1) * scale - 1, color)

    def save(self, path):
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(png_bytes(self.width, self.height, self.pixels))


def png_bytes(width, height, pixels):
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xffffffff)
    raw = b"".join(b"\x00" + bytes(pixels[y * width * 4:(y + 1) * width * 4]) for y in range(height))
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")


def guardian():
    c = Canvas()
    c.poly([(9, 17), (16, 15), (21, 24), (17, 37), (8, 38), (5, 29)], BLUE_DARK)
    c.poly([(12, 31), (19, 31), (18, 41), (12, 41), (10, 38)], STEEL_DARK)
    c.poly([(22, 31), (29, 31), (31, 40), (26, 41), (22, 37)], STEEL_DARK)
    c.rect(10, 40, 18, 42, INK)
    c.rect(26, 40, 34, 42, INK)
    c.rect(12, 33, 16, 36, STEEL)
    c.rect(25, 33, 28, 36, STEEL)
    c.poly([(17, 18), (28, 17), (34, 23), (31, 33), (18, 33), (14, 25)], STEEL_DARK)
    c.poly([(20, 19), (27, 19), (30, 23), (28, 31), (20, 31), (17, 25)], STEEL)
    c.line([(22, 20), (22, 30)], STEEL_LIGHT)
    c.rect(19, 29, 30, 32, INK)
    c.rect(22, 29, 26, 30, GOLD_DARK)
    c.poly([(15, 18), (20, 16), (28, 17), (33, 20), (30, 24), (25, 21), (18, 23)], STEEL)
    c.line([(18, 18), (25, 19), (30, 21)], STEEL_LIGHT)
    c.poly([(18, 8), (23, 5), (29, 7), (32, 12), (30, 20), (20, 20), (16, 15)], STEEL_DARK)
    c.poly([(20, 8), (24, 7), (28, 8), (30, 12), (28, 18), (20, 18), (18, 14)], STEEL)
    c.rect(19, 11, 30, 13, INK)
    c.rect(23, 9, 24, 18, INK)
    c.rect(25, 12, 28, 12, BLUE_LIGHT)
    c.line([(20, 8), (24, 6), (28, 8)], STEEL_LIGHT)
    c.rect(18, 15, 19, 17, STEEL_LIGHT)
    c.poly([(6, 19), (15, 18), (19, 23), (17, 35), (11, 39), (5, 34)], STEEL_DARK)
    c.poly([(8, 21), (14, 20), (17, 24), (15, 33), (11, 36), (7, 32)], BLUE)
    c.line([(11, 22), (11, 34)], BLUE_LIGHT)
    c.line([(8, 26), (15, 26)], STEEL_LIGHT)
    c.rect(9, 24, 13, 28, STEEL_DARK)
    c.rect(10, 25, 12, 27, GOLD)
    c.line([(32, 25), (38, 12)], STEEL_GLEAM, 2)
    c.line([(33, 25), (39, 12)], STEEL_LIGHT)
    c.line([(31, 26), (36, 28)], GOLD)
    c.rect(32, 27, 34, 32, GOLD_DARK)
    c.rect(37, 10, 39, 13, STEEL_GLEAM)
    c.rect(16, 35, 17, 36, BLUE_LIGHT)
    return c


def archer():
    c = Canvas()
    c.poly([(11, 19), (18, 15), (29, 19), (27, 32), (32, 38), (23, 37), (18, 33), (13, 40), (7, 38)], GOLD_DARK)
    c.poly([(14, 23), (20, 20), (26, 24), (24, 32), (17, 33), (12, 29)], "#625238")
    c.poly([(18, 31), (23, 31), (20, 41), (15, 41)], DEEP)
    c.poly([(24, 31), (28, 32), (32, 40), (27, 41), (23, 36)], DEEP)
    c.rect(13, 40, 20, 42, INK)
    c.rect(27, 40, 34, 42, INK)
    c.line([(13, 15), (9, 26)], STEEL_DARK, 3)
    c.line([(12, 15), (8, 26)], BONE_DARK)
    c.line([(14, 14), (17, 9)], GOLD_DARK, 2)
    c.line([(15, 15), (19, 10)], BONE)
    c.poly([(17, 9), (23, 5), (30, 9), (32, 17), (27, 22), (19, 20), (14, 15)], GOLD_DARK)
    c.poly([(19, 10), (23, 8), (28, 10), (29, 16), (26, 19), (20, 18), (17, 14)], DEEP)
    c.poly([(21, 12), (27, 12), (27, 17), (22, 17), (20, 15)], BONE_DARK)
    c.rect(24, 13, 27, 14, INK)
    c.set(26, 13, GOLD_LIGHT)
    c.line([(18, 9), (23, 6), (28, 9)], GOLD)
    c.poly([(26, 22), (31, 20), (35, 23), (32, 26), (27, 25)], BONE_DARK)
    c.rect(30, 22, 33, 24, BONE)
    c.line([(36, 12), (41, 18), (42, 28), (38, 37)], GOLD_DARK, 3)
    c.line([(37, 12), (40, 19), (40, 28), (37, 36)], GOLD)
    c.line([(36, 12), (34, 25), (38, 37)], BONE_DARK)
    c.line([(32, 24), (43, 24)], BONE_LIGHT)
    c.poly([(43, 22), (46, 24), (43, 26)], STEEL_LIGHT, None)
    c.rect(17, 24, 20, 27, BONE_DARK)
    c.line([(18, 26), (25, 30)], GOLD)
    c.rect(11, 29, 13, 34, GOLD)
    c.set(9, 37, GOLD)
    return c


def healer():
    c = Canvas()
    c.poly([(14, 17), (23, 13), (31, 18), (31, 30), (35, 41), (10, 41), (13, 31)], GREEN_DARK)
    c.poly([(18, 20), (25, 18), (28, 23), (27, 34), (30, 39), (15, 39), (17, 31)], GREEN)
    c.line([(20, 24), (19, 38)], GREEN_LIGHT)
    c.line([(26, 27), (28, 38)], DEEP)
    c.poly([(13, 32), (18, 31), (16, 41), (9, 41)], DEEP)
    c.poly([(26, 33), (31, 32), (35, 41), (29, 41)], DEEP)
    c.rect(9, 40, 17, 42, INK)
    c.rect(29, 40, 36, 42, INK)
    c.poly([(16, 10), (22, 5), (29, 7), (33, 14), (29, 21), (19, 21), (13, 16)], GREEN_DARK)
    c.poly([(19, 10), (23, 8), (28, 9), (30, 14), (27, 19), (20, 18), (17, 15)], DEEP)
    c.poly([(20, 12), (26, 11), (29, 14), (35, 17), (29, 18), (24, 17), (19, 16)], BONE_DARK)
    c.poly([(23, 12), (27, 13), (28, 15), (32, 16), (27, 16), (23, 15)], BONE)
    c.rect(22, 12, 25, 14, INK)
    c.set(24, 12, GREEN_LIGHT)
    c.line([(17, 10), (22, 6), (28, 8)], GREEN)
    c.poly([(15, 21), (20, 20), (20, 25), (14, 29), (10, 27)], GREEN)
    c.rect(9, 25, 13, 29, BONE_DARK)
    c.rect(10, 25, 12, 27, BONE)
    c.line([(36, 13), (35, 40)], GOLD_DARK, 3)
    c.line([(36, 14), (36, 39)], GOLD)
    c.poly([(32, 10), (36, 5), (40, 10), (39, 16), (33, 16)], GOLD_DARK)
    c.rect(34, 9, 38, 14, GREEN_DARK)
    c.rect(35, 10, 37, 12, GREEN_LIGHT)
    c.set(36, 8, BONE_LIGHT)
    c.rect(34, 39, 38, 42, INK)
    c.poly([(23, 23), (29, 22), (31, 28), (26, 30), (23, 27)], BONE_DARK)
    c.rect(25, 24, 28, 26, BONE)
    c.line([(20, 29), (24, 29), (24, 34), (20, 34), (20, 29)], GOLD_DARK)
    c.rect(21, 30, 23, 32, GREEN_LIGHT)
    return c


def swarmer():
    c = Canvas()
    c.poly([(27, 23), (34, 25), (38, 38), (31, 37), (27, 32)], RED_DARK)
    c.poly([(23, 31), (28, 31), (25, 41), (20, 41)], DEEP)
    c.poly([(30, 31), (34, 32), (38, 40), (33, 41), (28, 36)], DEEP)
    c.rect(18, 40, 25, 42, INK)
    c.rect(33, 40, 40, 42, INK)
    c.poly([(22, 20), (30, 18), (35, 25), (31, 34), (23, 32), (19, 26)], "#4b4140")
    c.line([(25, 22), (30, 29)], BONE_DARK, 2)
    c.line([(29, 20), (31, 25)], BONE)
    c.poly([(17, 14), (24, 11), (30, 15), (29, 22), (23, 25), (16, 21), (13, 18)], BONE_DARK)
    c.poly([(18, 14), (24, 13), (28, 16), (26, 21), (20, 21), (16, 18)], BONE)
    c.rect(15, 17, 21, 19, INK)
    c.rect(17, 17, 19, 17, RED_LIGHT)
    c.rect(24, 20, 27, 22, INK)
    c.poly([(20, 23), (14, 23), (9, 29), (12, 31), (18, 27), (23, 28)], BONE_DARK)
    c.rect(8, 28, 12, 30, BONE)
    c.line([(9, 28), (4, 19)], STEEL_LIGHT, 2)
    c.poly([(3, 17), (5, 19), (4, 22), (2, 20)], STEEL_DARK)
    c.poly([(31, 23), (36, 25), (39, 31), (36, 33), (32, 28)], BONE_DARK)
    c.line([(30, 27), (34, 31), (31, 34)], RED)
    c.rect(25, 30, 30, 32, RED)
    c.set(35, 36, RED_LIGHT)
    c.set(21, 36, BONE_DARK)
    return c


def runner():
    c = Canvas()
    c.poly([(29, 15), (38, 17), (43, 22), (36, 21), (31, 24)], RED)
    c.poly([(34, 19), (43, 24), (39, 27), (30, 23)], RED_DARK)
    c.poly([(24, 28), (30, 28), (25, 37), (18, 42), (13, 40), (20, 34)], DEEP)
    c.poly([(31, 29), (35, 30), (40, 38), (37, 41), (32, 36), (28, 34)], DEEP)
    c.rect(11, 40, 19, 42, INK)
    c.rect(36, 39, 43, 42, INK)
    c.poly([(22, 18), (30, 16), (36, 22), (34, 31), (25, 32), (19, 25)], STEEL_DARK)
    c.poly([(24, 20), (29, 19), (33, 23), (31, 29), (25, 29), (22, 25)], "#4c4648")
    c.line([(27, 20), (31, 28)], RED_DARK)
    c.poly([(18, 10), (25, 6), (32, 9), (34, 16), (29, 21), (20, 20), (15, 16)], RED_DARK)
    c.poly([(20, 11), (25, 9), (30, 11), (31, 15), (27, 18), (20, 17), (18, 14)], DEEP)
    c.poly([(17, 13), (23, 12), (25, 16), (20, 18), (15, 16)], BONE_DARK)
    c.rect(17, 13, 21, 14, INK)
    c.set(18, 13, RED_LIGHT)
    c.line([(20, 9), (25, 7), (30, 10)], RED)
    c.poly([(22, 21), (16, 20), (10, 25), (12, 28), (19, 25), (24, 26)], STEEL_DARK)
    c.rect(9, 24, 12, 27, BONE_DARK)
    c.line([(10, 25), (3, 29)], STEEL_LIGHT, 2)
    c.line([(4, 29), (1, 27)], STEEL_GLEAM)
    c.poly([(33, 21), (38, 24), (39, 30), (36, 31), (33, 26)], BONE_DARK)
    c.line([(38, 29), (44, 35)], STEEL_LIGHT, 2)
    c.line([(43, 35), (46, 33)], STEEL_GLEAM)
    c.line([(21, 30), (33, 32)], RED)
    c.set(30, 35, RED_LIGHT)
    return c


def armored():
    c = Canvas()
    c.poly([(29, 17), (37, 19), (42, 37), (34, 38), (28, 29)], PURPLE_DARK)
    c.poly([(18, 31), (25, 31), (24, 41), (17, 41)], STEEL_DARK)
    c.poly([(29, 31), (36, 31), (39, 40), (31, 41), (28, 37)], STEEL_DARK)
    c.rect(15, 40, 24, 42, INK)
    c.rect(31, 40, 41, 42, INK)
    c.poly([(16, 18), (26, 15), (36, 18), (40, 26), (35, 34), (20, 34), (13, 26)], STEEL_DARK)
    c.poly([(20, 19), (27, 18), (34, 20), (36, 26), (32, 31), (21, 31), (17, 25)], STEEL)
    c.poly([(24, 20), (31, 20), (33, 31), (25, 33), (21, 29)], PURPLE)
    c.rect(25, 21, 27, 29, PURPLE_LIGHT)
    c.line([(18, 22), (35, 22)], STEEL_LIGHT)
    c.rect(18, 30, 35, 33, INK)
    c.rect(25, 30, 29, 32, GOLD_DARK)
    c.poly([(12, 18), (20, 14), (29, 17), (28, 23), (18, 24), (12, 22)], STEEL)
    c.line([(15, 17), (21, 16), (26, 18)], STEEL_LIGHT)
    c.poly([(17, 7), (23, 4), (31, 6), (35, 12), (33, 20), (20, 20), (15, 15)], STEEL_DARK)
    c.poly([(20, 8), (24, 6), (29, 8), (32, 12), (30, 18), (20, 18), (18, 14)], STEEL)
    c.rect(16, 11, 31, 14, INK)
    c.rect(19, 12, 22, 12, PURPLE_LIGHT)
    c.line([(25, 8), (25, 18)], STEEL_DARK, 2)
    c.line([(20, 8), (24, 6), (29, 8)], STEEL_LIGHT)
    c.poly([(8, 19), (18, 18), (22, 24), (20, 37), (13, 40), (6, 34)], STEEL_DARK)
    c.poly([(10, 21), (16, 20), (19, 24), (17, 34), (13, 37), (9, 33)], STEEL)
    c.line([(13, 22), (13, 35)], STEEL_LIGHT)
    c.line([(9, 27), (18, 27)], STEEL_DARK, 2)
    c.rect(11, 25, 15, 29, GOLD_DARK)
    c.line([(37, 24), (41, 34)], GOLD_DARK, 3)
    c.poly([(37, 15), (43, 16), (45, 22), (40, 26), (35, 22)], STEEL_DARK)
    c.rect(38, 17, 42, 21, STEEL)
    c.set(40, 17, STEEL_LIGHT)
    return c


def bruiser():
    c = Canvas()
    c.poly([(10, 18), (19, 12), (34, 14), (42, 24), (39, 36), (32, 38), (14, 36), (6, 28)], "#40383a")
    c.poly([(15, 20), (25, 16), (35, 20), (37, 31), (31, 35), (16, 33), (11, 27)], STEEL_DARK)
    c.poly([(20, 21), (31, 20), (35, 33), (29, 38), (17, 34)], RED_DARK)
    c.poly([(24, 22), (30, 23), (31, 35), (24, 37), (20, 32)], RED)
    c.line([(18, 20), (26, 24), (34, 20)], BONE_DARK, 2)
    c.rect(17, 29, 36, 32, INK)
    c.rect(25, 29, 29, 33, GOLD_DARK)
    c.poly([(15, 32), (24, 34), (21, 42), (12, 42), (10, 38)], STEEL_DARK)
    c.poly([(29, 34), (37, 31), (41, 40), (35, 43), (29, 40)], STEEL_DARK)
    c.rect(10, 41, 21, 43, INK)
    c.rect(35, 41, 44, 43, INK)
    c.poly([(16, 8), (24, 3), (33, 6), (37, 14), (33, 21), (20, 20), (14, 15)], DEEP)
    c.poly([(20, 8), (25, 6), (31, 8), (33, 14), (29, 18), (20, 17), (17, 13)], RED_DARK)
    c.rect(16, 12, 31, 14, INK)
    c.rect(19, 12, 22, 12, RED_LIGHT)
    c.line([(19, 8), (24, 5), (31, 7)], STEEL_DARK)
    c.poly([(10, 17), (17, 13), (20, 18), (15, 24), (7, 25), (4, 21)], STEEL_DARK)
    c.line([(8, 18), (15, 16)], STEEL)
    c.set(7, 15, STEEL_LIGHT)
    c.set(4, 18, STEEL_LIGHT)
    c.poly([(34, 17), (42, 18), (45, 25), (41, 30), (35, 27)], STEEL_DARK)
    c.line([(38, 20), (42, 24)], STEEL)
    c.line([(9, 25), (5, 35)], BONE_DARK, 4)
    c.rect(3, 33, 8, 37, STEEL_DARK)
    c.line([(38, 29), (41, 37)], GOLD_DARK, 3)
    c.poly([(34, 3), (41, 2), (46, 8), (44, 16), (36, 17), (31, 11)], STEEL_DARK)
    c.poly([(36, 5), (41, 4), (44, 8), (42, 13), (37, 14), (34, 10)], STEEL)
    c.line([(37, 5), (41, 5), (43, 8)], STEEL_LIGHT)
    c.line([(39, 16), (41, 29)], GOLD_DARK, 3)
    c.set(18, 37, RED_LIGHT)
    c.set(34, 37, RED_LIGHT)
    return c


def dealer():
    c = Canvas()
    c.line([(17, 5), (14, 8), (14, 13), (18, 16)], GOLD_DARK, 2)
    c.line([(31, 4), (35, 7), (36, 12), (32, 16)], GOLD_DARK, 2)
    c.set(17, 4, GOLD_LIGHT)
    c.set(32, 3, GOLD_LIGHT)
    c.poly([(14, 18), (23, 13), (34, 18), (36, 31), (40, 42), (8, 42), (13, 31)], DEEP)
    c.poly([(18, 20), (24, 17), (30, 20), (29, 34), (34, 40), (15, 40), (19, 33)], GOLD_DARK)
    c.poly([(21, 20), (27, 20), (29, 34), (24, 38), (19, 34)], "#807044")
    c.line([(24, 21), (24, 36)], GOLD_LIGHT)
    c.rect(22, 24, 25, 25, INK)
    c.rect(22, 30, 25, 31, INK)
    c.poly([(16, 32), (22, 35), (19, 42), (10, 42)], DEEP)
    c.poly([(28, 34), (34, 31), (39, 42), (30, 42)], DEEP)
    c.rect(9, 41, 19, 43, INK)
    c.rect(31, 41, 41, 43, INK)
    c.poly([(10, 18), (17, 14), (24, 18), (20, 25), (12, 25), (7, 22)], GOLD_DARK)
    c.poly([(31, 15), (39, 18), (42, 24), (35, 26), (28, 21)], GOLD_DARK)
    c.line([(10, 18), (17, 16), (21, 19)], GOLD)
    c.line([(33, 17), (38, 20)], GOLD)
    c.poly([(18, 6), (24, 3), (31, 6), (33, 13), (29, 20), (20, 20), (16, 14)], GOLD_DARK)
    c.poly([(20, 7), (24, 5), (29, 7), (30, 13), (27, 18), (21, 18), (18, 13)], BONE)
    c.poly([(20, 9), (23, 8), (24, 12), (20, 13)], INK, None)
    c.poly([(26, 8), (29, 9), (29, 13), (25, 12)], INK, None)
    c.set(22, 10, GOLD_LIGHT)
    c.set(27, 10, GOLD_LIGHT)
    c.rect(23, 14, 26, 16, BONE_DARK)
    c.line([(21, 18), (27, 18)], INK)
    c.line([(20, 7), (24, 5), (29, 7)], BONE_LIGHT)
    c.poly([(13, 24), (18, 24), (15, 31), (9, 34), (6, 31)], GOLD_DARK)
    c.rect(5, 29, 10, 32, BONE_DARK)
    c.poly([(34, 24), (39, 23), (43, 29), (40, 32), (35, 28)], GOLD_DARK)
    c.rect(40, 28, 43, 31, BONE)
    c.poly([(2, 20), (9, 18), (11, 26), (4, 28)], BONE_LIGHT, GOLD_DARK)
    c.line([(5, 21), (8, 24)], RED_DARK)
    c.poly([(37, 8), (43, 10), (41, 18), (35, 16)], BONE_LIGHT, GOLD_DARK)
    c.line([(39, 11), (38, 14)], RED_DARK)
    c.poly([(40, 19), (46, 18), (47, 25), (41, 26)], BONE, GOLD_DARK)
    c.set(43, 21, RED_DARK)
    c.set(44, 23, RED_DARK)
    c.line([(12, 36), (17, 37)], GOLD)
    c.line([(32, 37), (37, 36)], GOLD)
    return c


FONT = {
    "A": ["010", "101", "111", "101", "101"], "B": ["110", "101", "110", "101", "110"],
    "C": ["011", "100", "100", "100", "011"], "D": ["110", "101", "101", "101", "110"],
    "E": ["111", "100", "110", "100", "111"], "F": ["111", "100", "110", "100", "100"],
    "G": ["011", "100", "101", "101", "011"], "H": ["101", "101", "111", "101", "101"],
    "I": ["111", "010", "010", "010", "111"], "J": ["001", "001", "001", "101", "010"],
    "K": ["101", "101", "110", "101", "101"], "L": ["100", "100", "100", "100", "111"],
    "M": ["101", "111", "111", "101", "101"], "N": ["101", "111", "111", "111", "101"],
    "O": ["010", "101", "101", "101", "010"], "P": ["110", "101", "110", "100", "100"],
    "Q": ["010", "101", "101", "111", "011"], "R": ["110", "101", "110", "101", "101"],
    "S": ["011", "100", "010", "001", "110"], "T": ["111", "010", "010", "010", "010"],
    "U": ["101", "101", "101", "101", "111"], "V": ["101", "101", "101", "101", "010"],
    "W": ["101", "101", "111", "111", "101"], "X": ["101", "101", "010", "101", "101"],
    "Y": ["101", "101", "010", "010", "010"], "Z": ["111", "001", "010", "100", "111"],
    " ": ["000", "000", "000", "000", "000"]
}


def text(c, value, x, y, color, scale=2):
    for character in value.upper():
        glyph = FONT.get(character, FONT[" "])
        for row, line in enumerate(glyph):
            for column, pixel in enumerate(line):
                if pixel == "1":
                    c.rect(x + column * scale, y + row * scale,
                           x + (column + 1) * scale - 1, y + (row + 1) * scale - 1, color)
        x += 4 * scale


def preview(sprites):
    c = Canvas(1280, 680, "#0b0e14")
    text(c, "ASHEN HOST", 32, 20, "#ded2ae", 4)
    text(c, "ALLIES", 288, 66, "#6e95a2", 2)
    text(c, "ENEMIES", 48, 378, "#b6665c", 2)
    positions = {
        "guardian": (288, 88), "archer": (528, 88), "healer": (768, 88),
        "swarmer": (48, 400), "runner": (288, 400), "armored": (528, 400),
        "bruiser": (768, 400), "dealer": (1008, 400),
    }
    for name, sprite in sprites.items():
        x, y = positions[name]
        c.rect(x, y, x + 223, y + 255, "#131820")
        c.rect(x, y, x + 223, y + 2, "#3f6172" if name in ("guardian", "archer", "healer") else "#784044")
        for py in range(y + 12, y + 220, 16):
            for px in range(x + 12 + ((py // 16) % 2) * 8, x + 212, 16):
                c.set(px, py, "#1b222b")
        c.blit(sprite, x + 32, y + 4, 4)
        text(c, name, x + 16, y + 220, "#b7ad92", 2)
    c.save(OUT / "unit_sheet.png")


def main():
    sprites = {
        "guardian": guardian(), "archer": archer(), "healer": healer(),
        "swarmer": swarmer(), "runner": runner(), "armored": armored(),
        "bruiser": bruiser(), "dealer": dealer(),
    }
    for name, sprite in sprites.items():
        sprite.save(OUT / f"{name}.png")
    preview(sprites)
    print(f"Generated {len(sprites)} sprites and unit_sheet.png in {OUT}")


if __name__ == "__main__":
    main()
