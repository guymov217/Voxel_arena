"""Rest-space mammal coats. Texture follows the pose rather than the camera.

Distances are in fine cells measured from the body or skull centre. The same
curves run across the separate shoulder, neck and leg parts of the sculpture.
"""
import numpy as np
from beast_sculpts import quat_m
from dragon_coat import blend, ramp


SPECIES = {"mammoth", "elephant", "rhino", "bull", "bear", "boar", "gorilla",
           "goat", "rat", "wolf", "hyena", "lion", "nemean", "tiger"}


def locks(across, down):
    """Tapering clumps, swept into one another, with a warm edge and dark root."""
    across += .14*np.sin(2.8*down + across*.95) + .09*np.cos(across*2.9 - down)
    down += .12*np.sin(2*across + down)
    layer = np.floor(down)
    # A pointed lower edge on each lock overlaps the row beneath it.
    layer -= (down - layer < .54*(1 - 2*abs((across + layer*.5) % 1 - .5)))
    u = (across + layer*.5) % 1
    width = 2*abs(u - .5)
    length = (down - layer - .54*(1-width)) / (.46 + 1.08*width)
    groove = ramp(.51, 1., width) * ramp(.92, .35, length)
    raised = ramp(.9, .25, abs(u-.61)*2) * ramp(.15, .71, length)
    return raised - groove - .46*ramp(.35, 0., length)


def fold(distance, width=1.):
    """Shallow lip over a darker crease."""
    t = distance / width
    return .49*ramp(2.5, .1, abs(t-1.8)) - ramp(1.65, .1, abs(t))


def face(colour, species, head):
    """Frame the original eyes, with the brow in line with the cheekbone."""
    centres = {"bear": (5, 2.5, 8), "elephant": (11, 2.5, 7.5),
               "mammoth": (9, 2.5, 7.5), "bull": (7, 3.5, 2.5),
               "rhino": (8, -.5, .5), "goat": (5, 2.5, 1.5),
               "boar": (6, 3.5, -1), "wolf": (4.5, 3.5, 5)}
    if species not in centres:
        return colour
    x, y, z = head
    cx, cy, cz = centres[species]
    u = y - cy + .16*(z-cz)
    ring = np.sqrt(((x-cx)/4.3)**2 + (u/2.65)**2 + ((z-cz)/4.8)**2)
    colour = blend(colour, [29, 21, 19], .79*ramp(1.54, .45, ring))
    return colour + (ramp(1.88, 1., ring)*ramp(2., .24, abs(u-2.8)))[:, None]*[17, 12, 7]


def mammoth(x, y, z, head, ground):
    # Russet saddle. The lower coat hangs in long, dark locks.
    hx, hy, hz = head
    flow = z - .23*y + .4*x + 1.9*np.sin(z*.11+y*.08)
    shag = locks(flow/6.9, -y/13.3 + .04*x)
    mantle = ramp(-21, 23, y + 2.8*shag)
    fur = blend([54, 31, 24], [128, 79, 42], mantle)
    fur += (shag*(.42+.58*mantle))[:, None]*[30, 20, 12]
    # Guard hairs arch outwards from the centre of the forehead.
    forelock = locks((hx + .34*hy + .56*hz)/5.5, -hy/10.5)
    fringe = ramp(.3, 9., hy + 2.7*forelock)
    brow = blend([85, 48, 29], [143, 88, 47], fringe)
    brow += forelock[:, None]*[27, 17, 9]
    fur = blend(fur, brow, ramp(-16, 3, hz))
    return blend([40, 29, 26], fur, ramp(3, 26, ground + 3*shag))


def hide(species, x, y, z, head, ground):
    """Heavy skin with folds at the actual joints, softer on the open flank."""
    hx, hy, hz = head
    elephant = species == "elephant"
    light = [112, 108, 110] if elephant else [114, 103, 87]
    dark = [65, 63, 68] if elephant else [68, 59, 52]
    hide = blend(dark, light, ramp(-28, 17, y))
    # Broad arc at the shoulder and haunch, two shorter creases at the neck.
    shoulder = z - 11 - .016*(y+3)**2
    hip = z + 15 + .013*(y+7)**2
    neck = z - 35 + .32*y + .08*x
    folds = fold(shoulder, 1.55) + .58*fold(hip, 1.45)
    folds += fold(neck, 1.3) + .7*fold(neck-5, 1.2)
    side = ramp(3, 16, x)*ramp(19, 9, y)
    crease = 19*side*folds
    ankle = ground + 1.5*np.cos(z*.27) + .1*x
    crease += 12*(fold(ankle-10) + .6*fold(ankle-14) + .6*fold(ankle-25, 1.3))
    crease += 2.4*np.sin(z*.67 + .6*np.sin(x*.27) + y*.29)*np.cos(.4*y+.26*x)
    hide += crease[:, None]
    hide = blend([53, 47, 44], hide, ramp(1, 14, ground))
    if elephant:
        # Warm skin inside the ear, with veins radiating from the ear root.
        ray = np.arctan2(hy+3, np.maximum(.1, hx-11))
        ear = blend([77, 61, 62], [127, 90, 80], ramp(16, 34, hx))
        ear += (5.4*np.cos(18*ray+.22*hx))[:, None]
        # Thin warm centre, grey rolled edge and a cooler back on each ear.
        radius = np.hypot((hx-25)/13, hy/18)
        inner = ramp(1.02, .64, radius)*ramp(-9, -5, hz)
        ear = blend([76, 71, 73], ear, .80*inner)
        hide = blend(hide, ear, ramp(14, 19, hx)*ramp(-12, -8, hz))
    else:
        # Broad, slightly darker, leathery muzzle.
        hide = blend(hide, [68, 57, 51], ramp(8, 21, hz)*ramp(4, -6, hy))
    return hide


def ivory(species, head, rgb):
    x, y, z = head
    if species in ("bull", "goat"):
        length = x if species == "bull" else -z
        if species == "goat":
            length = 1.65*length + 14
        shade = blend([79, 59, 40], [175, 150, 109], ramp(8, 22, length))
        shade += (12*np.cos(length*1.4 + .22*y + .3*z)*ramp(26, 14, length))[:, None]
        return blend(shade, [42, 33, 29], ramp(25, 33, length))
    if species == "rhino":
        # Dark, weathered roots on both horns, lighter along each polished tip.
        t = np.where(z > 17, (y-4)/20, (y-4)/14)
        horn = blend([69, 56, 46], [156, 130, 92], ramp(.03, .93, t))
        return horn + (7*np.cos(x*1.96+.21*z-.11*y))[:, None]
    if species in ("mammoth", "elephant", "boar"):
        t = np.sqrt(x*x+y*y+z*z)
        if species == "boar":
            t = 1.7*t-10
        ivory = blend([102, 71, 43], [179, 155, 113], ramp(12, 32, t))
        return ivory + (7*np.sin(.77*t+.35*x)*ramp(34, 16, t))[:, None]
    return rgb*.82


def paint(species, name, uvw, rig, rgb, kinds):
    part = rig[name]
    unit = .0275*part["scale"]/2
    world = (uvw - part["grid"]) @ quat_m(part["rot"]).T * unit + part["pos"]
    ground = world[:, 1]/unit
    world[:, 0] = abs(world[:, 0])
    x, y, z = ((world-rig["beastBody"]["pos"])/unit).T
    head = ((world-rig["beastHead"]["pos"])/unit).T
    hx, hy, hz = head
    flow = locks((z + .49*x - .52*y)/5.6, -(y+.21*z)/9.5)
    if species == "mammoth":
        coat = mammoth(x, y, z, head, ground)
    elif species in ("elephant", "rhino"):
        coat = hide(species, x, y, z, head, ground)
    elif species == "bull":
        # Dark neck and withers, burnished flanks, pale ring around the nose.
        collar = ramp(3, 26, z + .56*y + flow*4)
        coat = blend([94, 57, 35], [43, 28, 25], collar)
        coat += flow[:, None]*[14, 10, 7]
        coat = blend(coat, [137, 98, 69], ramp(8, 15, hz)*ramp(6, -1, hy))
        coat = blend([31, 24, 21], coat, ramp(1, 22, ground))
    elif species == "bear":
        hump = ramp(-12, 13, y)*ramp(-9, 17, z)
        coat = blend([82, 48, 31], [144, 95, 56], hump)
        coat = blend(coat, [166, 113, 69], ramp(6, 16, hz)*ramp(7, 1, hy))
        coat += flow[:, None]*[22, 16, 10]
        coat = blend([48, 31, 25], coat, ramp(1, 29, ground + 3*flow))
    elif species == "gorilla":
        silver = ramp(8, -21, z)*ramp(-16, -2, y)*ramp(35, 22, y)
        coat = blend(.8*rgb, [102, 103, 109], silver)
        coat += flow[:, None]*[10, 10, 11]
    elif species == "boar":
        coat = blend(.36*rgb + [34, 27, 22], [42, 29, 24], ramp(6, 16, y)*ramp(7, 3, x))
        coat += flow[:, None]*[16, 14, 12]
        coat = blend([42, 33, 29], coat, ramp(1, 16, ground))
    elif species == "goat":
        coat = blend([138, 117, 88], [180, 162, 134], ramp(-10, 16, y))
        blaze = ramp(1, 5, hx)*ramp(-8, 0, hz)*ramp(8, 2, abs(hy-2))
        coat = blend(coat, [89, 63, 43], blaze)
        coat += flow[:, None]*[16, 13, 9]
        coat = blend([69, 49, 36], coat, ramp(2, 13, ground))
    else:
        # Preserve authored spots, stripes, masks and mane silhouettes.
        gain = {"hyena": .75, "rat": .88, "wolf": .75,
                "tiger": .75, "lion": .76, "nemean": .79}[species]
        coat = rgb*gain
        if species in ("lion", "nemean"):
            mane = ramp(9, 26, z)*ramp(12, 3, hz)
            tufts = locks((hx+.5*hy+.7*hz)/5, -hy/10)
            coat *= (1 + .24*mane*tufts + .058*flow)[:, None]
        elif species == "wolf":
            mantle = ramp(-4, 13, y + 3*flow)*ramp(22, 6, z)
            coat = blend(coat, [55, 52, 52], .81*mantle)
            coat += flow[:, None]*[13, 12, 10]
        else:
            coat *= (1 + .087*flow)[:, None]
            if species == "rat" and not name.startswith("tail"):
                coat = blend(coat, [135, 101, 81], ramp(-2, -13, y)*ramp(5, 17, ground))
    if species in ("elephant", "mammoth"):
        fold_line = ground - .08*hx**2 + .42*np.cos(ground*.45)
        bark = blend([58, 42, 34], [92, 72, 62], ramp(9, 44, ground))
        if species == "elephant":
            bark += [12, 19, 26]
        bark += (8*np.sin(1.23*fold_line))[:, None]
        # Trunk, skull and tusk roots overlap at the base. Draw the same rings
        # on that entire patch instead of stopping at part boundaries.
        base = ramp(-5, -17, hy)*ramp(1, 9, hz)*ramp(11, 6, hx)
        coat = blend(coat, bark, np.maximum(base, ramp(-17, -25, hy)*ramp(-3, 1, hz)))
    if name == "beastHead":
        coat = face(coat, species, head)
        # Many eyes, lips and nostrils are painted directly in fur cells.
        keep = rgb[:, 0] < (64 if species == "rhino" else 40)
        for iris in ((122,68,24), (94,62,34), (106,68,32), (176,128,32),
                     (216,160,48), (138,90,32)):
            keep |= np.all(rgb == iris, axis=1)
        coat[keep] = rgb[keep]
        if species in ("elephant", "mammoth"):
            # A honey-brown iris between the existing dark lid and pupil.
            eye = (rgb[:, 0] > 20) & (rgb[:, 0] < 32) & (abs(hy-2.5) < 1)
            coat[eye] = [108, 61, 25]

    if name.startswith("leg"):
        coat[kinds == 6] = rgb[kinds == 6]*.65
        if species in ("goat", "boar", "bull"):
            hoof = rgb[:, 0] < 49
            coat[hoof] = rgb[hoof]*.73
    else:
        bone = kinds == 6
        coat[bone] = ivory(species, head, rgb)[bone]
    # Keep moist facial skin and sculpted noses distinct from the surrounding fur.
    skin = kinds == 2
    if species == "rhino":
        coat[skin] = rgb[skin]*.45
    elif species == "bull":
        # A few central nose voxels belong to the fur shell in the sculpt.
        # Keep the pad continuous between the two nostrils.
        coat[hz > 18] = [50, 40, 38]
        coat[skin] = rgb[skin]*.62
    else:
        coat[skin] = rgb[skin]*.84
    return np.clip(coat, 0, 255)
