#!/usr/bin/env python3
"""Draw the complete unit roster with the guardian's volume-rendered style."""

from pathlib import Path
from draw_guardian_study import Canvas, STEEL, DARK_STEEL, CLOTH, GOLD, LEATHER, BLADE, guardian, text

OUT = Path(__file__).resolve().parents[1] / "assets" / "unit_roster"
GAME_OUT = OUT.parent / "units"
OCHRE = ["#171719", "#25221f", "#3b3428", "#594a32", "#79633e", "#9c814e", "#bea369", "#dbc68e"]
GREEN = ["#12191a", "#1c2927", "#293b34", "#3b5141", "#536b50", "#738b65", "#9caf83", "#cad0a1"]
BONE = ["#19171a", "#2b2525", "#473b35", "#665344", "#897158", "#aa9270", "#c9b58b", "#e5d5ae"]
PURPLE = ["#16151c", "#24202e", "#382e45", "#50405e", "#6d5779", "#8e7697", "#b39eb5"]
BLOOD = ["#180f16", "#2b1420", "#481c2b", "#6b2938", "#913c48", "#b95858", "#da8070"]
BLACK = ["#0e1117", "#171a22", "#242832", "#343b43", "#4b5659", "#687570", "#98a18c"]
TEAL = ["#11181b", "#1a2a2e", "#284247", "#3b6060", "#568078", "#80a28c", "#b4c5a2"]


def archer():
    c = Canvas()
    c.poly([(58, 49), (43, 52), (34, 70), (22, 86), (11, 94), (23, 104), (14, 119), (35, 115), (42, 128), (55, 116), (67, 80)], OCHRE, 0.4, 0.13, 0.5)
    c.line([(43, 62), (34, 85), (24, 99)], OCHRE[6])
    c.line([(53, 63), (45, 91), (43, 113)], OCHRE[4], 2)
    c.line([(31, 110), (38, 112), (42, 107)], OCHRE[5])
    c.capsule((69, 98), (52, 124), 7, LEATHER, -0.02)
    c.capsule((52, 124), (36, 145), 6, DARK_STEEL, -0.03)
    c.poly([(27, 142), (39, 140), (46, 147), (42, 152), (25, 153), (19, 149)], LEATHER, 0.45)
    c.capsule((82, 98), (99, 122), 8, LEATHER, 0.02)
    c.capsule((99, 122), (119, 143), 6, DARK_STEEL, 0.0)
    c.poly([(114, 139), (124, 140), (136, 147), (133, 152), (117, 152), (109, 148)], LEATHER, 0.48)
    c.poly([(60, 58), (76, 50), (91, 59), (99, 79), (91, 101), (72, 106), (58, 94), (51, 75)], LEATHER, 0.46)
    c.poly([(66, 59), (77, 55), (87, 61), (91, 78), (84, 94), (72, 96), (64, 87)], OCHRE, 0.52, outline=False)
    c.line([(68, 60), (73, 76), (80, 91)], OCHRE[6])
    c.line([(86, 62), (89, 76)], LEATHER[4])
    c.poly([(57, 91), (89, 91), (94, 99), (72, 105), (57, 100)], LEATHER, 0.38)
    c.line([(62, 94), (84, 95)], OCHRE[5])
    c.ellipse(78, 96, 4, 4, GOLD, 0.1)
    c.capsule((54, 42), (68, 77), 5, LEATHER, 0.0)
    for offset in range(5):
        c.line([(49 + offset * 3, 35), (58 + offset * 3, 57)], BLADE[4 + offset % 3], 2)
    c.ellipse(80, 38, 17, 20, OCHRE, -0.02)
    c.poly([(69, 31), (78, 23), (90, 27), (97, 37), (94, 47), (84, 53), (73, 48)], OCHRE, 0.48)
    c.poly([(78, 30), (87, 29), (94, 35), (96, 42), (90, 49), (82, 47), (77, 40)], LEATHER, 0.35)
    c.poly([(85, 32), (92, 34), (98, 40), (94, 44), (87, 43)], BONE, 0.62, outline=False)
    c.set(92, 36, DARK_STEEL[0])
    c.set(93, 36, GOLD[5])
    c.line([(93, 45), (89, 47)], LEATHER[2])
    c.line([(70, 29), (77, 24), (85, 24)], OCHRE[7])
    c.capsule((90, 61), (112, 60), 6, OCHRE, 0.04)
    c.capsule((112, 60), (125, 61), 5, BONE, 0.03)
    c.capsule((68, 62), (83, 69), 6, OCHRE, 0.0)
    c.capsule((83, 69), (102, 61), 5, BONE, 0.0)
    c.ellipse(124, 61, 5, 4, BONE, 0.1)
    c.ellipse(102, 61, 4, 4, BONE, 0.08)
    c.line([(133, 18), (145, 36), (148, 63), (143, 94), (129, 126)], LEATHER[1], 5)
    c.line([(134, 19), (143, 38), (145, 62), (140, 91), (130, 122)], OCHRE[6], 2)
    c.line([(133, 18), (119, 62), (129, 126)], BONE[4], 2)
    c.line([(100, 61), (157, 61)], BONE[6], 2)
    c.poly([(154, 58), (159, 61), (154, 64)], BLADE, outline=False)
    c.line([(139, 28), (142, 34)], GOLD[6])
    c.line([(137, 103), (134, 112)], GOLD[5])
    return c


def healer():
    c = Canvas()
    c.poly([(54, 52), (72, 43), (91, 50), (103, 76), (102, 106), (116, 146), (96, 151), (82, 146), (67, 154), (48, 149), (32, 152), (41, 119), (43, 86)], GREEN, 0.43, 0.1, 1.5)
    c.poly([(63, 60), (78, 51), (89, 59), (91, 91), (98, 137), (83, 141), (75, 132), (65, 145), (51, 143), (56, 110)], GREEN, 0.59, 0.08, 2.0, outline=False)
    c.line([(61, 66), (57, 98), (52, 132)], GREEN[7], 2)
    c.line([(74, 63), (73, 97), (69, 128)], GREEN[5], 2)
    c.line([(88, 70), (91, 103), (96, 132)], GREEN[2], 2)
    c.line([(42, 142), (50, 146), (58, 141)], GREEN[4])
    c.poly([(42, 147), (55, 145), (62, 151), (58, 156), (40, 156)], DARK_STEEL, 0.35)
    c.poly([(91, 145), (105, 144), (115, 151), (111, 156), (94, 155)], DARK_STEEL, 0.35)
    c.poly([(57, 46), (70, 34), (87, 34), (99, 47), (96, 63), (80, 70), (62, 63)], GREEN, 0.5)
    c.ellipse(78, 39, 20, 20, GREEN, -0.04)
    c.poly([(66, 32), (76, 23), (89, 26), (98, 36), (96, 48), (83, 54), (69, 48)], GREEN, 0.54)
    c.line([(68, 31), (77, 25), (87, 27)], GREEN[7])
    c.poly([(74, 31), (85, 29), (94, 34), (97, 42), (89, 49), (78, 47), (72, 40)], DARK_STEEL, 0.25)
    c.poly([(80, 33), (89, 33), (96, 38), (112, 43), (105, 49), (92, 47), (83, 43)], BONE, 0.6)
    c.line([(90, 35), (96, 39), (106, 43)], BONE[7])
    c.set(87, 35, DARK_STEEL[0])
    c.set(88, 35, GREEN[7])
    c.poly([(53, 65), (43, 67), (33, 82), (37, 91), (50, 81), (61, 76)], GREEN, 0.45)
    c.ellipse(35, 86, 6, 6, BONE, 0.02)
    c.poly([(25, 85), (37, 81), (45, 91), (39, 103), (26, 101), (20, 94)], LEATHER, 0.42)
    c.line([(26, 86), (37, 85), (41, 90)], BONE[5])
    c.line([(29, 92), (35, 92)], GREEN[6], 2)
    c.line([(32, 89), (32, 96)], GREEN[6], 2)
    c.capsule((94, 67), (113, 79), 7, GREEN, 0.0)
    c.ellipse(116, 80, 6, 6, BONE, 0.05)
    c.capsule((132, 38), (130, 148), 3, GOLD, 0.0)
    c.poly([(121, 29), (130, 15), (141, 27), (142, 42), (133, 51), (122, 43)], GOLD, 0.52)
    c.poly([(126, 29), (131, 21), (137, 29), (137, 39), (132, 44), (127, 39)], GREEN, 0.62, outline=False)
    c.ellipse(132, 33, 4, 7, GREEN, 0.85)
    c.set(132, 26, BONE[7])
    c.line([(123, 27), (130, 17), (139, 27)], GOLD[6])
    c.line([(127, 147), (135, 147)], DARK_STEEL[1], 3)
    c.line([(66, 77), (70, 81), (70, 96), (65, 98)], GOLD[3], 2)
    c.ellipse(68, 88, 3, 5, GOLD, 0.2)
    return c


def swarmer():
    c = Canvas()
    c.poly([(46, 74), (58, 60), (78, 60), (93, 75), (91, 98), (74, 111), (54, 103), (39, 91)], LEATHER, 0.38, 0.1, 1.0)
    c.capsule((59, 101), (43, 126), 7, BONE, -0.08)
    c.capsule((43, 126), (31, 147), 5, DARK_STEEL, -0.04)
    c.poly([(23, 145), (34, 143), (42, 149), (38, 153), (22, 153)], BONE, 0.35)
    c.capsule((77, 101), (95, 121), 8, BONE, -0.02)
    c.capsule((95, 121), (115, 142), 6, DARK_STEEL, 0.0)
    c.poly([(109, 138), (120, 140), (130, 147), (126, 152), (112, 151)], BONE, 0.4)
    c.poly([(50, 94), (79, 91), (91, 105), (84, 121), (73, 115), (63, 124), (53, 113), (42, 118)], CLOTH, 0.4, 0.09, 1.2)
    c.line([(58, 99), (62, 113)], CLOTH[6])
    c.line([(76, 98), (79, 109)], CLOTH[5])
    for y, width in [(73, 18), (80, 22), (87, 19), (94, 14)]:
        c.line([(61, y), (61 + width, y + 4)], BONE[4], 2)
        c.line([(61, y), (55, y + 5)], BONE[2])
    c.capsule((53, 75), (34, 94), 6, BONE, -0.03)
    c.capsule((34, 94), (25, 114), 5, BONE, -0.02)
    c.ellipse(25, 114, 5, 5, BONE, 0.0)
    c.poly([(23, 111), (10, 93), (7, 83), (13, 88), (29, 108)], DARK_STEEL, 0.5)
    c.line([(11, 88), (24, 107)], BLADE[5])
    c.capsule((87, 75), (108, 91), 6, BONE, 0.0)
    c.capsule((108, 91), (126, 105), 5, BONE, 0.0)
    for x, y in [(126, 105), (129, 108), (132, 105)]:
        c.line([(x - 4, y - 2), (x + 3, y + 2)], BONE[6], 2)
    c.ellipse(86, 53, 16, 18, BONE, -0.02)
    c.poly([(76, 44), (83, 36), (94, 38), (103, 48), (105, 57), (98, 66), (86, 66), (77, 58)], BONE, 0.5)
    c.ellipse(91, 50, 5, 4, DARK_STEEL, -0.2)
    c.set(94, 49, BLOOD[5])
    c.poly([(97, 56), (109, 56), (112, 61), (103, 64), (96, 62)], BONE, 0.55)
    c.line([(102, 60), (109, 60)], LEATHER[1])
    c.set(107, 57, BONE[7])
    c.line([(80, 42), (85, 38), (91, 38)], BONE[7])
    c.set(84, 70, BLOOD[4])
    c.set(91, 77, BLOOD[3])
    return c


def runner():
    c = Canvas()
    c.poly([(64, 39), (47, 35), (32, 44), (16, 43), (26, 54), (9, 63), (31, 66), (43, 58), (62, 55)], CLOTH, 0.47, 0.08, 0.8)
    c.line([(48, 42), (32, 51), (20, 53)], CLOTH[7])
    c.capsule((76, 96), (57, 119), 7, DARK_STEEL, 0.0)
    c.capsule((57, 119), (36, 145), 6, LEATHER, 0.0)
    c.poly([(27, 141), (39, 141), (45, 148), (39, 152), (23, 151)], LEATHER, 0.42)
    c.capsule((89, 93), (108, 115), 8, DARK_STEEL, 0.02)
    c.capsule((108, 115), (132, 134), 6, LEATHER, 0.02)
    c.poly([(128, 130), (138, 132), (151, 139), (149, 145), (135, 145), (124, 139)], LEATHER, 0.45)
    c.poly([(57, 57), (73, 48), (91, 54), (103, 72), (97, 93), (79, 101), (61, 90), (50, 73)], DARK_STEEL, 0.42)
    c.poly([(66, 58), (77, 53), (88, 58), (94, 72), (88, 87), (76, 91), (64, 82)], LEATHER, 0.48, outline=False)
    c.line([(67, 58), (78, 75), (85, 86)], CLOTH[5])
    c.line([(83, 56), (89, 68)], STEEL[5])
    c.line([(58, 86), (83, 94), (96, 88)], CLOTH[3], 3)
    c.ellipse(94, 41, 15, 17, CLOTH, 0.0)
    c.poly([(83, 34), (92, 26), (104, 29), (111, 38), (107, 49), (96, 54), (85, 48)], CLOTH, 0.5)
    c.poly([(94, 33), (103, 34), (110, 40), (107, 46), (99, 47), (92, 42)], BONE, 0.55)
    c.set(104, 37, DARK_STEEL[0])
    c.set(105, 37, BLOOD[5])
    c.line([(107, 46), (102, 49)], LEATHER[2])
    c.line([(85, 32), (93, 27), (101, 28)], CLOTH[6])
    c.capsule((62, 62), (43, 75), 6, DARK_STEEL, 0.0)
    c.capsule((43, 75), (28, 91), 5, BONE, 0.0)
    c.poly([(29, 88), (12, 98), (3, 107), (12, 103), (24, 100), (35, 93)], BLADE, 0.58)
    c.line([(8, 103), (24, 95)], BLADE[7])
    c.capsule((96, 61), (117, 73), 6, DARK_STEEL, 0.0)
    c.capsule((117, 73), (132, 88), 5, BONE, 0.0)
    c.poly([(130, 85), (144, 93), (157, 107), (151, 108), (138, 100), (126, 91)], BLADE, 0.6)
    c.line([(137, 91), (152, 104)], BLADE[7])
    c.set(70, 97, CLOTH[5])
    return c


def enemy_archer():
    c = Canvas()
    c.poly([(55, 46), (40, 52), (31, 72), (21, 91), (29, 108), (20, 124), (40, 119), (49, 130), (62, 112), (70, 76)], CLOTH, 0.4, 0.12, 1.1)
    c.line([(42, 62), (34, 85), (29, 105)], CLOTH[6])
    c.capsule((69, 99), (53, 123), 7, DARK_STEEL, -0.03)
    c.capsule((53, 123), (37, 145), 6, LEATHER, 0.0)
    c.poly([(29, 142), (40, 141), (47, 148), (41, 153), (25, 152)], LEATHER, 0.4)
    c.capsule((83, 99), (101, 120), 8, DARK_STEEL, 0.0)
    c.capsule((101, 120), (122, 141), 6, LEATHER, 0.0)
    c.poly([(117, 137), (128, 139), (139, 146), (135, 151), (119, 150)], LEATHER, 0.45)
    c.poly([(57, 58), (74, 49), (92, 57), (99, 77), (91, 99), (72, 104), (56, 91), (49, 73)], DARK_STEEL, 0.4)
    c.poly([(65, 59), (77, 54), (88, 60), (91, 76), (84, 91), (72, 94), (63, 83)], CLOTH, 0.4, outline=False)
    c.line([(64, 61), (75, 79), (82, 89)], STEEL[4])
    c.line([(58, 91), (86, 94)], LEATHER[3], 3)
    c.ellipse(82, 38, 18, 19, CLOTH, -0.02)
    c.poly([(70, 31), (79, 23), (91, 25), (101, 35), (99, 46), (88, 53), (74, 48)], CLOTH, 0.5)
    c.poly([(80, 31), (90, 30), (98, 36), (101, 43), (94, 48), (84, 46), (78, 40)], BONE, 0.47)
    c.ellipse(91, 37, 4, 3, DARK_STEEL, -0.2)
    c.set(93, 36, BLOOD[6])
    c.line([(97, 43), (92, 45)], BONE[6])
    c.line([(72, 30), (80, 25), (89, 26)], CLOTH[6])
    c.capsule((91, 61), (112, 69), 6, CLOTH, 0.0)
    c.capsule((67, 63), (94, 76), 6, CLOTH, 0.0)
    c.ellipse(111, 69, 5, 5, BONE, 0.0)
    c.ellipse(95, 75, 5, 5, BONE, 0.0)
    c.poly([(96, 65), (131, 60), (149, 65), (150, 72), (127, 75), (99, 74)], LEATHER, 0.48)
    c.line([(103, 66), (133, 63), (146, 67)], STEEL[6], 2)
    c.line([(132, 40), (144, 48), (149, 64)], DARK_STEEL[2], 4)
    c.line([(132, 88), (145, 82), (149, 70)], DARK_STEEL[2], 4)
    c.line([(132, 40), (127, 64), (132, 88)], BONE[4], 2)
    c.line([(98, 67), (158, 67)], BONE[6], 2)
    c.poly([(154, 64), (159, 67), (154, 70)], BLADE, outline=False)
    c.ellipse(118, 72, 5, 6, GOLD, 0.0)
    return c


def armored():
    c = Canvas()
    c.poly([(42, 50), (29, 61), (24, 90), (27, 121), (40, 135), (57, 118), (70, 74)], PURPLE, 0.38, 0.1, 1.0)
    c.capsule((69, 99), (55, 128), 12, DARK_STEEL, -0.04)
    c.capsule((55, 128), (49, 147), 10, DARK_STEEL, -0.03)
    c.poly([(35, 143), (52, 141), (63, 149), (58, 155), (36, 155), (28, 151)], DARK_STEEL, 0.42)
    c.capsule((91, 99), (108, 126), 13, STEEL, 0.0)
    c.capsule((108, 126), (119, 146), 10, DARK_STEEL, 0.0)
    c.poly([(112, 141), (124, 141), (139, 149), (135, 155), (114, 155), (105, 150)], DARK_STEEL, 0.45)
    c.poly([(48, 54), (68, 43), (94, 47), (111, 65), (113, 89), (99, 109), (72, 112), (49, 99), (38, 76)], DARK_STEEL, 0.43)
    c.poly([(59, 55), (75, 49), (92, 54), (101, 68), (99, 89), (88, 100), (70, 101), (57, 89)], STEEL, 0.5, outline=False)
    c.poly([(72, 58), (89, 57), (96, 89), (85, 104), (70, 99)], PURPLE, 0.52, outline=False)
    c.line([(75, 59), (75, 92)], PURPLE[5])
    c.line([(82, 64), (88, 64)], GOLD[4], 2)
    c.line([(85, 60), (85, 77)], GOLD[5], 2)
    c.line([(51, 93), (99, 94)], LEATHER[1], 4)
    c.ellipse(77, 95, 6, 5, GOLD, 0.0)
    c.ellipse(78, 34, 23, 24, DARK_STEEL, 0.0)
    c.poly([(58, 25), (65, 12), (80, 7), (96, 13), (105, 27), (103, 46), (91, 57), (70, 54), (58, 43)], DARK_STEEL, 0.47)
    c.poly([(65, 22), (72, 14), (84, 12), (95, 18), (98, 29), (94, 43), (80, 47), (68, 40)], STEEL, 0.56, outline=False)
    c.line([(67, 17), (78, 12), (89, 14)], STEEL[8], 2)
    c.poly([(57, 29), (77, 31), (100, 28), (105, 33), (95, 38), (72, 38), (59, 35)], DARK_STEEL, 0.1, outline=False)
    c.line([(83, 14), (83, 46)], DARK_STEEL[1], 3)
    c.set(91, 32, PURPLE[6])
    c.ellipse(48, 61, 18, 15, STEEL, -0.02)
    c.ellipse(104, 62, 20, 17, STEEL, 0.0)
    c.line([(94, 54), (105, 49), (115, 55)], STEEL[8], 2)
    c.capsule((109, 72), (124, 92), 10, DARK_STEEL, 0.0)
    c.ellipse(126, 93, 8, 8, LEATHER, 0.0)
    c.capsule((128, 87), (143, 39), 4, LEATHER, 0.0)
    c.poly([(132, 15), (145, 7), (157, 15), (160, 31), (151, 44), (136, 43), (127, 29)], DARK_STEEL, 0.5)
    c.ellipse(144, 25, 12, 13, STEEL, 0.02)
    c.line([(136, 16), (145, 11), (153, 17)], STEEL[8], 2)
    for x, y in [(130, 14), (154, 10), (159, 29), (133, 39)]:
        c.line([(x, y), (x - 3, y - 7)], STEEL[6], 3)
    c.poly([(21, 54), (39, 47), (57, 55), (64, 83), (60, 117), (45, 137), (26, 132), (14, 109), (12, 77)], DARK_STEEL, 0.42)
    c.poly([(25, 58), (38, 53), (52, 59), (58, 83), (54, 112), (43, 128), (30, 124), (20, 106), (18, 79)], STEEL, 0.5, outline=False)
    c.line([(21, 63), (28, 57), (39, 54), (50, 59)], STEEL[8], 2)
    c.line([(20, 80), (23, 105), (31, 122)], STEEL[6], 2)
    c.line([(38, 59), (38, 120)], DARK_STEEL[2], 3)
    c.line([(21, 86), (56, 86)], DARK_STEEL[2], 3)
    c.ellipse(38, 86, 7, 9, GOLD, 0.0)
    return c


def bruiser():
    c = Canvas()
    c.poly([(43, 52), (30, 63), (24, 91), (20, 121), (33, 138), (48, 127), (57, 97), (67, 66)], CLOTH, 0.37, 0.13, 1.3)
    c.capsule((69, 103), (51, 132), 13, DARK_STEEL, -0.03)
    c.capsule((51, 132), (43, 149), 11, LEATHER, -0.02)
    c.poly([(29, 145), (46, 143), (58, 150), (54, 157), (31, 157), (22, 152)], DARK_STEEL, 0.4)
    c.capsule((95, 101), (115, 127), 14, LEATHER, 0.0)
    c.capsule((115, 127), (127, 147), 11, DARK_STEEL, 0.0)
    c.poly([(121, 142), (134, 143), (149, 151), (145, 157), (122, 157), (112, 152)], DARK_STEEL, 0.43)
    c.poly([(48, 52), (68, 38), (96, 42), (117, 60), (120, 86), (107, 110), (80, 116), (54, 102), (39, 78)], LEATHER, 0.42, 0.06, 0.8)
    c.poly([(58, 52), (77, 43), (96, 49), (106, 65), (103, 86), (90, 99), (69, 96), (55, 80)], BONE, 0.4, outline=False)
    c.line([(60, 53), (75, 62), (93, 52)], BONE[6], 3)
    c.line([(56, 72), (73, 80), (96, 72)], LEATHER[2], 3)
    c.poly([(59, 89), (101, 89), (111, 110), (102, 128), (88, 119), (77, 132), (64, 120), (49, 126), (45, 106)], CLOTH, 0.43, 0.12, 1.5)
    c.line([(65, 96), (65, 115)], CLOTH[7])
    c.line([(88, 94), (92, 113)], CLOTH[5], 2)
    c.line([(52, 102), (99, 104)], LEATHER[0], 4)
    c.ellipse(77, 103, 7, 6, GOLD, 0.0)
    c.ellipse(83, 35, 21, 21, DARK_STEEL, 0.0)
    c.poly([(65, 27), (74, 15), (89, 12), (103, 21), (109, 34), (103, 48), (87, 54), (70, 47)], DARK_STEEL, 0.42)
    c.poly([(73, 24), (82, 18), (94, 20), (101, 28), (99, 40), (87, 45), (76, 40)], CLOTH, 0.36, outline=False)
    c.poly([(65, 31), (83, 32), (105, 29), (109, 34), (98, 40), (78, 40), (68, 37)], DARK_STEEL, 0.08, outline=False)
    c.set(95, 33, BLOOD[6])
    c.line([(75, 19), (85, 15), (94, 18)], STEEL[4], 2)
    c.ellipse(45, 59, 20, 18, DARK_STEEL, 0.0)
    c.line([(32, 51), (43, 43), (55, 47)], STEEL[6], 2)
    for x, y in [(31, 44), (43, 39), (55, 43)]:
        c.line([(x, y), (x - 3, y - 9)], STEEL[5], 3)
    c.capsule((40, 69), (29, 98), 12, BONE, -0.02)
    c.ellipse(28, 102, 12, 13, DARK_STEEL, 0.0)
    c.ellipse(112, 59, 21, 17, DARK_STEEL, 0.0)
    c.capsule((117, 69), (131, 91), 13, BONE, 0.0)
    c.ellipse(133, 94, 12, 11, LEATHER, 0.0)
    c.capsule((135, 87), (146, 35), 5, LEATHER, 0.0)
    c.poly([(123, 9), (139, 1), (155, 7), (160, 24), (152, 42), (134, 46), (117, 32), (115, 18)], DARK_STEEL, 0.5)
    c.ellipse(140, 23, 17, 15, STEEL, 0.0)
    c.line([(126, 13), (139, 7), (151, 11)], STEEL[8], 2)
    for x, y in [(121, 9), (140, 3), (156, 11), (155, 34)]:
        c.line([(x, y), (x - 2, y - 8)], STEEL[6], 3)
    c.set(95, 63, BONE[7])
    c.set(64, 83, BLOOD[5])
    return c


def dealer():
    c = Canvas()
    c.line([(61, 12), (52, 23), (55, 39), (66, 47)], GOLD[3], 3)
    c.line([(89, 5), (104, 11), (112, 27), (105, 43)], GOLD[5], 3)
    c.line([(62, 10), (69, 6)], GOLD[6], 2)
    c.line([(91, 5), (98, 7)], GOLD[6], 2)
    c.poly([(57, 49), (76, 39), (95, 47), (107, 79), (107, 110), (122, 151), (97, 153), (83, 146), (69, 155), (50, 149), (34, 153), (43, 118), (45, 81)], BLACK, 0.4, 0.06, 1.0)
    c.poly([(65, 54), (78, 47), (91, 54), (94, 88), (104, 139), (87, 143), (77, 133), (65, 145), (52, 139), (59, 99)], GOLD, 0.4, outline=False)
    c.poly([(71, 56), (83, 52), (90, 60), (88, 92), (78, 119), (67, 94)], CLOTH, 0.35, outline=False)
    c.line([(75, 55), (74, 102)], GOLD[5], 2)
    c.line([(86, 62), (88, 87)], GOLD[6])
    c.line([(50, 112), (44, 139)], GOLD[3], 2)
    c.line([(100, 111), (112, 141)], GOLD[5], 2)
    c.poly([(54, 43), (66, 34), (82, 39), (83, 53), (67, 61), (50, 55)], GOLD, 0.4)
    c.poly([(91, 39), (105, 44), (119, 59), (108, 67), (91, 55)], GOLD, 0.42)
    c.line([(56, 44), (65, 39), (74, 42)], GOLD[6], 2)
    c.line([(98, 44), (108, 49)], GOLD[5], 2)
    c.ellipse(78, 29, 18, 22, GOLD, 0.0)
    c.poly([(65, 20), (74, 11), (87, 13), (96, 23), (95, 35), (86, 46), (72, 44), (63, 34)], BONE, 0.55)
    c.line([(69, 18), (77, 13), (85, 15)], BONE[7], 2)
    c.ellipse(72, 27, 5, 6, DARK_STEEL, -0.2)
    c.ellipse(87, 26, 5, 6, DARK_STEEL, -0.2)
    c.set(74, 25, GOLD[6])
    c.set(88, 24, GOLD[6])
    c.poly([(77, 31), (82, 31), (84, 37), (77, 37)], BONE, 0.3, outline=False)
    c.line([(70, 38), (78, 42), (87, 39)], DARK_STEEL[0], 2)
    c.line([(75, 40), (75, 44)], BONE[6])
    c.line([(82, 41), (82, 45)], BONE[6])
    c.capsule((54, 57), (35, 78), 8, GOLD, 0.0)
    c.ellipse(31, 81, 7, 6, BONE, 0.0)
    c.capsule((105, 60), (126, 77), 8, GOLD, 0.0)
    c.ellipse(130, 80, 7, 6, BONE, 0.0)
    c.poly([(13, 53), (28, 48), (35, 65), (20, 71)], BONE, 0.7)
    c.line([(20, 54), (27, 61)], CLOTH[5], 2)
    c.poly([(126, 12), (141, 17), (136, 36), (121, 30)], BONE, 0.72)
    c.line([(131, 18), (129, 27)], CLOTH[5], 2)
    c.poly([(137, 49), (153, 46), (158, 63), (142, 68)], BONE, 0.68)
    c.line([(145, 52), (151, 58), (145, 62)], CLOTH[4])
    c.poly([(15, 20), (26, 15), (34, 29), (22, 35)], GOLD, 0.6)
    c.set(24, 23, BONE[7])
    c.line([(133, 81), (146, 73)], GOLD[6], 2)
    c.line([(57, 140), (66, 143)], GOLD[6], 2)
    c.line([(94, 142), (105, 139)], GOLD[5], 2)
    return c


def flipped(source):
    result = Canvas(source.width, source.height)
    for y in range(source.height):
        for x in range(source.width):
            i = (y * source.width + x) * 4
            j = (y * source.width + source.width - 1 - x) * 4
            result.pixels[j:j + 4] = source.pixels[i:i + 4]
    return result


def make_sheet(sprites, silhouette=False):
    c = Canvas(1120, 1250, "#e2ded2" if silhouette else "#10151a")
    text(c, "UNIT ROSTER", 30, 24, "#25272b" if silhouette else "#d0d1b1", 4)
    names = ["GUARDIAN", "ARCHER", "HEALER", "SWARMER", "RUNNER", "ASH ARCHER", "ARMORED", "BRUISER", "DEALER"]
    for index, (name, sprite) in enumerate(sprites.items()):
        col, row = index % 3, index // 3
        x, y = 20 + col * 368, 68 + row * 390
        c.rect(x, y, x + 348, y + 370, "#c7c3b8" if silhouette else "#171b20")
        shown = flipped(sprite) if index >= 3 else sprite
        c.blit(shown, x + 14, y + 12, scale=2, silhouette=silhouette)
        text(c, names[index], x + 16, y + 342, "#25272b" if silhouette else "#b0ba9b", 2)
    return c


def game_scale_sheet(sprites):
    c = Canvas(1600, 780, "#10151a")
    text(c, "GAME SCALE", 28, 24, "#d0d1b1", 4)
    sizes = {"guardian": 96, "archer": 92, "healer": 96, "swarmer": 64, "runner": 80, "enemy_archer": 80, "armored": 104, "bruiser": 144, "dealer": 152}
    layouts = [(["guardian", "archer", "healer", "swarmer", "runner"], 80, 320), (["enemy_archer", "armored", "bruiser", "dealer"], 430, 720)]
    for names, top, ground in layouts:
        for index, name in enumerate(names):
            x = 20 + index * 316
            size = sizes[name]
            c.rect(x, top, x + 296, ground + 36, "#171b20")
            c.blit(sprites[name], x + (296 - size) // 2, ground - size - 12, target_size=size)
            c.rect(x + 20, ground - 10, x + 276, ground - 8, "#30332f")
            text(c, name.replace("enemy_", "ash "), x + 16, ground + 8, "#b0ba9b", 2)
    return c


def main():
    sprites = {
        "guardian": guardian(), "archer": archer(), "healer": healer(),
        "swarmer": swarmer(), "runner": runner(), "enemy_archer": enemy_archer(),
        "armored": armored(), "bruiser": bruiser(), "dealer": dealer(),
    }
    for name, sprite in sprites.items():
        sprite.save(OUT / f"{name}.png")
        sprite.save(GAME_OUT / f"{name}.png")
    make_sheet(sprites).save(OUT / "roster.png")
    make_sheet(sprites).save(GAME_OUT / "unit_sheet.png")
    make_sheet(sprites, True).save(OUT / "silhouettes.png")
    game_scale_sheet(sprites).save(OUT / "game_scale.png")
    print(f"Saved {len(sprites)} volume-rendered units to {OUT}")


if __name__ == "__main__":
    main()
