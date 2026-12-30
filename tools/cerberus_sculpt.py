"""Cerberus' visual shell. All dimensions follow its existing three articulated heads.

The body is built in metres in the rest pose. The expression, teeth and lips
are drawn in each skull's own fine cells, so even the narrow features survive
the conversion back to that head's moving lattice. Contacts use the old solid.
"""
from types import SimpleNamespace

import numpy as np

from beast_sculpts import (
    BONE, FUR, GLOW_KIND, MOIST, NOSE, SCALE_KIND, _Shape, _around,
    _catmull, _limb_ends, _part_info, _snake_head, _tube,
    cap, ell, smax, smin,
)


def _mix(a, b, weight):
    t = np.clip(weight, 0, 1)[..., None]
    return a * (1 - t) + np.asarray(b) * t


def _head(S, g, info, name, col, kind):
    rot, pos, half = info[name][:3]
    unit = half[0] / 14
    # Work symmetrically on the right half; the faces turn with their bones.
    sub = _around(g, [pos], 24 * unit)
    local = np.stack([sub.X, sub.Y, sub.Z], -1)
    x, y, z = np.moveaxis((local - pos) @ rot / unit, -1, 0)
    x = abs(x)
    h = SimpleNamespace(X=x, Y=y, Z=z)
    lead = name == "beastHead"
    outer = {"beastHead": 0., "headL": 1., "headR": 2.}[name]

    # Sagittal ridge, temples, jaw muscles and swept cheek tufts. Each
    # tuft starts inside the masseter. Keep clear of the neighbouring ears.
    skull = ell(h, (0, 2., -5.), (9.35, 8.9, 11.35))
    temple = ell(h, (5.9, 2.3, -3.3), (4.45, 6.2, 8.4))
    cheek = ell(h, (5.9, -1.45, -2.1), (4.8, 6.25, 7.25))
    skull = smin(smin(skull, temple, 1.3), cheek, 1.2)
    crest = cap(h, (0, 8, -.7), (0, 11.6 if lead else 10.4, -9), 2.75, 1.)
    skull = smin(skull, crest, 1.25)
    mane = cap(h, (7.85, 1.0, .6), (11.75, .9, -7.35), 2.9, .85)
    mane = np.minimum(mane, cap(h, (7.6, -1.25, .3), (11.1, -4.3, -7.4), 3.15, .88))
    mane = np.minimum(mane, cap(h, (6.9, -3.6, -.9), (8.85, -8.6, -6.9), 3.0, .76))
    skull = smin(skull, mane, .75)

    # Triangular swept pinnae with a substantial root, rolled rim and a
    # concave concha. Height and carriage differ across the three heads.
    t = np.clip((y - 6.1) / (10.45 - outer), 0, 1)
    ear_x = x - 6.25 - (2.85 + outer * .85) * t
    ear_z = z + 6.35 + (3.4 + 1.6 * outer) * t
    ear = np.hypot(ear_x, 1.3 * ear_z) - (4.15 - 3.23 * t)
    ear = smax(ear, abs(y - (10.8 - .5 * outer)) - (6.3 - .5 * outer), 1.35)
    concha = (np.hypot(ear_x + .45, .87 * (ear_z - 2.5)) - (3.0 - 2.48 * t))
    concha = smax(concha, 7.5 - y, 1.45)
    ear = smax(ear, -concha, .55)
    skull = smin(skull, ear, 1.3)

    # Raised bridge and two folds above a boxy, tapering muzzle. The broad
    # pads ride up at the corners, exposing the gums. Separate the inclined
    # lower jaw cleanly before adding the teeth.
    bridge = cap(h, (0, 1.45, 1), (0, -1.42, 13.9), 4.58, 3.26)
    pad = ell(h, (2.38, -1.69, 10.7), (3.45, 3.51, 5.55))
    lip = -4.05 - .11 * np.maximum(z - 8, 0) + .75 * np.exp(-((z-6.)/3.3)**2)
    upper = smax(smin(bridge, pad, 1.25), lip - y, .95)
    skull = smin(skull, upper, 1.5)
    for zz in (6., 9.):
        ridge = cap(h, (.1, 4.28 - zz*.207, zz), (3.1, 2.8 - zz*.207, zz-.7), 1.3, 1.13)
        skull = smin(skull, ridge, .6)
    nose = (np.abs(x / 3.39)**3 + abs((y+1.62)/2.2)**3 + abs((z-15.35)/2.3)**3)**(1/3) - 1
    nose *= 2.3
    nostril = cap(h, (1.48, -1.66, 17.45), (2.84, -1.02, 16.95), .92, .72)
    skull = smax(smin(skull, nose, .48), -nostril, .38)

    # Black recessed sockets under heavy angled brows. The inner corners
    # of the eyes are low. Both eyes stay visible from below the centre head.
    lift = .74 if lead else .22
    brow = cap(h, (2.25, 5.32+lift, 5.22), (8.05, 7.85+lift, .55), 1.8, 2.05)
    skull = smin(skull, brow, 1.1)
    horizontal = (x - 6.42) * .80 - (z - 3.36) * .60
    depth = (z - 3.36) * .80 + (x - 6.42) * .60
    eyelid = y - 4.08 - lift - .32 * horizontal
    socket = (np.sqrt((horizontal/3.95)**2 + (depth/2.6)**2 + (eyelid/2.05)**2) - 1) * 2.05
    skull = smax(skull, -socket, .42)
    eye = np.sqrt((horizontal/2.42)**2 + ((depth+1.15)/1.66)**2 + (eyelid/1.06)**2) - 1
    skull = np.minimum(skull, eye)
    # A continuous throat and dark palate back the gape. A single wedge
    # between the rami forms the chin; its top carries the tongue.
    chin = (np.sqrt((x/4.45)**2 + ((y+8.0+.30*z)/2.45)**2 +
                    ((z-7.6)/9.15)**2) - 1) * 2.45
    chin = smin(chin, ell(h, (0, -11.6, 12.6), (4.25, 2.2, 3.25)), 1.)
    lower = cap(h, (4.25, -3.8, -2.4), (2.6, -10.65, 11.75), 3.36, 1.85)
    jaw = smin(chin, lower, 1.65)
    skull = smin(skull, jaw, .85)
    throat = ell(h, (0, -5.35, 4.5), (4.3, 2.75, 6.7))
    skull = smax(skull, -throat, .8)
    tongue = (np.sqrt((x/2.25)**2 + ((y+7.06+.25*z)/1.73)**2 +
                      ((z-6)/7.5)**2) - 1) * 1.73
    skull = smin(skull, tongue, .48)

    # Isolated tips can vanish during resampling. Every root is buried in
    # its own gum, and the two curved canines occupy different depth rows.
    canine = cap(h, (4.05, -2.9, 12.25), (4.5, -6.58, 12.0), 1.53, 1.12)
    canine = np.minimum(canine, cap(h, (4.5, -6.58, 12.), (4.03, -9.25, 10.9), 1.12, .67))
    teeth = np.minimum(canine, cap(h, (1.4, -3., 14.1), (1.34, -5.8, 13.96), 1.17, .66))
    for zz, length in ((8.45, 1.98), (5.62, 1.65)):
        teeth = np.minimum(teeth, cap(h, (4.08, -2.25, zz), (4.14, -3.23-length, zz-.5), 1.16, .78))
    fang = cap(h, (2.8, -11.25, 13.36), (2.89, -7.54, 13.95), 1.42, .77)
    face = np.minimum(skull, np.minimum(teeth, fang))
    # Paint follows the sculpt instead of world-space noise. The left hound
    # has silver points, the centre a burnt-orange blaze, the right a dark mask.
    accent = {"headL": [192, 161, 119], "headR": [158, 85, 49],
              "beastHead": [193, 88, 42]}[name]
    fur = _mix(np.array([48., 37., 38.]), [88, 58, 47], (y+5)/16)
    stripe = abs(x - (3.2 if name == "headL" else .0))
    width = 3.5 if lead else 1.7
    fur = _mix(fur, accent, (width+.5-stripe) * np.clip((z+8)/10, 0, 1) * (y > 2))
    fur = _mix(fur, [30, 24, 29], .8 - .4 * (ear + t))
    fur = _mix(fur, [136, 65, 44], (1.45 - concha) * (ear_z > -.2) * (ear < .55))
    fur = _mix(fur, [119, 74, 51], (.65 - .55*mane) * np.clip((x-7)/4, 0, 1))
    fur = _mix(fur, accent, .84 - .7*brow)
    fur = _mix(fur, [24, 18, 23], (1.8 - socket) * (brow > .15))
    fur = _mix(fur, np.array(accent)*.81, np.clip((z-1)/6, 0, 1) * np.clip((1.2-y)/2, 0, 1))
    fur = _mix(fur, [52, 32, 30], np.clip((z-5)/6, 0, 1) * np.clip((4.-x)/2, 0, 1) * (y > -.4))
    fur = _mix(fur, [123, 78, 51], (1.0 - jaw) * (y < -8.15-.32*z))
    k = np.full(sub.shape, FUR, np.uint8)

    def paint(where, rgb, code):
        fur[where] = rgb
        k[where] = code

    paint((nose < .45) & (z > 13.45), [37, 30, 33], NOSE)
    paint((nostril < .65) & (z > 15), [10, 8, 10], NOSE)
    # Dark leather rims read as lips in profile against a bright sky.
    paint((y < lip+1.83) & (z > 2) & (jaw > .1), [62, 33, 28], NOSE)
    paint((jaw < .7) & (y > -8.6-.25*z) & (z > 2.), [70, 35, 30], NOSE)
    paint((throat < 1.) | ((y < lip+.55) & (jaw > .3) & (x < 4.1) & (z > 2)), [81, 27, 25], NOSE)
    paint((tongue < .32) & (y > -7.1-.25*z), [136, 51, 44], NOSE)
    paint((tongue < .55) & (x < .56) & (y > -7.1-.25*z), [102, 33, 28], NOSE)
    # Allow for the emissive material. A brighter core inside the amber
    # rim leaves a readable eyelid instead of a uniform white spot.
    iris = (eye < .16) & (depth > -2)
    paint(iris, [119, 53, 12], GLOW_KIND)
    paint(iris & (abs(horizontal) < 1.2) & (abs(eyelid) < .76), [171, 74, 15], GLOW_KIND)
    enamel = (teeth < .25) & (y < lip+.05) & (skull > -.4)
    paint(enamel & ((z >= 9.5) | (y > -6.)), [225, 197, 145], BONE)
    paint((fang < .3) & (y > -10.48) & (skull > -.4), [202, 169, 117], BONE)
    use = (face * unit <= S.d[sub.sl]) & (face <= .6)
    col[sub.sl][use] = fur[use] / 255
    kind[sub.sl][use] = k[use]
    S.add(face * unit, .035, sub)


def enamel(name, coords, kd, rgb):
    """Finish each tooth on the moving head lattice, after world sampling.

    The same two rows face the viewer on every upper fang, even on the
    oblique side heads. A dark gum meets a wide root, then the glint slips
    back to the single tip as the tooth curves towards the throat.
    """
    x, y, z = coords.T
    side = abs(x + .5 - 14)
    bone = kd == BONE
    # Keep the little teeth recessed and shaded. Bright singles on the
    # angled incisors can otherwise read as floating dots under the nose.
    rgb[bone] = (108, 76, 54)
    rgb[bone & (z <= 26) & (y <= 9)] = (145, 111, 78)
    rgb[bone & (side < 2.)] = (91, 58, 43)
    canine = (side >= 3.) & (side < 5.) & (y >= 5) & (y <= 9) & (z == 29)
    canine |= (side >= 3.) & (side < 5.) & (y >= 6) & (y <= 9) & (z == 30)
    canine |= (side == 4.5) & (y == 4) & (z == 28)
    kd[canine] = BONE
    rgb[canine] = (187, 156, 116)
    rgb[canine & (y == 9)] = (150, 112, 78)
    rgb[canine & (y <= 5)] = (201, 178, 138)
    # The lower canines are shorter. Keep their smoothed roots below
    # the lip dark, and the enamel at the tip just below the upper pair.
    lower = bone & (y <= 6) & (z >= 31)
    rgb[lower] = (142, 105, 76)
    rgb[lower & (y >= 5)] = (186, 154, 112)


def jaw_mask(name, cells):
    """Only the chin, tongue and lower canine move on the existing bite hinge."""
    _, y, z = cells[:, :3].T + .5
    paint = cells[:, 8]
    enamel = ((paint >> 24) & 63) == BONE
    # Lower canines sit in front of the upper pair. Include the one
    # overlapping depth row only below the level of the upper canines.
    lower = (y < 7.) & ((z > 31.) | ((z > 30.) & (y < 5.)))
    return (z >= 18) & np.where(enamel, lower, y < 9.4 - .226 * (z - 18))


def _legs(S, g, info, ground, col, kind):
    """Muscled forequarters, high tucked hocks, four splayed toes on each paw."""
    for side in ("L", "R"):
        for end in ("F", "B"):
            name = "leg" + end + side
            fore = end == "F"
            x, _, z = info[name][3]
            knee = info[name+"Lo"][3]
            sub = _around(g, [(x, ground, z), (x, 2., z)], .59)
            if fore:
                # Scapula, forward point of the shoulder, elbow and carpus.
                shoulder = (x*1.06, 1.45, z+.025)
                elbow = (x*1.16, 1.032, z-.104)
                wrist = (x*1.04, ground+.297, z+.021)
                leg = cap(sub, (x, 1.95, z-.24), shoulder, .267, .269)
                leg = smin(leg, cap(sub, shoulder, elbow, .237, .214), .11)
                leg = smin(leg, cap(sub, elbow, wrist, .192, .131), .08)
                flexor = cap(sub, (x*1.34, 1.214, z-.023), (x*1.24, knee[1], z+.066), .131, .095)
                leg = smin(leg, flexor, .066)
            else:
                thigh = (x*.88, 1.61, z+.115)
                stifle = (x*1.09, .995, z+.16)
                hock = (x*1.04, .605, z-.127)
                wrist = (x, ground+.268, z-.061)
                leg = ell(sub, thigh, (.296, .435, .39))
                leg = smin(leg, cap(sub, thigh, stifle, .276, .193), .124)
                leg = smin(leg, cap(sub, stifle, hock, .188, .14), .09)
                leg = smin(leg, cap(sub, hock, wrist, .144, .118), .065)
            S.add(leg, .12, sub)
            # The split between the pads runs almost to the ground. The
            # dark horn comes out of each pad, curling down at the tip.
            px, _, pz = wrist
            foot = ell(sub, (px, ground+.111, pz+.018), (.209, .134, .196))
            for i in (-1.5, -.5, .5, 1.5):
                tz = pz + (.193 if abs(i) < 1. else .14)
                tx = px + .111*i
                toe = ell(sub, (tx, ground+.089, tz), (.076, .099, .127))
                foot = smin(foot, toe, .021)
                claw = cap(sub, (tx, ground+.113, tz+.06), (tx+i*.013, ground+.066, tz+.16), .049, .029)
                foot = np.minimum(foot, claw)
                tip = (claw < .01) & (sub.Z > tz+.096)
                col[sub.sl][tip] = np.array([137, 103, 75])/255
                kind[sub.sl][tip] = BONE
            S.add(np.maximum(foot, ground - sub.Y), .056, sub)


def _mantle(S, g, info, col):
    """Layered hackles that follow the bases of the three articulated necks."""
    for name, head in (("neckM", "beastHead"), ("neckL", "headL"), ("neckR", "headR")):
        axis = info[head][0][:, 2]
        start = info[name][3]
        joint = info[head][3]
        root = start - np.array([.18 * start[0], .225, .16])
        nape = joint + axis * .174
        sub = _around(g, [root, nape], .59)
        arch = .47*root + .53*nape + np.array([0., .11, -.056])
        neck = smin(cap(sub, root, arch, .312, .302), cap(sub, arch, nape, .30, .254), .09)
        S.add(neck, .115, sub)

    # Broad overlapping locks. Their tips rake towards the withers or hang
    # back over the shoulders. No isolated fibres, even at the coarsest LOD.
    sub = _around(g, [(0., 2.09, .735), (0., 2.46, 1.3)], 1.178)
    h = SimpleNamespace(X=abs(sub.X), Y=sub.Y, Z=sub.Z)
    for a, b, base, tip in (
        ((.07, 2.36, 1.21), (.08, 2.71, .72), .218, .052),
        ((.32, 2.32, 1.09), (.37, 2.619, .63), .221, .054),
        ((.58, 2.39, 1.17), (.79, 2.60, .765), .203, .049),
        ((.72, 2.38, 1.23), (1.01, 2.35, .89), .198, .057),
        ((.707, 2.32, 1.24), (.942, 2.094, .92), .196, .052),
        ((.566, 2.22, 1.19), (.791, 1.883, .925), .196, .046),
        ((.633, 2.28, 1.36), (.793, 1.981, 1.166), .175, .046),
        ((.422, 2.235, 1.28), (.553, 1.93, 1.212), .173, .045),
        ((.215, 2.273, 1.32), (.255, 1.91, 1.264), .162, .039),
        ((.0, 2.278, 1.36), (.0, 1.984, 1.355), .154, .043),
        ((.478, 1.83, .744), (.664, 1.477, .517), .156, .047),
        ((.304, 1.805, 1.), (.292, 1.413, 1.12), .164, .053),
        ((.085, 1.744, 1.069), (.042, 1.306, 1.056), .179, .05),
    ):
        lock = cap(h, a, b, base, tip)
        exposed = (lock < .025) & (lock < S.d[sub.sl]+.014)
        run = np.array(b)-a
        t = ((h.X-a[0])*run[0] + (h.Y-a[1])*run[1] + (h.Z-a[2])*run[2]) / (run@run)
        tint = _mix(np.array([69., 46., 36.]), [172, 79, 40], (t[exposed]-.09)*1.14)
        col[sub.sl][exposed] = tint/255
        S.add(lock, .038, sub)
    for i in range(5):
        z = .565 - .214*i
        tuft = cap(h, (.016, 2.245, z), (.049, 2.517 - .034*i, z-.21), .147, .037)
        S.add(tuft, .057, sub)


def _collar(S, g, col, kind):
    """A heavy bronze-edged gorget fitted to the breast, below the moving jaws."""
    sub = _around(g, [(0, 1.90, 1.18)], .71)
    x, y, z = abs(sub.X), sub.Y, sub.Z
    # Extrude from the actual chest contour so there is no floating ring.
    surface = S.d[sub.sl]
    # Keep it on the chest below the three independently bending necks.
    drape = y - 1.658 - .334*x
    diamond = abs(y-1.624) + 1.35*x
    band = np.maximum(abs(drape) - .095, x-.521)
    shape = np.minimum(band, diamond-.213)
    relief = np.where(diamond < .217, .066, .044)
    relief += .024 * (abs(drape) > .054) * (diamond > .217)
    relief += .033 * (diamond < .127)
    plate = np.maximum.reduce([shape, surface - relief, -surface-.061, .934-z, z-1.307])
    show = (plate < .006) & (surface > -.016)
    col[sub.sl][show] = np.array([66, 56, 51])/255
    kind[sub.sl][show] = 3
    rim = show & np.where(diamond < .222, diamond > .132, abs(drape) > .051)
    col[sub.sl][rim] = np.array([181, 125, 61])/255
    kind[sub.sl][rim] = 4
    centre = show & (diamond < .096)
    col[sub.sl][centre] = np.array([214, 148, 69])/255
    kind[sub.sl][centre] = 4
    studs = show & (np.minimum(abs(x-.268), abs(x-.455)) + .43*abs(drape) < .054)
    col[sub.sl][studs] = np.array([205, 155, 91])/255
    kind[sub.sl][studs] = 4
    S.add(plate, 0., sub)


def _tail(S, g, info, col, kind):
    # Keep the existing serpent in the tail's own envelope and exact pose.
    ta, tb = _limb_ends(info, "tail")
    u = (tb-ta)/np.linalg.norm(tb-ta)
    rt = float(info["tail"][2][0])*.6
    half = np.array([rt*1.3, rt*1.05, rt*1.8])
    fwd = u + [0., .18, 0.]
    fwd /= np.linalg.norm(fwd)
    hc = tb-u*half[2]*1.35
    end = hc-fwd*half[2]*.55
    side = np.array([1., 0., 0.])
    pts = _catmull([ta+u*.03, ta+(end-ta)*.36+side*.045, ta+(end-ta)*.72-side*.045, end], .05)
    _tube(S, g, pts, np.linspace(1.25*rt, .8*rt, len(pts)), 1., .05, key="serpent")
    up = np.cross(fwd, side)
    if up[1] < 0:
        up = -up
    _snake_head(S, g, np.stack([side, up, fwd], axis=1), hc, half, .3, "snake")
    for key, rgb, k in (("serpent", [45, 54, 48], SCALE_KIND), ("snake", [48, 60, 51], SCALE_KIND),
                        ("snake_mouth", [95, 21, 22], MOIST), ("tooth", [208, 179, 123], BONE),
                        ("snake_eye", [247, 120, 13], GLOW_KIND)):
        zone = S.on(key, .4*g.cell)
        col[zone] = np.array(rgb)/255
        kind[zone] = k


def sculpt(sp, g):
    """Rest-pose drawing only. Keep all positions and damage parents on the original rig."""
    info = _part_info(sp)
    ground = min(float(p[1][1] - p[2][1]) for n, p in info.items() if n.endswith("Lo"))
    S = _Shape(g)
    # War-hound proportions: deep ribcage, tucked loins and a high croup.
    S.add(ell(g, (0, 1.709, .488), (.52, .652, .736)))
    S.add(ell(g, (0, 1.848, -.133), (.408, .463, .751)), .20)
    S.add(ell(g, (0, 1.803, -.785), (.48, .54, .506)), .194)
    kind = np.full(g.shape, FUR, np.uint8)
    col = _mix(np.array([51., 39., 41.]), [93, 56, 40], (2.095-g.Y)*.94)
    col = _mix(col, [159, 79, 42], np.clip((1.041-g.Y)*1.95, 0, 1)*np.clip((g.Y-ground)*2.65, 0, 1))
    col = _mix(col, [48, 36, 34], (ground+.32-g.Y)*3.6).astype(np.float32)/255
    _legs(S, g, info, ground, col, kind)
    _mantle(S, g, info, col)
    _collar(S, g, col, kind)
    _tail(S, g, info, col, kind)
    for name in ("beastHead", "headL", "headR"):
        _head(S, g, info, name, col, kind)
    return S.d, col, kind
