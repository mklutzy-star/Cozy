import sys; from kit import *
OUT = sys.argv[1]
SHADE = rgb('6a4a80')      # shadows lean violet, as in the pictures Jullien sent
def dk(c, t=.45): return mix(c, tuple(a*b for a, b in zip(c, SHADE)), t)

def joints(who):
    P = [Part(who, None), Part('Body', who, (0, .8, 0)), Part('Head', 'Body', (0, .475, -.005))]
    for side, x in (('Left', -1), ('Right', 1)):
        P += [Part(side+'Leg', 'Body', (.06*x, -.02, 0)), Part(side+'Shin', side+'Leg', (0, -.38, 0)),
              Part(side+'Arm', 'Body', (.128*x, .375, 0)), Part(side+'Forearm', side+'Arm', (.0, -.21, 0))]
    return P, {p.name: p for p in P}

def face_sheet(name, skin, iris, iris_low, dark, lip, shadow, brow, pupil, freckles=False, sharp=0, blush='d8787a'):
    s = Sheet(name, 128, skin); d = s.d; s.r['all'] = (0, 0, 128, 128)
    # Shadow the fringe throws on the forehead, with a stepped edge.
    for x in range(128): d.line([(x, 0), (x, 29 + (x//6 % 3)*2)], fill='#'+shadow)
    for m in (-1, 1):
        X = lambda x: round(63.5 + m*x)
        P = lambda pts, c: d.polygon([(X(x), y) for x, y in pts], fill='#'+c)
        P([(10, 48), (15, 44), (30, 42), (41, 46), (43, 60), (36, 70), (21, 71), (12, 64)], 'efe4e4')          # white
        P([(10, 48), (15, 44), (30, 42), (41, 46), (42, 51), (12, 52)], 'a994b4')                              # lid shadow
        cx = 25
        def el(rx, ry, c, cy=57): d.ellipse([X(cx)-rx, cy-ry, X(cx)+rx, cy+ry], fill='#'+c)
        el(11, 14, dark); el(9, 12, iris)
        d.chord([X(cx)-9, 45, X(cx)+9, 69], 20, 160, fill='#'+iris_low)
        if pupil == 'slit': el(3, 9, dark)
        else: el(6, 8, dark); el(4, 6, iris_low); el(2, 3, dark)
        P([(7, 52), (12, 42), (28, 36), (43, 38), (58, 29-sharp), (52, 46), (46, 55), (40, 48), (28, 45), (15, 48)], dark)   # lash wedge
        P([(45, 53), (52, 51), (44, 61)], dark); P([(18, 72), (34, 72), (40, 67), (34, 70), (20, 71)], dark)
        P([(9, 34+sharp), (13, 29+sharp), (30, 26), (44, 29), (30, 30), (14, 35+sharp)], brow)
        d.rectangle([X(cx)-7, 48, X(cx)-3, 53], fill='#ffffff'); d.rectangle([X(cx)+3, 63, X(cx)+4, 64], fill='#ffffff')
        for x in range(24, 46):                                                                                 # dithered blush
            for y in range(75, 85):
                if (x + y) % 2 == 0 and ((x-35)/11)**2 + ((y-80)/5)**2 < 1: d.point((X(x), y), fill='#'+blush)
    if freckles:
        for x, y in ((50, 76), (45, 80), (54, 81), (77, 76), (82, 80), (73, 81), (40, 77), (87, 77)): d.rectangle([x, y, x+1, y], fill='#b0603f')
    d.polygon([(53, 104), (60, 102), (64, 103), (68, 102), (75, 104), (68, 107), (59, 107)], fill='#'+lip); d.line([(52, 104), (76, 104)], fill='#'+dark)
    return s

def head(p, skin):
    """Eight flat planes round, so the jaw and cheeks catch the light in blocks."""
    def r(y, w, f, b): return [(w*.0, y, b), (w*.72, y, b*.75), (w, y, b*.1), (w*.93, y, f*.45), (w*.6, y, f), (0, y, f*1.05), (-w*.6, y, f), (-w*.93, y, f*.45), (-w, y, b*.1), (-w*.72, y, b*.75)]
    R = [r(.0, .036, -.088, -.03), r(.045, .076, -.1, .03), r(.095, .1, -.106, .075), r(.17, .104, -.106, .1), r(.235, .092, -.09, .09), r(.275, .05, -.045, .05)]
    base = p.add([q for a in R for q in a]); n = 10
    uv = lambda i: ((p.v[i].x/.224 + .5), min(max(p.v[i].y/.224, .01), .99))
    tint = lambda i, k: mix(WHITE, SHADE, [.35, .12, 0, 0, 0, 0][(i-base)//n] + (0 if 3 <= k <= 7 else .22))
    for a in range(5):
        for k in range(n):
            q = [base+a*n+k, base+a*n+(k+1) % n, base+(a+1)*n+(k+1) % n, base+(a+1)*n+k]
            side = 0 if 4 <= k <= 5 else .12 if k in (3, 6) else .3
            low = [.42, .12, 0, 0, 0][a]
            p.face(q, [uv(i) for i in q] if 3 <= k <= 6 else [(.5, .03)]*4, [mix(WHITE, SHADE, max(side, low))]*4, 'face')
    q = [base+k for k in reversed(range(n))]; p.face(q, [(.5, .03)]*n, [mix(WHITE, SHADE, .75)]*n, 'face')
    # Nose: a small wedge, lit warm on one side and dark beneath.
    b = p.add([(0, .108, -.109), (-.013, .071, -.108), (.013, .071, -.108), (0, .074, -.13)]); s = (.5, .4)
    for idx, c in (((0, 2, 3), mix(WHITE, rgb('ffb08a'), .5)), ((0, 3, 1), mix(WHITE, rgb('e08870'), .6)), ((1, 3, 2), mix(WHITE, rgb('5a2840'), .85))):
        p.face([b+i for i in idx], [s]*3, [c]*3, 'face')

def neck(p, col, g): p.rings([oval(.40, .055, .05, .05, 8), oval(.45, .04, .038, .042, 8), oval(.53, .038, .034, .042, 8, cz=.0)], 'cloth', g, [col, dk(col, .5), dk(col, .8)])

def hand(p, m, col, g, grip=False):
    """Palm, four fingers and a thumb. m is -1 on the left. The palm faces the body."""
    y = -.2; c2 = dk(col, .35)
    p.rings([[(x*.013 + m*0, y-.07, z*.036) for x, z in ((0, 1), (1, .8), (1, -.8), (0, -1), (-1, -.8), (-1, .8))],
             [(x*.017, y, z*.022) for x, z in ((0, 1), (1, .8), (1, -.8), (0, -1), (-1, -.8), (-1, .8))]], 'cloth', g, [col, c2], False, True, True)
    for k, L in enumerate((.05, .062, .066, .054)):
        z = .027 - k*.018; a = V((0, y-.066, z)); w = [.0095, .0095, .005]
        if grip: pts = [a, a + V((-m*.028, -.018, 0)), a + V((-m*.045, .008, 0))]
        else: pts = [a, a + V((-m*.004, -L*.55, (z-.0)*.12)), a + V((-m*.012, -L, z*.1))]
        p.lock(pts, w, 'cloth', g, col, c2, out=(m, 0, 0) if not grip else (0, 0, 1), depth=.9, inner=.9)
    p.lock([(-m*.004, y-.012, -.022), (-m*.012, y-.045, -.05), (-m*.02, y-.074, -.054)], [.012, .011, .005], 'cloth', g, col, c2, out=(m, 0, 0), depth=.8, inner=.8)

def leg(P, J, thigh, stock, boot, sole, g, gs, tall):
    for s in ('Left', 'Right'):
        t = J[s+'Leg']; t.rings([oval(-.39, .046, .046, .048, 8), oval(-.2, .055, .058, .058, 8), oval(0, .062, .066, .066, 8)], 'cloth', gs, [stock, stock, dk(thigh)])
        k = J[s+'Shin']; k.rings([oval(-.33, .036, .036, .04, 8), oval(-.18, .046, .042, .055, 8), oval(.02, .045, .046, .046, 8)], 'cloth', gs, [dk(stock), stock, stock])
        k.rings([oval(-.385, .043, .125, .055, 8), oval(-.345, .044, .115, .056, 8), oval(-.3, .042, .055, .052, 8), oval(tall, .057, .054, .062, 8)], 'cloth', g, [dk(boot), boot, boot, mix(boot, WHITE, .12)], False, True)
        k.rings([oval(-.4, .047, .132, .06, 8), oval(-.38, .047, .132, .06, 8)], 'cloth', g, [sole, sole], False, True, True)
        k.rings([oval(-.4, .03, -.02, .058, 4), oval(-.37, .03, -.02, .058, 4)], 'cloth', g, [sole, sole], False)

# ---------------------------------------------------------------- the herring lass
def lass():
    P, J = joints('HerringLass'); B, H = J['Body'], J['Head']
    F = face_sheet('herring_lass_face', 'f2b79c', '2fa39a', '8fe0c0', '2a1222', 'b23a48', 'b06a72', '6e2a1c', 'slit', True)
    C = Sheet('herring_lass_cloth'); d = C.d
    C.area('grain', 0, 0, 16, 16, 'ffffff')
    x, y, w, h = C.area('skirt', 0, 16, 128, 40, '2b3560')
    for i in range(0, 128, 8): d.rectangle([i, 16, i+1, 55], fill='#232a4e')
    for i in range(0, 128, 8):                                          # a woven wave along the hem
        for a, b in ((0, 47), (1, 46), (2, 45), (3, 45), (4, 46), (5, 47), (6, 48), (7, 48)): d.rectangle([i+a, b, i+a, b+1], fill='#d9b679')
        d.rectangle([i+3, 49, i+4, 50], fill='#d9b679')
    d.rectangle([0, 53, 127, 54], fill='#d9b679')
    C.area('petti', 0, 56, 128, 12, 'c22b34')
    for i in range(0, 128, 4): d.rectangle([i, 56, i, 67], fill='#8e1a30')
    d.rectangle([0, 64, 127, 65], fill='#f0d2b0')
    C.area('apron', 0, 68, 32, 60, 'e6d9c6')
    for i in range(0, 32, 5): d.rectangle([i, 68, i+1, 127], fill='#7f8fb4')
    d.rectangle([0, 122, 31, 123], fill='#5b6a96'); d.rectangle([19, 88, 28, 97], fill='#b8a58c'); d.rectangle([20, 89, 27, 96], fill='#cdbca4')
    C.area('shawl', 32, 68, 64, 30, 'c9762c')
    for i in range(32, 96, 8): d.rectangle([i, 68, i+1, 97], fill='#8f3a26')
    for j in range(68, 98, 8): d.rectangle([32, j, 95, j+1], fill='#8f3a26')
    for i in range(36, 96, 8): d.line([(i, 68), (i, 97)], fill='#f0b862')
    d.rectangle([32, 95, 95, 97], fill='#f0c878')
    C.area('bonnet', 96, 68, 32, 30, 'b9a2d2')
    for j in range(68, 98, 4):
        for i in range(96, 128, 4): d.point((i + (j//4 % 2)*2, j+1), fill='#6b4a94'); d.point((i+1 + (j//4 % 2)*2, j+2), fill='#fff0f8')
    C.area('weave', 32, 98, 64, 30, 'b58446')
    for j in range(98, 128, 4):
        for i in range(32, 96, 4): d.rectangle([i, j, i+3, j+1] if (i//4+j//4) % 2 else [i, j+2, i+1, j+3], fill='#7a4c28')
    C.area('lining', 96, 98, 32, 14, 'f7eee6')
    for i in range(96, 128, 4): d.line([(i, 98), (i, 111)], fill='#d8c6d6')
    C.area('fish', 96, 112, 32, 16, 'dfe8ec'); d.rectangle([96, 112, 127, 117], fill='#3d6a8c'); d.rectangle([96, 118, 127, 119], fill='#86b0bf'); d.rectangle([121, 117, 123, 119], fill='#101020')
    g = C.rect('grain'); skin = rgb('f2b79c'); red = rgb('b9482c'); redd = rgb('6a1c30'); navy = rgb('35406e'); lin_ = rgb('f3e6dc')
    # Hips, bodice with a pointed hem, and brass buttons.
    B.rings([oval(.03, .112, .09, .088, 12), oval(.1, .092, .078, .076, 12), oval(.22, .112, .1, .085, 12), oval(.33, .122, .095, .085, 12), oval(.42, .07, .055, .06, 12)], 'cloth', g, [dk(navy), navy, navy, navy, dk(navy)])
    # Skirt over a red petticoat. The pleats show in the outline.
    n = 20; sk = C.rect('skirt'); f = lambda y, r, k=0: oval(y, r, r*.92, r*1.06, n, fold=k)
    B.rings([f(-.55, .315, .045), f(-.42, .29, .04), f(-.2, .235, .03), f(-.02, .17, .02), f(.07, .118, .01), f(.1, .096)], 'cloth', sk, [mix(WHITE, SHADE, .15), WHITE, WHITE, WHITE, mix(WHITE, SHADE, .3), mix(WHITE, SHADE, .5)])
    B.rings([f(-.655, .3, .06), f(-.6, .285, .05), f(-.5, .265, .04)], 'cloth', C.rect('petti'), [WHITE, WHITE, mix(WHITE, SHADE, .7)])
    # Apron, hanging in front of the skirt and tied with a big bow behind.
    ap = [[(x*(.075 + .075*t) , .1 - .55*t, -(.09 + .222*t**.8)*math.sqrt(max(0, 1-(x*.42)**2)) - .008) for t in (0, .12, .35, .65, 1)] for x in (-1, -.5, 0, .5, 1)]
    B.sheet(ap, 'cloth', C.rect('apron'), lambda u, v: mix(WHITE, SHADE, .3*(1-v)**3 + .08*(abs(u-.5)*2)))
    B.rings([oval(.085, .1, .092, .086, 12), oval(.12, .097, .09, .084, 12)], 'cloth', C.rect('lining'), [WHITE, WHITE])
    for m in (-1, 1):
        B.lock([(0, .1, .09), (m*.08, .15, .17), (m*.16, .1, .17)], [.012, .05, .042], 'cloth', C.rect('lining'), lin_, WHITE, out=(0, 0, 1), depth=.35)
        B.lock([(0, .1, .11), (m*.045, -.03, .215), (m*.075, -.24, .3)], [.014, .026, .034], 'cloth', C.rect('lining'), lin_, WHITE, out=(0, .4, 1), depth=.2)
    for k in range(3): B.ball((0, .17 + k*.045, -.092 - .006*(k == 1)), .0085, 'cloth', g, rgb('f2c659'), 5)
    # Shawl: over the shoulders, crossing at the chest, with a point down the back.
    sh = C.rect('shawl'); n = 15
    def sr(y, rx, zf, zb, gap, dip): 
        r = oval(y, rx, zf, zb, n, gap=gap); return [(x, yy - dip*math.exp(-(x/.09)**2)*(z > 0), z) for x, yy, z in r]
    B.rings([sr(.23, .205, .135, .15, .75, .17), sr(.31, .19, .125, .135, .55, .07), sr(.385, .15, .105, .11, .38, .02), sr(.44, .075, .068, .07, .3, 0), sr(.475, .062, .056, .062, .35, 0)], 'cloth', sh, [WHITE, WHITE, WHITE, mix(WHITE, SHADE, .15), WHITE], closed=False)
    for m in (-1, 1):
        B.lock([(m*.075, .43, -.066), (m*.075, .34, -.112), (m*.01, .24, -.122), (-m*.07, .13, -.1)], [.03, .055, .045, .02], 'cloth', sh, WHITE, WHITE, depth=.28)
        for k in range(5):                                             # fringe
            a = .95 + k*.42; x, z = m*math.sin(math.pi - a)*.205, -math.cos(math.pi-a)*0 + (math.cos(math.pi - a)*(.135 if a < 1.57 else .15))
            B.lock([(x, .235, z), (x*1.06, .18, z*1.06)], [.014, 0], 'cloth', g, rgb('f0c878'), rgb('c9762c'), out=(m, 0, .01), depth=.4)
    neck(B, skin, g); head(H, skin)
    leg(P, J, navy, rgb('4a4a66'), rgb('5a3528'), rgb('2a1a20'), g, g, -.12)
    for s, m in (('Left', -1), ('Right', 1)):                          # full sleeves pushed up over bare forearms
        A, E = J[s+'Arm'], J[s+'Forearm']
        A.rings([oval(-.235, .042, .042, .042, 8), oval(-.2, .074, .074, .074, 8), oval(-.1, .078, .076, .078, 8), oval(-.01, .062, .058, .06, 8), oval(.03, .03, .03, .03, 8)], 'cloth', g, [dk(navy, .8), dk(navy, .3), mix(navy, WHITE, .1), mix(navy, WHITE, .14), navy], False, True)
        E.rings([oval(-.035, .05, .05, .05, 8), oval(.0, .054, .054, .054, 8), oval(.02, .044, .044, .044, 8)], 'cloth', C.rect('lining'), [WHITE, WHITE, WHITE], False)
        E.rings([oval(-.205, .021, .025, .025, 7), oval(-.09, .033, .034, .036, 7), oval(.02, .034, .036, .036, 7)], 'cloth', g, [mix(skin, rgb('ff8a70'), .25), skin, dk(skin)])
        hand(E, m, mix(skin, rgb('ff8a70'), .15), g)
    # Hair: a heavy fringe, side locks and two thick plaits.
    H.rings([oval(.17, .112, .098, .112, 12), oval(.24, .102, .098, .104, 12), oval(.292, .055, .055, .06, 12)], 'cloth', g, [dk(red), red, red], False, True)
    for k, (x, w, y) in enumerate(((-.078, .021, .135), (-.047, .023, .155), (-.012, .026, .148), (.026, .022, .16), (.058, .022, .15), (.085, .017, .128))):
        H.lock([(x*.75, .262, -.082), (x, .215, -.117), (x*1.1 + .004, y, -.12)], [w*.8, w*1.1, .003], 'cloth', g, mix(red, rgb('ffb060'), .3*(k % 2)), mix(red, redd, .35), depth=.5)
    for m in (-1, 1):
        H.lock([(m*.1, .225, -.06), (m*.116, .13, -.085), (m*.106, .045, -.092), (m*.09, .0, -.1)], [.028, .03, .024, .002], 'cloth', g, red, redd, out=(m*.8, 0, -1), depth=.5)
        for k in range(8):                                             # plaits built from stacked, tilted blocks
            t = k/7; c = V((m*(.108 + .012*math.sin(t*3)), .035 - t*.36, -.068 - .085*math.sin(min(1, t*1.4)*1.57)))
            o = m*(.011 if k % 2 else -.011); r = .029 - .006*t
            H.lock([c + V((o - .5*o, .036, 0)), c + V((o, .004, 0)), c + V((o*.2, -.034, 0))], [r*.6, r, r*.5], 'cloth', g, mix(red, rgb('ffb060'), .22*(k % 2)), mix(red, redd, .45), depth=.85, inner=.85)
        e = V((m*.109, -.345, -.153)); H.ball(e, .021, 'cloth', g, rgb('3f7fb8'), 6)
        for q in (-1, 1): H.lock([e, e + V((q*.034, .018, -.006)), e + V((q*.058, .004, -.004))], [.006, .02, .018], 'cloth', g, rgb('3f7fb8'), rgb('6fb0d8'), depth=.3)
        H.lock([e, e + V((0, -.04, 0)), e + V((0, -.085, .004))], [.014, .026, .002], 'cloth', g, red, rgb('ffb060'), depth=.8, inner=.8)
    # Staithes bonnet: corded crown, a deep stiff poke round the face and a flap down the neck.
    bo, li = C.rect('bonnet'), C.rect('lining')
    def hood(z, r, up, bot=-.015):                                     # arch round the face, chin side to chin side
        return [(math.sin(a)*r*1.02, .145 + math.cos(a)*r*up if math.cos(a) > -.35 else bot + .0, z) for a in [math.radians(-118 + 236*k/12) for k in range(13)]]
    rows = [hood(-.175, .185, 1.05, .04), hood(-.12, .158, 1.03, .045), hood(-.055, .138, 1.12, .04), hood(.04, .136, 1.18, .03), hood(.105, .108, 1.05, .04), hood(.14, .05, .9, .11)]
    B0 = lambda R, rc, c, fl: H.sheet([list(r) for r in (zip(*R))] if fl else R, 'cloth', rc, c)
    B0(rows, bo, lambda u, v: mix(WHITE, SHADE, .1 + .25*abs(v-.5)), False)
    B0([[(x*.985, y - .005, z + .002) for x, y, z in r] for r in rows[:3]], li, lambda u, v: mix(WHITE, SHADE, .55*u), False)
    B0([rows[-1], [(x*.3, .145 + (y-.145)*.3, .15) for x, y, z in rows[-1]]], bo, lambda u, v: mix(WHITE, SHADE, .3), False)
    for a in range(1, 4):                                              # raised cords
        R0, z = rows[a], rows[a][0][2]
        for k in range(1, 11): H.lock([R0[k], R0[k+1]], [.009, .009], 'cloth', li, WHITE, WHITE, out=(R0[k][0], R0[k][1] - .145, 0), depth=1.0)
    fr = [[(x*(1.07 if k % 2 else .98), .145 + (y-.145)*(1.09 if k % 2 else .98), z - .03) for k, (x, y, z) in enumerate(rows[0])], rows[0]]
    B0(fr, li, lambda u, v: WHITE, False)
    flap = [[(m*(.075 + .065*t), .15 - .3*t, .148 + .015*t - .06*m*m*(1-t*.6)) for t in (0, .35, .7, 1)] for m in (-1, -.5, 0, .5, 1)]
    H.sheet(flap, 'cloth', bo, lambda u, v: mix(WHITE, SHADE, .3*(1-v)))
    H.sheet([[(x, y - .001, z) for x, y, z in (r[-1], (r[-1][0]*1.12, r[-1][1] - .035, r[-1][2] + .012))] for r in flap], 'cloth', li, lambda u, v: WHITE)
    # Creel of herring, carried on the hip. Its own part, so it can be put down.
    K = Part('Creel', 'Body', (-.265, .02, -.02)); P.append(K); we = C.rect('weave'); q = lambda y, r: oval(y, r*.86, r*1.15, r*1.15, 10)
    K.rings([q(-.11, .085), q(-.04, .115), q(.05, .13)], 'cloth', we, [mix(WHITE, SHADE, .5), WHITE, WHITE], False, False, True)
    K.rings([q(.045, .138), q(.075, .14)], 'cloth', we, [WHITE, WHITE], False); K.rings([q(.03, .12), q(.075, .14)], 'cloth', g, [rgb('3a2430'), rgb('8a5a34')], False, bottom=False)
    K.rings([q(.029, .02), q(.03, .125)], 'cloth', g, [rgb('2a1c30')]*2, False)
    fi = C.rect('fish'); fu = lambda u, v: fi(v, u)
    for k, (a, l) in enumerate(((.2, .5), (1.3, .35), (2.3, .45), (3.4, .3), (4.4, .5), (5.4, .4))):
        o = V((math.sin(a)*.045, .04, math.cos(a)*.06)); dr = V((math.sin(a)*l, 1, math.cos(a)*l)).normalized(); up = V((math.cos(a), 0, -math.sin(a)))
        K.lock([o + dr*.125, o + dr*.085, o + dr*.02, o - dr*.03], [.006, .024, .026, .01], 'cloth', fu, WHITE, WHITE, out=up, depth=.6, inner=.6)
    F.finish(OUT, .012, 48); C.finish(OUT, .045, 64)
    export(P, {'face': F, 'cloth': C}, OUT + '/herring_lass.glb')

# ---------------------------------------------------------------- the moth lamplighter
def moth():
    P, J = joints('MothLamplighter'); B, H = J['Body'], J['Head']
    F = face_sheet('moth_lamplighter_face', 'e6cfd6', 'f0982a', 'ffe27a', '1c1030', '7a3560', '8a70a4', '1d2a40', 'ring', False, 3, 'c08ab4')
    C = Sheet('moth_lamplighter_cloth'); d = C.d
    C.area('grain', 0, 0, 16, 16, 'ffffff'); C.area('coat', 0, 16, 128, 34, '5a2a5c')
    for i in range(0, 128, 16): d.rectangle([i, 16, i, 49], fill='#46204c')
    for i in range(0, 128, 8):
        d.rectangle([i+1, 43, i+5, 43], fill='#e0a850'); d.rectangle([i+3, 40, i+3, 42], fill='#e0a850'); d.point((i+2, 41), fill='#e0a850'); d.point((i+4, 41), fill='#e0a850')
    d.rectangle([0, 46, 127, 47], fill='#e0a850')
    C.area('stripe', 0, 50, 64, 30, 'e8d8d0')
    for j in range(50, 80, 6): d.rectangle([0, j, 63, j+2], fill='#3c2450')
    C.area('waist', 64, 50, 32, 30, 'd8b48c')
    for j in range(50, 80, 5):
        for i in range(64, 96, 5): d.point((i+2, j+2), fill='#8a4a58'); d.point((i+(j % 2), j), fill='#f4deb0')
    C.area('felt', 0, 80, 64, 24, '2c2444')
    for i in range(0, 64, 11): d.rectangle([i, 80, i, 103], fill='#4c3f6c')
    d.rectangle([0, 100, 63, 101], fill='#e0a850')
    # Wings: from the emperor moth of the moors, with its eyespots and banded edge.
    W = Sheet('moth_lamplighter_wings'); w = W.d
    def wing(name, y0, base, mid, pale, edge, blush, cx, cy, r):
        W.area(name, 0, y0, 128, 64, base)
        for y in range(64):
            for x in range(128):
                wav = math.sin(y*.42)*3 + math.sin(y*.17)*2; X = x + wav; c = base
                if X < 24: c = mid
                elif X < 28: c = pale
                elif 78 < X < 82: c = mid
                elif 85 < X < 88: c = blush
                elif 88 <= X < 101: c = pale
                elif 101 <= X < 105: c = blush
                elif X >= 105: c = edge
                if 116 < x < 119 and y % 8 < 5: c = pale
                if c == base and (x*3 + y*5) % 11 == 0: c = mid
                if x > 24 and abs((y - 32)/(x) - round((y - 32)/x*4)/4)*x < .5 and x < 100: c = mid
                W.im.putpixel((x, y0+y), tuple(int(c[i:i+2], 16) for i in (0, 2, 4)))
        for k, c in ((1, '1c1030'), (.84, 'f0b040'), (.66, '1c1030'), (.36, '6a88c0'), (.2, 'fff4e0')):
            w.ellipse([cx - r*k, y0+cy - r*k*1.05, cx + r*k, y0+cy + r*k*1.05], fill='#'+c)
    wing('fore', 0, 'a8909c', '6a4a68', 'f0dcc8', '4a3050', 'c84a68', 56, 30, 15); wing('hind', 64, 'd89a5c', '8a4a4c', 'f4dcb8', '4a3050', 'c84a58', 58, 30, 14)
    G = Sheet('moth_lamplighter_glow', 16, 'ffb43c'); G.r['all'] = (0, 0, 16, 16); G.d.rectangle([5, 0, 10, 15], fill='#ffe9a0'); G.d.rectangle([7, 0, 8, 15], fill='#fffbe6')
    g, gl = C.rect('grain'), G.rect('all'); skin = rgb('e6cfd6'); plum = rgb('5e2c60'); ink = rgb('1f4a5c'); inkd = rgb('141a34'); brass = rgb('e0a850'); fur = rgb('fbeedd'); glove = rgb('2a2040'); amber = rgb('f0982a')
    co, wa = C.rect('coat'), C.rect('waist')
    B.rings([oval(-.09, .1, .085, .09, 12), oval(.0, .115, .088, .09, 12), oval(.1, .09, .074, .074, 12)], 'cloth', g, [dk(glove), glove, glove])
    B.rings([oval(.07, .094, .08, .078, 12), oval(.12, .09, .078, .076, 12), oval(.24, .108, .094, .086, 12), oval(.36, .122, .09, .085, 12), oval(.43, .07, .055, .06, 12)], 'cloth', g, [dk(plum), plum, plum, mix(plum, WHITE, .06), plum])
    # Waistcoat front and buttons in two rows.
    vs = [[(x*wd, y, -z*math.sqrt(1 - (x*.45)**2) - .006) for y, wd, z in ((.41, .035, .062), (.33, .05, .1), (.22, .048, .1), (.12, .038, .083), (.03, .012, .1))] for x in (-1, -.35, .35, 1)]
    B.sheet(vs, 'cloth', wa, lambda u, v: mix(WHITE, SHADE, .15))
    for k in range(3):
        for m in (-1, 1): B.ball((m*(.026 - .003*k), .27 - k*.055, -.106 + k*.007), .0085, 'cloth', g, brass, 5)
    # Coat skirt: split at the front, wide and pleated.
    n = 19; cr = lambda y, r, gp, k=0: oval(y, r, r*.9, r*1.1, n, fold=k, gap=gp)
    for off, c in ((0, WHITE), (-.008, None)):
        R = [cr(-.33, .285+off, .42, .06), cr(-.2, .24+off, .34, .05), cr(-.05, .178+off, .24, .03), cr(.05, .12+off, .14, .01), cr(.105, .094+off, .1)]
        if c: B.rings(R, 'cloth', co, [WHITE, WHITE, WHITE, WHITE, mix(WHITE, SHADE, .35)], closed=False)
        else: B.rings(R, 'cloth', g, [rgb('b8465a'), rgb('9a3450'), rgb('5c2040'), rgb('2a1030'), rgb('2a1030')], closed=False)
    B.rings([oval(.085, .1, .088, .086, 12), oval(.12, .098, .086, .084, 12)], 'cloth', g, [glove, glove]); B.lock([(0, .13, -.092), (0, .102, -.096), (0, .075, -.092)], [.012, .02, .012], 'cloth', g, brass, brass, depth=.4)
    neck(B, skin, g); head(H, skin)
    leg(P, J, glove, WHITE, rgb('3a2438'), rgb('1a1020'), g, C.rect('stripe'), -.13)
    for s, m in (('Left', -1), ('Right', 1)):
        k = J[s+'Shin']; k.lock([(0, -.36, -.11), (0, -.345, -.16), (0, -.3, -.185)], [.032, .02, .002], 'cloth', g, rgb('3a2438'), brass, out=(0, 1, 0), depth=.6)   # curled toe
        J[s+'Leg'].rings([oval(-.3, .06, .06, .06, 8), oval(-.24, .098, .096, .1, 8), oval(-.1, .095, .1, .1, 8), oval(.0, .06, .07, .07, 8)], 'cloth', g, [dk(glove), rgb('40305e'), rgb('40305e'), glove], False)
        A, E = J[s+'Arm'], J[s+'Forearm']
        A.rings([oval(-.21, .044, .044, .044, 8), oval(-.15, .056, .056, .056, 8), oval(-.06, .068, .066, .068, 8), oval(.01, .062, .058, .06, 8), oval(.04, .03, .03, .03, 8)], 'cloth', g, [dk(plum, .6), plum, mix(plum, WHITE, .06), mix(plum, WHITE, .1), plum], False, True)
        E.rings([oval(-.17, .03, .03, .03, 8), oval(-.14, .082, .08, .084, 8), oval(-.07, .082, .08, .084, 8), oval(.02, .046, .046, .046, 8)], 'cloth', g, [dk(plum, .9), dk(plum, .25), mix(plum, WHITE, .08), plum], False, True)
        E.rings([oval(-.2, .032, .034, .034, 8), oval(-.165, .038, .04, .04, 8)], 'cloth', g, [brass, brass], False, True, True)
        hand(E, m, glove, g, grip=(m == 1))
        # Wings, each pair on its own joint at the spine so it can flutter.
        Q = Part(s+'Wing', 'Body', (m*.03, .33, .1)); P.append(Q)
        def grid(root, tip, sc, bend):
            G_ = []
            for i in range(6):
                u = i/5; row = []
                for j in range(6):
                    v = j/5; a = V(root[0]).lerp(V(root[1]), v); b = V(tip[0]).lerp(V(tip[1]), v)
                    b += V((m*sc*math.sin(v*math.pi)*1.0 + (m*.022 if j % 2 else 0)*(0 < j < 5), 0, 0)); q = a.lerp(b, u)
                    q.z += bend*math.sin(u*2.4) - .10*u*u*(1 - v) + .02*math.sin(v*6.28)*u; q.y += .05*math.sin(u*math.pi)*(1 - v); row.append(q)
                G_.append(row if m == 1 else row)
            return G_
        up = lambda a: V((m*a[0], a[1], a[2]))
        Q.sheet(grid((up((0, -.08, .0)), up((0, -.22, .0))), (up((.3, -.18, .1)), up((.12, -.74, .12))), .08, .07), 'wings', W.rect('hind'), lambda u, v: mix(WHITE, SHADE, .45*(1-u)**2))
        Q.sheet(grid((up((0, .09, -.03)), up((0, -.12, .0))), (up((.5, .1, .06)), up((.33, -.34, .1))), .05, .05), 'wings', W.rect('fore'), lambda u, v: mix(WHITE, SHADE, .4*(1-u)**2))
    # Fur ruff, two rows of blocky tufts.
    for row, (y, r, L, N) in enumerate(((.445, .062, .115, 13), (.475, .05, .085, 11))):
        for k in range(N):
            a = math.tau*(k + .5*row)/N; o = V((math.sin(a), 0, math.cos(a)*.86)); q = 1 + .12*(k % 2)
            B.lock([V((0, y, 0)) + o*r*.7, V((0, y + .008, 0)) + o*(r + L*.45), V((0, y - .055*q, 0)) + o*(r + L*q)], [.02, .034, .004], 'cloth', g, dk(fur, .5), mix(fur, rgb('d8b48c'), .25*(k % 2)), out=(0, 1, 0), depth=.7)
    # Ink-dark hair: blunt fringe, two long front locks tipped with amber, short at the back.
    H.rings([oval(.17, .113, .1, .113, 12), oval(.24, .104, .1, .105, 12), oval(.29, .06, .058, .06, 12)], 'cloth', g, [ink, ink, ink], False, True)
    H.rings([oval(.0, .124, .06, .118, 11, gap=1.15), oval(.07, .132, .07, .13, 11, gap=1.1), oval(.19, .115, .08, .116, 11, gap=1.0)], 'cloth', g, [inkd, ink, ink], False, closed=False)
    for k, (x, y) in enumerate(((-.083, .148), (-.05, .158), (-.017, .163), (.017, .163), (.05, .158), (.083, .148))):
        b = H.add([(x-.0165, .262, -.09), (x+.0165, .262, -.09), (x-.0165, .215, -.119 + abs(x)*.12), (x+.0165, .215, -.119 + abs(x)*.12), (x-.0145, y, -.12 + abs(x)*.12), (x+.0145, y - .004*(k % 2), -.12 + abs(x)*.12), (x-.0145, y, -.1 + abs(x)*.1), (x+.0145, y, -.1 + abs(x)*.1)])
        c = mix(ink, rgb('4a90a0'), .3*(k % 2)); u = [g(.5, .5)]*4
        H.face([b+1, b, b+2, b+3], u, [c]*4, 'cloth'); H.face([b+3, b+2, b+4, b+5], u, [c, c, inkd, inkd], 'cloth'); H.face([b+5, b+4, b+6, b+7], u, [inkd]*4, 'cloth')
    for m in (-1, 1):
        H.lock([(m*.104, .235, -.055), (m*.124, .12, -.082), (m*.128, .0, -.098), (m*.106, -.13, -.13), (m*.098, -.19, -.135)], [.026, .034, .034, .026, .002], 'cloth', g, ink, mix(ink, inkd, .3), out=(m*.7, 0, -1), depth=.5)
        H.lock([(m*.112, -.09, -.128), (m*.104, -.145, -.14), (m*.099, -.205, -.142)], [.02, .024, .002], 'cloth', g, rgb('a85a34'), amber, out=(m*.5, 0, -1), depth=.6)
        H.lock([(m*.108, .16, .04), (m*.145, .06, .05), (m*.17, -.02, .035)], [.04, .04, .002], 'cloth', g, ink, inkd, out=(m, 0, .3), depth=.5)
        # Feathered antennae sweep up from under the hat.
        rib = [V((m*.095, .235, -.1)), V((m*.16, .33, -.135)), V((m*.235, .4, -.14)), V((m*.31, .425, -.12))]
        for a, b, r0, r1 in zip(rib, rib[1:], (.007, .006, .005), (.006, .005, .003)): H.tube(a, b, r0, r1, 'cloth', g, brass, brass, 4)
        for k in range(9):
            t = .12 + k*.105; i = min(int(t*3), 2); c = rib[i].lerp(rib[i+1], t*3 - i); dr = (rib[i+1] - rib[i]).normalized(); no = V((-dr.y, dr.x, 0)); L = .07*math.sin(.5 + t*2.2)
            for q in (-1, 1): H.lock([c, c + no*q*L + dr*L*.55], [.012, .001], 'cloth', g, rgb('8a5a5c'), rgb('f4dcb8'), depth=.4)
    # The hat is the roof of a street lamp, with a small live flame behind glass.
    N = 6; hx = lambda y, r: oval(y, r, r, r, N, cz=.005); fe = C.rect('felt'); lift = lambda R, dx, dz: [[(x + (y-.24)*dx, y + x*.06, z + (y-.24)*dz) for x, y, z in r] for r in R]
    H.rings(lift([hx(.232, .176), hx(.246, .176), hx(.285, .105), hx(.335, .062)], .05, .1), 'cloth', fe, [mix(WHITE, SHADE, .3), WHITE, WHITE, WHITE], False)
    H.rings(lift([hx(.231, .09), hx(.232, .176)], .05, .1), 'cloth', g, [inkd, rgb('4a3560')], False)
    H.rings(lift([hx(.333, .066), hx(.345, .066)], .05, .1), 'cloth', g, [brass]*2, False, True)
    H.rings(lift([hx(.345, .042), hx(.415, .054)], .05, .1), 'glow', gl, [WHITE]*2, False)
    for k in range(6):
        a = math.tau*k/6; o = lambda y, r: V(lift([[(math.sin(a)*r, y, math.cos(a)*r + .005)]], .05, .1)[0][0]); H.tube(o(.343, .045), o(.417, .058), .0045, .0045, 'cloth', g, brass, brass, 4, caps=False)
    H.rings(lift([hx(.412, .072), hx(.422, .072), hx(.45, .03), hx(.462, .012)], .05, .1), 'cloth', fe, [WHITE]*4, False, True, True); H.ball(V(lift([[(0, .475, .005)]], .05, .1)[0][0]), .014, 'cloth', g, brass, 6)
    # Lighting pole, held in the right hand.
    K = Part('Pole', 'RightForearm', (-.022, -.275, 0)); P.append(K); wood = rgb('7a4a34')
    K.tube((0, -.66, 0), (0, 1.22, 0), .0125, .0105, 'cloth', g, dk(wood), wood, 6, True)
    for y in (-.64, -.1, .1, 1.08): K.tube((0, y, 0), (0, y+.03, 0), .017, .017, 'cloth', g, brass, brass, 6)
    K.lock([(0, 1.13, 0), (.045, 1.16, 0), (.066, 1.21, 0), (.05, 1.25, 0)], [.01, .011, .01, .002], 'cloth', g, brass, brass, depth=.8, inner=.8)
    K.rings([hx2 for hx2 in (oval(1.2, .018, .018, .018, 6), oval(1.235, .036, .036, .036, 6))], 'cloth', g, [brass]*2, False, True)
    K.rings([oval(1.235, .024, .024, .024, 6), oval(1.27, .032, .032, .032, 6), oval(1.33, .006, .006, .006, 6)], 'glow', gl, [WHITE]*3, False, True)
    for k in range(3):
        a = math.tau*k/3; K.tube((math.sin(a)*.034, 1.232, math.cos(a)*.034), (math.sin(a)*.03, 1.32, math.cos(a)*.03), .004, .004, 'cloth', g, brass, brass, 4)
    K.rings([oval(1.315, .042, .042, .042, 6), oval(1.35, .006, .006, .006, 6)], 'cloth', g, [brass, brass], False, True, True)
    F.finish(OUT, .012, 48); C.finish(OUT, .045, 64); W.finish(OUT, .035, 48); G.finish(OUT, 0, 8)
    export(P, {'face': F, 'cloth': C, 'wings': W, 'glow': G}, OUT + '/moth_lamplighter.glb', ('glow',))
if __name__ == "__main__": lass(); moth()
