"""The detective, from the drawing by Jullien's friend. Same joints and size as
the detective already in the game, so the walk, run and casting moves still fit."""
import sys, math
from kit import *
import people as pp
from people import dk, SHADE, neck, head, hand
OUT = sys.argv[1]
SKIN = 'efd2c5'; HAIR = rgb('8b9e8f'); LIGHT = rgb('b0c2b0'); DEEP = rgb('485a55'); NAVY = rgb('2c3058'); TEAL = rgb('5f98a6'); INKY = rgb('2b2a3a'); SILVER = rgb('d5dbe6'); LINEN = rgb('f7f5f8')

def face():
    s = Sheet('detective_face', 128, SKIN); d = s.d; s.r['all'] = (0, 0, 128, 128)
    for m in (1, -1):
        X = lambda x: round(63.5 + m*x); P = lambda pts, c: d.polygon([(X(x), y) for x, y in pts], fill='#'+c)
        P([(10, 52), (16, 47), (30, 45), (41, 50), (42, 61), (36, 69), (20, 70), (12, 64)], 'eef0f0'); P([(10, 52), (16, 47), (30, 45), (41, 50), (41, 54), (12, 55)], 'a5a8bc')
        cx = 26
        def el(rx, ry, c, cy=58): d.ellipse([X(cx)-rx, cy-ry, X(cx)+rx, cy+ry], fill='#'+c)
        el(11, 13, '3a4440'); el(9, 11, '8d9d86'); d.chord([X(cx)-9, 47, X(cx)+9, 69], 15, 165, fill='#dfe8cc'); el(4, 5, '2a302e')
        P([(8, 50), (14, 45), (28, 41), (42, 45), (54, 48), (49, 54), (45, 58), (40, 51), (28, 47), (14, 50)], '2a2830')            # calm, heavy lid
        P([(45, 57), (51, 56), (44, 64)], '2a2830'); P([(20, 71), (33, 71), (40, 67), (33, 69), (21, 70)], '6a5a60')
        d.line([(X(14), 41), (X(28), 37), (X(42), 40)], fill='#c49a98'); P([(10, 31), (26, 28), (43, 32), (27, 31), (11, 34)], '7d877a')
        d.rectangle([X(cx)-7, 49, X(cx)-3, 53], fill='#ffffff'); d.rectangle([X(cx)+3, 64, X(cx)+4, 65], fill='#ffffff')
        for x in range(25, 45):
            for y in range(76, 84):
                if (x + y) % 2 == 0 and ((x-35)/10)**2 + ((y-80)/4)**2 < 1: d.point((X(x), y), fill='#eab8b0')
    d.polygon([(57, 104), (64, 102), (70, 104), (64, 107)], fill='#c98a8c'); d.line([(56, 104), (71, 104)], fill='#6a3a48')
    # The brim's shadow falls right across one eye, as in the drawing.
    px = s.im.load()
    for y in range(128):
        for x in range(128):
            edge = 24 + max(0, (74 - x))*.95 + (x//5 % 2)
            if y < min(edge, 73): c = px[x, y]; px[x, y] = tuple(int(v*k) for v, k in zip(c, (.50, .40, .60)))
    return s

def run():
    P = [Part('Detective', None), Part('Body', 'Detective', (0, .8, 0)), Part('Head', 'Body', (0, .475, -.005))]
    for side, x in (('Left', -1), ('Right', 1)):
        P += [Part(side+'Leg', 'Body', (.06*x, -.02, 0)), Part(side+'Shin', side+'Leg', (0, -.38, 0)), Part(side+'Arm', 'Body', (.138*x, .375, 0)), Part(side+'Forearm', side+'Arm', (0, -.21, 0))]
    P.append(Part('Coat', 'Body')); J = {p.name: p for p in P}; B, H, K = J['Body'], J['Head'], J['Coat']
    F = face(); C = Sheet('detective_cloth'); d = C.d; T, T2 = '#6fa9b6', '#3d6c80'
    C.area('grain', 0, 0, 16, 16, 'ffffff'); C.area('plain', 0, 0, 16, 16, 'ffffff')
    C.area('coat', 0, 16, 128, 48, '2c3058')                          # wrapped from one front edge round to the other
    for i in (32, 64, 95): d.line([(i, 16), (i, 63)], fill='#1f2244')
    d.rectangle([0, 59, 127, 60], fill=T); d.rectangle([0, 61, 127, 61], fill=T2); d.rectangle([0, 63, 127, 63], fill='#1f2244')
    for i in range(6, 124, 12):                                       # curling braid above the hem
        for a, b in ((0, 55), (1, 54), (2, 54), (3, 53), (4, 53), (5, 53), (6, 53), (7, 54), (8, 54), (9, 55), (10, 56), (11, 56), (4, 55), (5, 55)): d.point((i+a, b), fill=T)
    d.rectangle([0, 16, 1, 63], fill=T); d.rectangle([126, 16, 127, 63], fill=T)
    C.area('brocade', 0, 64, 32, 64, '34323f')                        # lapels: black silk with leaves, roped in teal
    for y in range(66, 124, 12):
        for x in (4, 14):
            o = 6 if x == 14 else 0
            for a, b in ((0, 4), (1, 3), (2, 2), (3, 1), (4, 1), (5, 2), (5, 3), (4, 4), (2, 5), (3, 6), (5, 7), (6, 7), (7, 6), (7, 5), (1, 6), (0, 7)): d.rectangle([x+a, y+o+b, x+a+1, y+o+b], fill='#5d5a70')
    d.rectangle([28, 64, 31, 127], fill=T); d.rectangle([0, 64, 31, 67], fill=T)
    for y in range(64, 128, 3): d.point((29, y), fill=T2); d.point((30, y+1), fill=T2)
    for x in range(0, 32, 3): d.point((x, 65), fill=T2); d.point((x+1, 66), fill=T2)
    C.area('lace', 32, 64, 48, 24, 'f4f2f7')
    for x in range(32, 80, 3): d.line([(x, 64), (x, 79)], fill='#dcd8e6')
    for x in range(32, 80, 4):
        for y in (84,): d.rectangle([x+1, y, x+2, y+1], fill='#a9a6c0')
        d.point((x, 87), fill='#8f8cab'); d.point((x, 83), fill='#ffffff')
    C.area('bow', 80, 64, 48, 32, '74a3ae')
    for x in range(80, 128, 7): d.line([(x, 64), (x, 95)], fill='#5b8896')
    d.rectangle([80, 84, 127, 95], fill='#35505e')                    # dark lace along the ribbon's ends
    for x in range(80, 128, 4): d.rectangle([x, 86, x+1, 87], fill='#8fb6be'); d.rectangle([x+2, 90, x+3, 91], fill='#8fb6be'); d.point((x, 94), fill='#8fb6be')
    C.area('waist', 32, 88, 48, 40, '302e3e')
    for x in range(34, 80, 6): d.line([(x, 88), (x, 127)], fill='#3b394c')
    C.area('hat', 80, 96, 48, 16, '37364f')
    for x in range(80, 128, 12): d.line([(x, 96), (x, 111)], fill='#403f5c')
    C.area('boot', 80, 112, 48, 16, '2f2c3c'); d.rectangle([80, 112, 127, 113], fill=T)
    for x in range(80, 128, 8): d.point((x+2, 118), fill='#d5dbe6'); d.point((x+2, 123), fill='#d5dbe6')
    g = C.rect('grain'); lace = C.rect('lace'); wst = C.rect('waist'); bro = C.rect('brocade'); bow = C.rect('bow'); skin = rgb(SKIN)
    soft = lambda t: mix(WHITE, SHADE, t)

    # Waistcoat, with a point at the front, and three silver clasps.
    B.rings([oval(-.1, .078, .07, .07, 12), oval(-.03, .11, .082, .088, 12), oval(.05, .102, .076, .08, 12)], 'cloth', g, [rgb('3c3a50')]*3)
    B.rings([oval(.01, .108, .086, .084, 12), oval(.1, .096, .08, .076, 12), oval(.24, .114, .096, .086, 12), oval(.36, .118, .088, .084, 12), oval(.43, .07, .058, .06, 12)], 'cloth', wst, [soft(.25), WHITE, WHITE, WHITE, WHITE])
    for m in (-1, 1): B.lock([(m*.03, .05, -.084), (m*.03, .015, -.09), (m*.026, -.018, -.092)], [.03, .024, .003], 'cloth', g, INKY, INKY, depth=.25)
    for y, z in ((.225, -.098), (.165, -.093), (.105, -.086)):
        for m in (-1, 1): B.lock([(0, y, z-.004), (m*.013, y, z-.006), (m*.027, y, z-.002)], [.004, .009, .001], 'cloth', g, SILVER, rgb('8f97ad'), depth=.6)
    # Shirt collar, three falls of lace, and the sapphire brooch.
    neck(B, skin, g)
    B.rings([oval(.415, .062, .06, .06, 10, gap=.12), oval(.475, .052, .054, .055, 10, gap=.2)], 'cloth', g, [dk(LINEN, .3), LINEN], False, closed=False)
    for m in (-1, 1):
        a = B.add([(m*.004, .462, -.066), (m*.056, .478, -.034), (m*.07, .43, -.062), (m*.03, .408, -.092)]); q = [a, a+1, a+2, a+3] if m == -1 else [a+3, a+2, a+1, a]
        B.face(q, [g(.5, .5)]*4, [LINEN]*4, 'cloth')
    for k, (y, w0, w1, h) in enumerate(((.33, .03, .05, .075), (.375, .026, .052, .07), (.425, .014, .045, .07))):
        z = -.106 - .007*k; n = 7
        B.sheet([[((i/(n-1)*2 - 1)*(w0 + (w1-w0)*t) , y - h*t*(1 + .12*(i % 2)), z + .018*(1-t)*(k == 2) - (.013 if i % 2 else 0)*t) for t in (0, .5, 1)] for i in range(n)], 'cloth', lace, lambda u, v: soft(.28*(1-v)), False)
    c = V((0, .432, -.108))
    B.rings([[c + V((math.sin(a)*r*1.05, math.cos(a)*r, z)) for a in [-math.tau*i/8 for i in range(8)]] for r, z in ((.021, .008), (.023, .0), (.016, -.006))], 'cloth', g, [rgb('8f97ad'), SILVER, SILVER], False)
    B.rings([[c + V((math.sin(a)*r*1.05, math.cos(a)*r, z)) for a in [-math.tau*i/6 for i in range(6)]] for r, z in ((.0165, -.005), (.013, -.013), (.005, -.016))], 'cloth', g, [rgb('1c1f8a'), rgb('3a42e0'), rgb('8f9cff')], False, True)
    for m in (-1, 1): B.lock([c + V((m*.012, -.016, 0)), c + V((m*.02, -.032, 0)), c + V((m*.017, -.045, 0))], [.003, .006, .001], 'cloth', g, SILVER, SILVER, depth=.8)

    # The coat: fitted at the waist, open in front, with full skirts to the knee.
    n = 21; cr = lambda y, rx, zf, zb, gap, k=0: oval(y, rx, zf, zb, n, cz=.004, fold=k, gap=gap); co = C.rect('coat')
    R = [cr(-.40, .235, .17, .235, .62, .055), cr(-.24, .2, .15, .19, .5, .045), cr(-.08, .15, .115, .13, .34, .02), cr(.07, .113, .092, .09, .24), cr(.22, .132, .102, .098, .42), cr(.35, .15, .096, .098, .68), cr(.415, .13, .082, .088, .7), cr(.46, .066, .062, .066, .6)]
    K.rings(R, 'cloth', co, [WHITE, WHITE, WHITE, WHITE, WHITE, WHITE, WHITE, soft(.3)], closed=False)
    K.rings([[(x*.97, y + .001, z*.97) for x, y, z in r] for r in R[:4]], 'cloth', g, [rgb('4b7f92'), rgb('3d6c80'), rgb('28405a'), rgb('1a1c38')], closed=False)
    for m in (-1, 1): K.ball((m*.036, .065, .098), .009, 'cloth', g, SILVER, 6)
    # Standing collar and wide lapels, folded back to show the brocade.
    B.rings([oval(.43, .078, .07, .072, 11, gap=.85), oval(.5, .088, .078, .082, 11, gap=.9), oval(.545, .1, .086, .094, 11, gap=1.0)], 'cloth', g, [NAVY, NAVY, NAVY], closed=False)
    B.rings([oval(.538, .1, .086, .094, 11, gap=1.0), oval(.552, .102, .088, .096, 11, gap=1.0)], 'cloth', g, [TEAL, TEAL], False, closed=False)
    side = lambda m, rows: [[V((m*x, y, z)) for x, y, z in row] for row in rows]
    lap = lambda m: side(m, (
        ((.074, .43, -.082), (.074, .35, -.106), (.062, .23, -.112), (.034, .08, -.1)),
        ((.116, .44, -.094), (.112, .34, -.122), (.092, .22, -.122), (.046, .07, -.106)),
        ((.158, .425, -.074), (.152, .33, -.1), (.122, .205, -.106), (.058, .06, -.1))))
    for m in (-1, 1):                                                 # collar wings, stepped back from the lapels
        w = side(m, (((.056, .53, -.056), (.058, .485, -.072), (.07, .425, -.086)), ((.083, .55, -.06), (.088, .495, -.08), (.098, .438, -.098)), ((.11, .54, -.046), (.12, .485, -.066), (.13, .445, -.088))))
        B.sheet(w, 'cloth', bro, lambda u, v: soft(.18*(1-u)), False); B.sheet([[p + V((0, 0, .007)) for p in q] for q in w], 'cloth', g, lambda u, v: NAVY, False)
    for m in (-1, 1):
        L = lap(m); B.sheet(L, 'cloth', bro, lambda u, v: soft(.18*(1-u)), False)
        B.sheet([[p + V((0, 0, .007)) for p in r] for r in L], 'cloth', g, lambda u, v: NAVY, False)
        for k in range(4):                                            # four frogs: a silver button and a loop of cord each side
            y = .375 - k*.077; t = (.43 - y)/.36; ox = m*(.140 - .017*max(0, k-1) - .009*k); z = (-.106, -.116, -.118, -.112)[k]
            b = V((ox, y - .012, z)); e = V((m*(.080 - .008*k), y + .022, -.124))
            for q in (-1, 1):
                mid = b.lerp(e, .5) + V((0, q*.010, -.007)); K2 = B
                K2.lock([b, mid, e], [.0042, .0056, .0035], 'cloth', g, rgb('8cc4cf'), TEAL, depth=1.1, inner=.6)
            B.ball(b + V((0, 0, -.004)), .0085, 'cloth', g, SILVER, 6)
    # Legs: dark breeches in tall boots trimmed with teal.
    bt = C.rect('boot'); boot = rgb('34303f')
    for s, m in (('Left', -1), ('Right', 1)):
        t, k = J[s+'Leg'], J[s+'Shin']
        t.rings([oval(-.39, .046, .047, .05, 8), oval(-.2, .057, .06, .06, 8), oval(0, .06, .066, .066, 8)], 'cloth', g, [rgb('3c3a50'), rgb('454259'), rgb('3c3a50')])
        k.rings([oval(-.12, .05, .05, .055, 8), oval(.0, .046, .047, .047, 8), oval(.025, .04, .04, .04, 8)], 'cloth', g, [rgb('3c3a50')]*3, True, True)
        k.rings([oval(-.385, .042, .125, .055, 8), oval(-.345, .043, .112, .056, 8), oval(-.3, .041, .054, .052, 8)], 'cloth', g, [dk(boot), boot, mix(boot, WHITE, .1)], False)
        k.rings([oval(-.305, .041, .055, .052, 8), oval(-.18, .05, .048, .06, 8), oval(-.04, .057, .057, .06, 8)], 'cloth', bt, [WHITE]*3, False, False)
        k.rings([oval(-.4, .046, .131, .06, 8), oval(-.38, .046, .131, .06, 8)], 'cloth', g, [rgb('1c1a26')]*2, False, True, True)
        # Sleeves, a little full at the shoulder, with brocade cuffs and lace.
        A, E = J[s+'Arm'], J[s+'Forearm']
        A.rings([oval(-.22, .038, .04, .04, 8), oval(-.1, .046, .048, .048, 8), oval(-.03, .054, .054, .054, 8), oval(.02, .046, .046, .046, 8), oval(.045, .02, .02, .02, 8)], 'cloth', g, [dk(NAVY, .4), NAVY, mix(NAVY, WHITE, .07), mix(NAVY, WHITE, .1), NAVY], True, True)
        E.rings([oval(-.13, .037, .04, .04, 8), oval(0, .037, .04, .04, 8), oval(.025, .03, .03, .03, 8)], 'cloth', g, [NAVY, NAVY, NAVY], True, True)
        E.rings([oval(-.185, .049, .052, .052, 8), oval(-.115, .054, .057, .057, 8)], 'cloth', g, [rgb('34323f')]*2, False)
        for y in (-.187, -.119): E.rings([oval(y, .0515, .0545, .0545, 8), oval(y+.01, .0525, .0555, .0555, 8)], 'cloth', g, [TEAL, TEAL], False)
        E.ball((m*.055, -.152, 0), .0075, 'cloth', g, SILVER, 5)
        E.rings([oval(-.218, .05, .052, .052, 10, fold=.12), oval(-.18, .03, .032, .032, 10)], 'cloth', lace, [WHITE, soft(.3)], False)
        hand(E, m, rgb('d3ab9b'), g)                                      # darker than the face, or the sun bleaches them

    # Hair: ash green, parted under the hat, loose at the cheeks and knotted low at one side.
    head(H, skin)
    H.f = [(i, [g(.5, .5)]*len(i), [DEEP]*len(i), 'cloth', sm) if mt == 'face' and uv[0] == (.5, .03) and sum(H.v[k].y for k in i)/len(i) > .13 else (i, uv, c, mt, sm) for i, uv, c, mt, sm in H.f]
    for m in (-1, 1): H.ball((m*.107, .115, .004), (.011, .028, .018), 'cloth', g, dk(skin, .15), 6)
    H.rings([oval(.035, .07, .02, .085, 11, gap=1.25), oval(.09, .108, .06, .112, 11, gap=1.2), oval(.18, .114, .08, .118, 11, gap=1.1), oval(.25, .104, .095, .106, 11, gap=.05)], 'cloth', g, [DEEP, dk(HAIR, .25), HAIR, HAIR], False, closed=False)
    def lk(pts, w, a=HAIR, b=DEEP, out=(0, 0, -1), dp=.5): H.lock(pts, w, 'cloth', g, a, mix(a, b, .55), out=out, depth=dp)
    lk([(-.012, .235, -.108), (.045, .203, -.126), (.088, .15, -.113), (.106, .085, -.1), (.1, .035, -.1)], [.018, .022, .023, .018, .002], LIGHT)      # swept over one temple
    lk([(-.004, .24, -.106), (.03, .222, -.124), (.066, .185, -.12), (.084, .13, -.118)], [.016, .02, .016, .002], HAIR)
    lk([(-.012, .235, -.108), (-.028, .19, -.132), (-.05, .135, -.133), (-.086, .07, -.116), (-.1, .0, -.106), (-.09, -.045, -.108)], [.02, .031, .032, .023, .014, .002], HAIR)
    lk([(-.1, .2, -.06), (-.12, .1, -.065), (-.122, .01, -.06), (-.112, -.07, -.075)], [.024, .024, .018, .002], LIGHT, out=(-1, 0, -.4))
    lk([(.1, .2, -.06), (.121, .1, -.06), (.118, .02, -.055), (.106, -.035, -.07)], [.024, .024, .017, .002], HAIR, out=(1, 0, -.4))
    for a in (-60, -30, 0, 30, 55):                                   # hair drawn back towards the knot
        o = V((math.sin(math.radians(a)), 0, math.cos(math.radians(a))))
        lk([o*.112 + V((0, .22, 0)), o*.128 + V((.01, .13, 0)), V((.09, .06, .105)).lerp(o*.1 + V((0, .04, 0)), .45)], [.034, .036, .014], LIGHT if a % 60 else HAIR, out=o, dp=.3)
    k = V((.092, .06, .098)); H.ball(k, (.062, .06, .056), 'cloth', g, HAIR, 7)
    for i, (dx, dy, dz) in enumerate(((.085, .065, .02), (.11, .012, .0), (.085, -.06, .02), (.02, .08, .045), (.02, -.085, .03))):
        lk([k + V((dx*.15, dy*.15, .02)), k + V((dx*.75, dy*.75 + .015, .025 + dz*.7)), k + V((dx*1.05, dy*1.1 - .015, dz))], [.018, .024, .012], LIGHT if i % 2 else HAIR, out=(dx, dy, .06), dp=.6)
    for a, b in (((.03, .12, .1), (.02, .03, .03)), ((.1, .13, .05), (.01, .03, -.02)), ((.04, .03, .07), (.0, -.03, .01))):      # hair running into the knot, so it isn't loose
        lk([V(a), V(a).lerp(k + V(b), .5) + V((.012, .0, .014)), k + V(b)], [.034, .04, .03], HAIR, out=(.5, 0, 1), dp=.6)
    for dx, dy, dz in ((.12, .005, .0), (.1, -.075, .02), (.055, -.12, .015), (.13, .06, -.01)):      # wisps that got away
        lk([k + V((.02, 0, 0)), k + V((dx*.7, dy*.4 + .02, dz)), k + V((dx, dy, dz - .01))], [.009, .012, .001], LIGHT, out=(0, 0, 1), dp=.5)

    # Top hat, tipped low over one eye, with a silk band and a bow trailing lace.
    ro, pi_, pv = .33, .33, V((-.012, .208, .0))
    def tip(p):
        x, y, z = p; y -= 0
        y1, z1 = y*math.cos(pi_) + z*math.sin(pi_), z*math.cos(pi_) - y*math.sin(pi_)
        return pv + V((x*math.cos(ro) - y1*math.sin(ro), x*math.sin(ro) + y1*math.cos(ro), z1))
    def untip(p):                                                     # the same, backwards
        x, y, z = p - pv; x, y = x*math.cos(ro) + y*math.sin(ro), y*math.cos(ro) - x*math.sin(ro)
        return V((x, y*math.cos(pi_) - z*math.sin(pi_), z*math.cos(pi_) + y*math.sin(pi_)))
    for i, p in enumerate(H.v):                                       # tuck the head and hair up inside the crown
        q = untip(p); far = math.hypot(q.x, q.z)
        if q.y > -.022: f = min(1, .08/max(far, 1e-6)); H.v[i] = tip((q.x*f, min(q.y, .1), q.z*f))
    H.f = [(i, uv, c, 'hair' if mt == 'cloth' else mt, sm) for i, uv, c, mt, sm in H.f]      # takes less of the brim's shadow
    N = 14; hv = lambda y, r, curl=0: [tip((x, yy + curl*abs(x)/r, z)) for x, yy, z in oval(y, r, r*1.04, r*1.06, N)]; ht = C.rect('hat'); felt = rgb('37364f')
    H.rings([hv(-.004, .118), hv(-.006, .165, .008), hv(-.002, .196, .026)], 'cloth', g, [rgb('1f1e30'), rgb('2a2940'), rgb('2a2940')], False)
    H.rings([hv(-.002, .196, .026), hv(.006, .197, .027), hv(.004, .165, .009), hv(.006, .117)], 'cloth', g, [felt, rgb('5a5a7c'), felt, dk(felt, .3)], False)
    H.rings([hv(.004, .118), hv(.055, .1185), hv(.148, .134)], 'cloth', ht, [soft(.2), WHITE, WHITE], True)
    H.rings([hv(.144, .1355), hv(.152, .1355), hv(.154, .128)], 'cloth', g, [rgb('5a5a7c'), rgb('5a5a7c'), felt], False, True)
    H.rings([hv(.007, .121), hv(.056, .1225)], 'cloth', g, [rgb('5f98a6'), rgb('86b9c4')], True)
    q = V((-.126, .034, .03)); W = lambda x, y, z: tip(q + V((x, y, z)))
    blue, pale = rgb('5f98a6'), rgb('86b9c4')                         # the bow: two loops, a knot and two long ends
    H.lock([W(.0, 0, -.01), W(-.032, .036, -.012), W(-.066, .06, .0), W(-.07, .03, .012)], [.012, .034, .042, .016], 'cloth', g, pale, blue, depth=.35)
    H.lock([W(.0, 0, -.012), W(-.036, .0, -.018), W(-.076, -.006, -.004), W(-.078, -.03, .008)], [.012, .03, .034, .012], 'cloth', g, blue, pale, depth=.4)
    H.ball(W(-.004, .002, -.014), (.017, .022, .017), 'cloth', g, rgb('74a3ae'), 6)
    a = W(-.02, -.012, .0)
    for dx, dz, L, wd in ((-.05, .02, .19, .1), (-.015, .035, .235, .085)):
        H.sheet([[a + V((dx*t + (i/4 - .5)*(.025 + wd*t), -L*t - .012*(i % 2)*t, dz*t + (.012 if i % 2 else -.006)*t)) for t in (0, .3, .65, 1)] for i in range(5)], 'cloth', bow, lambda u, v: soft(.2*(1-v)), False)
    F.finish(OUT, .01, 64); C.finish(OUT, .04, 64)
    export(P, {'face': F, 'cloth': C, 'hair': C}, OUT + '/detective.glb')
run()
