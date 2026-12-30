"""Paint the dragon on its rest pose, then bake RGB for both voxel sizes.

No texture projection at runtime. Paired parts share the same pattern, and
each sample stays on the cell that owns it through posing and damage.
"""
import base64
import numpy as np
from beast_sculpts import quat_m


def ramp(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t*t*(3-2*t)


def blend(a, b, t):
    w = np.asarray(t)[..., None]
    return np.asarray(a) * (1-w) + np.asarray(b) * w


def scales(pigment, across, along, strength=1.0):
    """Staggered, overlapping shields. Row boundaries bow round each scale.
    Work in scale widths and row pitches so the pattern can follow each limb."""
    # The scalloped join between two rows is shared by both rows.
    across = across + .045*np.sin(1.72*along + .65*across)
    row = np.floor(along)
    bow = .43
    wave = bow * np.sin(np.pi*(across + .5*row))**2
    row -= (along-row < wave)
    u = across + .5*row
    dx = 2*np.abs(u - np.round(u))
    seam = bow * np.sin(np.pi*u)**2
    height = (along - row - seam) / (1 + bow - 2*seam)
    # Deep red under the lip, warm bevel immediately above it.
    lip = ramp(.48, .84, height) * ramp(1.06, .84, height)
    shadow = ramp(.38, .045, height)
    variation = np.sin(2.8*np.round(u) + 4.3*row)
    # Recess at the sides closes the outline of each plate.
    edge = ramp(.60, 1, dx)
    lip *= 1 - .75*edge
    value = 1.025 + .03*variation - .24*shadow - .17*edge - .055*dx + .12*lip
    raised = pigment * value[:, None] + lip[:, None] * [10, 10, 3]
    return blend(pigment, raised, strength)


def scutes(pigment, center, rows, width):
    """Overlapping throat plates narrowing towards each jaw hinge."""
    r = center / width
    line = (rows - .37*r**1.6) % 1
    crest = ramp(.48, .84, line) * ramp(1.04, .84, line)
    shade = .22*r + .61*ramp(.34, .02, line) + .28*ramp(.78, 1., r)
    plate = blend([196, 127, 63], [88, 37, 26], np.clip(shade, 0, 1))
    plate += crest[:, None] * [23, 29, 18]
    border = blend([66, 23, 25], plate, ramp(1., .8, r))
    return blend(pigment, border, ramp(1.18, .95, r))


def trunk(x, y, z):
    # Body in fine cells from its centre, +z at the chest.
    angle = np.arctan2(np.abs(x), y)
    mantle = ramp(1.72, .32, angle)
    red = blend([153, 47, 31], [65, 21, 32], mantle)
    # Copper-edged shoulder plates, fading into the flanks.
    stripe = ((z - 10 + 7*np.sin(angle)) / 10) % 1
    shoulder = ramp(-5, 16, z) * ramp(39, 29, z) * ramp(1.95, .86, angle)
    red = blend(red, [169, 69, 36], shoulder*ramp(.36, .78, stripe)*ramp(1.04, .78, stripe))
    red = scales(red, angle*2.60 + .09*np.sin(z*.21), -z/6.7 + .48*np.sin(angle*2))
    bib = np.maximum(-y, .95*(z-20) - .46*y)
    plate = scutes(red, np.abs(x), (z+y*.47)/7.6, 9.8)
    return blend(red, plate, ramp(7., 15., bib))


def neck(x, y, z):
    # The neck curves towards its nape between the shoulders and the skull.
    z = z + 2.8*np.cos(np.clip(y/48, -.5, .5)*np.pi)
    around = np.arctan2(np.abs(x), -z)
    red = blend([160, 46, 27], [63, 19, 35], ramp(2.1, .4, around))
    red = scales(red, around*1.46, -y/5.88+.4*np.sin(around*2.0))
    # Paired copper accents, with a dark channel alongside the gold plates.
    side = np.abs(around-2.24+.1*np.cos(.19*y))
    edge = ramp(.19, .04, side)*ramp(23, 13, y)
    red = blend(red, [189, 80, 31], edge*.76)
    width = np.clip(7.6-.082*y, 5.7, 10)
    plate = scutes(red, np.abs(x), (y-1)/7., width)
    return blend(red, plate, ramp(2.5, 6.5, z))


def head(x, y, z):
    # Head coordinates are measured from the corner of its 28 x 24 x 48 grid.
    side = np.abs(x-14)
    skin = blend([159, 48, 30], [74, 19, 33], ramp(11, 20, y))
    skin = scales(skin, y/6.0 + .04*side, -z/5.8, .46-.22*ramp(24, 42, z))
    # A narrow umber lip and warm plates on the underside of the mandible.
    chin = ramp(7, 3, y)*ramp(10, 22, z)
    skin = blend(skin, [190, 99, 47], chin*ramp(3, 0, y))
    skin = blend(skin, [67, 17, 25], ramp(11, 9, y)*ramp(7, 9, y)*ramp(18, 29, z))
    # Two swept cheek plates lead into the dark almond-shaped socket.
    sweep = (y-10.5) + .43*(z-18)
    cheek = ramp(6, 12, z)*ramp(24, 17, z)*ramp(4, 8, side)
    for offset in (0., 3.6):
        dist = sweep - offset
        skin = blend(skin, [76, 22, 29], cheek*ramp(1.6, .32, np.abs(dist)))
        accent = [180, 67, 31] if offset == 0 else [202, 94, 39]
        skin = blend(skin, accent, cheek*ramp(1.7, .4, np.abs(dist+1.4)))
    sweep = y-15+.30*(z-21.5)
    eye = np.hypot(sweep/2.5, (z-21.5)/6.2)
    outer = ramp(3.2, 6.2, side)
    skin = blend(skin, [47, 14, 23], outer*ramp(1.35, .68, eye))
    brow = ramp(10, 16, z)*ramp(30, 24, z)*outer
    skin = blend(skin, [213, 100, 39], brow*ramp(1.75, .25, np.abs(sweep-2.45)))
    # A shield down the nose bridge, with two dark flared nostrils.
    bridge = ramp(15, 18, y+.10*(z-24)) * ramp(17, 22, z)
    skin = blend(skin, [176, 64, 33], bridge*ramp(4.5, 2, side))
    nostril = np.hypot((z-46.5)/2.1, (y-12.5)/1.55)
    return blend(skin, [55, 16, 20], ramp(1.25, .55, nostril)*ramp(1, 3, side))


def wing(x, z):
    """Use the wrist and fingertips from beast_sculpts._wing in local cells."""
    wrist = np.array([35., 43.])
    tips = np.array([[0, 38], [83, 40], [78, 20.5], [61.5, 4.2], [35, -1.3], [0, 5.5]])
    v = np.stack([x, z], axis=1) - wrist
    length = np.linalg.norm(v, axis=1)
    # Curved radial folds radiate from the wrist. Keep the rim darker.
    angle = np.arctan2(-v[:, 1], v[:, 0])
    folds = .5+.5*np.cos(37*angle + .092*length)
    glow = ramp(3, 23, length) * ramp(49, 38, length)
    skin = blend([109, 29, 36], [180, 66, 35], glow*(.69+.31*folds))
    border = np.full_like(x, 1e3)
    for a, b in zip(tips[2:-1], tips[3:]):
        d = b-a
        center = (a+b)*.5 + .6*np.array([-d[1], d[0]])
        dist = np.hypot(x-center[0], z-center[1]) - np.hypot(.5,.6)*np.linalg.norm(d)
        border = np.minimum(border, dist)
    skin = blend(skin, [64, 18, 29], ramp(5, .6, border))
    # A broad leading spar and four fingers, tapering towards the scallops.
    ribs = np.full_like(x, 1e3)
    for i, ray in enumerate(tips[:-1]-wrist):
        t = np.clip(v @ ray / (ray @ ray), 0, 1)
        dist = np.linalg.norm(v - t[:, None]*ray, axis=1)
        width = 3.9 if i == 0 else (3.2 if i == 1 else 2.8) - 1.6*t
        ribs = np.minimum(ribs, dist/width)
    skin = blend(skin, [185, 74, 37], .72*ramp(.68, .16, np.abs(ribs-1.38)))
    spar = blend([82, 24, 30], [42, 16, 28], ramp(.02, .95, ribs))
    return blend(skin, spar, ramp(1.38, .74, ribs))


def paint(name, uvw, rig):
    """One rest-space coat across overlapping shoulders, neck and hip cells."""
    part = rig[name]
    unit = .0275*part['scale'] / 2
    xyz = uvw - part['grid']
    world = xyz @ quat_m(part['rot']).T * unit + part['pos']
    x, y, z = ((world - rig['beastBody']['pos']) / unit).T
    base = trunk(x, y, z)
    if name.startswith('wing'):
        reach = 80 - uvw[:, 0] if name == 'wingL' else uvw[:, 0]
        return blend(base, wing(reach, uvw[:, 2]), ramp(2, 12, reach))
    if name.startswith('horn'):
        h = uvw[:, 1]
        horn = blend([87, 45, 30], [224, 184, 115], ramp(-1, 25, h))
        ring = (h*.21 + .12*np.sin(xyz[:, 2]*.62)) % 1
        return horn * (1 - .26*ramp(.39, .03, ring)*ramp(26, 16, h))[:, None]
    if name.startswith('leg'):
        lx, ly, lz = xyz.T
        angle = np.arctan2(np.abs(lx), lz)
        hide = blend([63, 23, 29], [147, 44, 29], ramp(.18, 1.33, world[:, 1]))
        hide = scales(hide, angle*1.12, -y/5.4 + .12*np.sin(lz*.5), .33*ramp(.12, .96, world[:, 1]))
        return blend(hide, base, ramp(1.2, 1.9, world[:, 1]))
    if name.startswith('tail'):
        tx, ty, tz = ((world-rig['tail']['pos']) @ quat_m(rig['tail']['rot'])/unit).T
        angle = np.arctan2(np.abs(tx), ty)
        hide = blend([143, 39, 27], [58, 17, 31], ramp(1.97, .3, angle))
        tail = scales(hide, angle*1.32, -tz/5.2 + .32*np.cos(angle*2), .32 + .58*ramp(-34, 10, tz))
        return blend(tail, base, ramp(13, 28, tz))
    nx, ny, nz = ((world-rig['neck']['pos']) @ quat_m(rig['neck']['rot'])/unit).T
    base = blend(base, neck(nx, ny, nz), ramp(-31, -17, ny))
    if name == 'beastHead':
        face = head(*uvw.T)
        return blend(base, face, ramp(3, 12, uvw[:, 2]+.48*uvw[:, 1]))
    return base


def bake(parts, species):
    """Store RGB only. Do not change the unpainted look or the material bits."""
    rig = {p['name']: p for p in species['parts']}
    for name, part in parts.items():
        cells = np.asarray(part['cells']).reshape(-1, 9)
        fine = paint(name, cells[:, :3]+.5, rig)
        kinds = (cells[:, 8] >> 24) & 63
        keep = kinds == 12
        if name == 'beastHead':
            keep |= (kinds == 2) | ((kinds == 6) & (cells[:, 1] < 12))
        if name.startswith('leg'):
            keep |= kinds == 6
        fine[keep] = (cells[keep, 8, None] >> [16, 8, 0]) & 255
        # Classic can look up colours by original grid position even if a
        # wound or severing changes the list of surviving voxels.
        grid = np.indices(rig[name]['grid']).reshape(3, -1).T
        coarse = paint(name, grid*2+1., rig)
        for key, values in [('scales', fine), ('classic_scales', coarse)]:
            rgb = np.clip(np.rint(values), 0, 255).astype(np.uint32)
            packed = (rgb[:, 0] << 16) | (rgb[:, 1] << 8) | rgb[:, 2]
            part[key] = base64.b64encode(packed.astype('<u4').tobytes()).decode('ascii')
