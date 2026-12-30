"""Rest-space colour studies for the mythological creatures, in fine-cell units."""
import numpy as np

from beast_sculpts import quat_m
from dragon_coat import blend, ramp, scales


SPECIES = {"hydra", "basilisk", "griffin", "phoenix", "manticore", "cerberus", "chimera"}


def value(pigment, light):
    return pigment * light[:, None]


def local(world, part):
    return (world - part["pos"]) @ quat_m(part["rot"]) / (.01375 * part["scale"])


def plates(color, across, along, width, weight):
    """Buff throat with a darker undercut, curling around the sides of the neck."""
    edge = abs(across) / width
    row = (along - .35*edge**2) % 1
    lip = ramp(.5, .83, row)*ramp(1.04, .83, row)
    shade = .55*ramp(.36, 0, row) + .34*edge + .33*ramp(.72, 1., edge)
    horn = blend([176, 141, 79], [53, 45, 30], np.minimum(1, shade))
    return blend(color, horn + lip[:, None]*[21, 18, 9], weight*ramp(1.12, .82, edge))


def wyrm_face(x, y, z, accent, eye_z):
    # Side stripe turns up over the eye and widens at the hinge.
    cheek = y - 8 + .17*(z-eye_z)
    skin = blend([23, 57, 45], accent, .75*ramp(6, 16, y))
    skin = scales(skin, y/4, z/4.6, .55)
    mantle = ramp(eye_z+13, eye_z+2, z) * ramp(1, 4, abs(x))
    skin = blend(skin, accent, mantle*ramp(2., .2, abs(cheek)))
    socket = np.hypot((z-eye_z)/5., (cheek-4.8)/2.9)
    skin = blend(skin, [13, 22, 19], ramp(1.4, .72, socket)*mantle)
    skin = blend(skin, accent, ramp(1.55, .38, abs(cheek-7.4))*mantle)
    return blend(skin, [142, 114, 66], ramp(5., 1., y)*ramp(9, 16, z))


def hydra(name, uvw, rig, world):
    accents = [[143, 157, 65], [61, 119, 145], [185, 125, 50],
               [152, 73, 49], [60, 141, 118]]
    x, y, z = local(world, rig["beastBody"]).T
    angle = np.arctan2(abs(x), y)
    skin = blend([41, 92, 62], [19, 44, 42], ramp(1.9, .55, angle))
    skin = scales(skin, angle*3.6, -z/5.3 + .56*np.sin(angle*2))
    chest = np.maximum(-y, z-22-.3*y)
    skin = plates(skin, x, (z+y*.64)/5.1, 9 + 5*ramp(18, 30, z), ramp(3, 10, chest))
    if name.startswith("leg"):
        a, _, b = (uvw - rig[name]["grid"]).T
        leg = blend([23, 43, 38], [49, 96, 62], ramp(.07, .85, world[:, 1]))
        leg = scales(leg, 1.7*np.arctan2(abs(a), b), -y/4.9, .75)
        return blend(leg, skin, np.maximum(ramp(.76, 1.15, world[:, 1]), ramp(15, 9, abs(x))))
    if name == "tail":
        a, b, c = local(world, rig[name]).T
        tail = scales(skin, 1.6*np.arctan2(abs(a), b), -c/4., .65)
        return blend(tail, skin, ramp(9, 23, c))
    # Select a throat by proximity, not ownership. The shoulders and throat
    # share cells across the joint, even where the five bases overlap.
    dist = np.full(len(world), np.inf)
    for i, accent in enumerate(accents):
        nk = rig["neck"+str(i)]
        a, b, c = local(world, nk).T
        h = nk["grid"][1]
        radius = np.hypot(a, c)
        distance = np.hypot(radius, np.maximum(abs(b)-h, 0))
        throat = np.arctan2(abs(a), -c)
        nape = blend([18, 47, 40], [42, 87, 64], ramp(.45, 2, throat))
        nape = blend(nape, accent, ramp(-h, h, b)*ramp(.9, .12, abs(throat-1.9)))
        nape = scales(nape, throat*1.55, -b/4.8)
        nape = plates(nape, a, b/4.8, np.clip(4.8-.084*b, 3., 7.), ramp(-.5, 3., c))
        weight = ramp(-h-4, -h+6, b)*ramp(h+4, h-3, b)*ramp(15, 7, radius)
        skin = blend(skin, nape, weight*(distance < dist))
        dist = np.minimum(distance, dist)
    if "head" in name.lower():
        i = 0 if name == "beastHead" else int(name[-1])
        u, v, w = uvw.T
        face = wyrm_face(u-10, v, w, accents[i], 14)
        skin = blend(skin, face, ramp(-2, 7, w)*ramp(-3, 3, v))
    return skin


def basilisk(name, uvw, rig, world, rgb, kinds):
    x, y, z = (uvw-rig[name]["grid"]).T
    if name == "crest":
        web = blend([89, 26, 29], [191, 57, 23], ramp(-15, 1, y))
        spine = blend([119, 41, 23], [222, 139, 49], ramp(-12, 4, y))
        return blend(web, spine, kinds == 6)
    if name == "beastHead":
        return wyrm_face(x, y+10, z+16, [127, 149, 58], 18)
    if name in ("neck", "beastBody"):
        x, y, z = local(world, rig["neck"]).T
        angle = np.arctan2(abs(x), -z)
        hood = blend([17, 49, 38], [71, 106, 49], ramp(0., 3., angle))
        hood = scales(hood, angle*2.2, -y/4.6)
        # Twin ochre eyespots on the hood.
        d = np.hypot((abs(x)-9.4)/3., (y-5.)/6.5)
        hood = blend(hood, [169, 115, 47], ramp(1.43, .85, d))
        hood = blend(hood, [22, 42, 31], ramp(.90, .55, d))
        hood = plates(hood, x, y/4.9, 6.2-.06*y, ramp(.6, 4, z))
        raised = ramp(-29, -18, y)*ramp(-10, 3, z)
        x, y, z = local(world, rig["beastBody"]).T
    # The tail curves through three separate pieces. Preserve the sculpt's
    # original transverse bars and belly outlines across the bends.
    along = world[:, 2]/.0385
    angle = np.arctan2(abs(x), y)
    band = ramp(47, 15, rgb[:, 1])
    snake = blend([41, 100, 57], [18, 43, 34], .56*ramp(2, .3, angle)+.42*band)
    snake = scales(snake, angle*2.5, along/5.3)
    if name in ("neck", "beastBody"):
        low = ramp(-1, -6, y)
        snake = plates(snake, x, along/5.3, 14, low)
        return blend(snake, hood, raised)
    return plates(snake, x, along/5.3, 14, ramp(86, 160, rgb[:, 0]))


def feathers(color, across, along):
    # Long, staggered barbs with a central shaft and pointed dark tips.
    row = np.floor(along)
    offset = abs((across + row*.5) % 1 - .5) * 2
    tip = (along + .52*offset**1.5) % 1
    shaft = ramp(.27, .04, offset)*ramp(.08, .5, tip)
    return value(color, 1.04 + .13*shaft - .11*offset - .29*ramp(.32, 0., tip))


def bird(name, uvw, rig, world, rgb, kinds, fire):
    x, y, z = (uvw-rig[name]["grid"]).T
    if name.startswith("wing"):
        reach = (abs(x + rig[name]["grid"][0]) if name == "wingR"
                 else abs(x - rig[name]["grid"][0]))
        tip = reach/(2*rig[name]["grid"][0])
        # Primary feathers fan out toward the wingtip. The upper coverts
        # overlap them in two rows, pale near the shoulder.
        travel = .70*tip + .30*(.5-z/40)
        fan = (z - .15*reach + .003*reach**2)/5.
        if fire:
            primaries = blend([121, 23, 17], [238, 132, 28], ramp(.50, 1., travel))
            coverts = blend([218, 80, 20], [142, 21, 18], ramp(.14, .53, travel))
        else:
            primaries = blend([145, 97, 51], [57, 42, 38], ramp(.53, .91, travel))
            coverts = blend([167, 151, 122], [93, 66, 44], ramp(.19, .56, travel))
        primaries = feathers(primaries, fan, travel*2.55)
        coverts = feathers(coverts, fan+.17*tip, travel*6.3)
        fringe = travel + .028*np.cos(fan*np.pi*2)
        tint = blend(coverts, primaries, ramp(.47, .53, fringe))
        return value(tint, 1+.30*ramp(.043, .015, abs(fringe-.57)))
    if name == "beastHead":
        if fire:
            pigment = blend([157, 33, 13], [237, 133, 36], ramp(-5, 7, z))
        else:
            pigment = blend([112, 93, 72], [182, 168, 139], ramp(-8, 4, y))
        head = feathers(pigment, y/4.8, z/10.5)
        eye = y - 1.2 + .28*(z-3)
        socket = np.hypot(eye/2.35, (z-3)/4.75)
        head = blend(head, [42, 26, 22], ramp(1.55, .88, socket)*ramp(1, 4, abs(x)))
        beak = blend([105, 52, 20], [198, 124, 23], ramp(-3, 1, y))
        return blend(head, beak, (kinds == 6) & (rgb[:, 0] > 120))
    if name.startswith("tail") or name == "tuft":
        if not fire:
            return rgb * [.75, .69, .65]
        plume = blend([144, 23, 16], [232, 104, 15], ramp(-.6, -2.8, world[:, 2]))
        return feathers(plume, x/4., world[:, 2]/.52)
    if name.startswith("legB"):
        return rgb*[.69, .63, .6]
    a, b, c = local(world, rig["beastBody"]).T
    angle = np.arctan2(abs(a), c)
    if fire:
        pigment = blend([117, 20, 14], [227, 96, 16], ramp(-16, 20, b))
    else:
        pigment = blend([91, 72, 55], [179, 165, 139], ramp(-13, 22, b+5*np.cos(angle)))
    if name.startswith("leg"):
        angle = np.arctan2(abs(x), z)
        shank = blend([117, 58, 17], [189, 120, 24], (y/3.2) % 1)
        return blend(feathers(pigment, angle*1.7, b/8.), shank, kinds == 10)
    breast = feathers(pigment, angle*3.1, b/8.2 + .08*c)
    if fire:
        return breast
    return blend(rgb * [.7, .64, .61], breast, ramp(2, 17, c+.18*b))


def locks(pigment, across, along, strength=1.):
    # Soft directional clumps. Stagger the tips, but avoid adding independent
    # noise to each sample, especially on the long hair of the mane.
    u = across + .14*np.sin(2.4*along + 1.1*across)
    v = along + .2*np.cos(u*2)
    shaft = (.5+.5*np.cos(2*np.pi*u)) * (.5+.5*np.sin(2*np.pi*v))
    shine = .15*np.cos(2*np.pi*u) + .23*shaft - .08*np.sin(v*5)
    return value(pigment, 1. + strength*shine)


def serpent(uvw, rig, name, rgb):
    x, y, z = (uvw-rig[name]["grid"]).T
    angle = np.arctan2(abs(x), y)
    hue = blend([28, 55, 42], [56, 92, 60], ramp(.2, 1.96, angle))
    hue = scales(hue, angle*.94, z/3.8)
    return plates(hue, x, z/3.8, 4, ramp(101, 176, rgb[:, 0]))


def hellhound(name, uvw, rig, world, rgb, kinds):
    x, y, z = uvw.T
    if "head" in name.lower():
        side = abs(x - 14)
        # Distinct masks for the three heads. Carbon around all three
        # sockets keeps their hot eyes legible against the lighter markings.
        accent = {"headL": [147, 130, 106], "headR": [95, 66, 48],
                  "beastHead": [140, 66, 34]}[name]
        jaw = ramp(16, 25, z) * ramp(14, 9, y)
        face = blend([44, 33, 31], [74, 47, 37], ramp(8, 18, z))
        if name == "headL":
            mask = ramp(4., 1., abs(side-.35*(y-8)-2))
        elif name == "beastHead":
            mask = ramp(5.6, 2.8, side+.1*(y-16))
        else:
            mask = ramp(17, 12, y)
        face = blend(face, accent, ramp(10, 19, z)*mask)
        face = blend(face, [141, 89, 54], jaw)
        eye = np.hypot((y-17.+.22*(z-21.))/3., (z-21.)/6.5)
        face = blend(face, [26, 19, 22], ramp(1.38, .76, eye)*ramp(1, 4, side))
        brow = ramp(2., .5, abs(y-20+.31*(z-21)))*ramp(9, 4, abs(z-21))
        face = blend(face, accent, brow*ramp(1, 4, side))
        face = blend(face, [32, 23, 22], ramp(28, 35, z)*ramp(10, 15, y))
        return locks(face, side/5. + y*.07, z/10., .49)
    if name == "tail":
        return serpent(uvw, rig, name, rgb)
    a, b, c = local(world, rig["beastBody"]).T
    chest = abs(a) - .62*b + .18*c
    fur = blend([38, 31, 31], [84, 47, 32], ramp(10, -12, b))
    # A rust-red chevron broken by black guard hairs.
    mark = ramp(5, 1, abs(chest-12))*ramp(11, 29, c)
    fur = blend(fur, [143, 69, 36], mark)
    fur = locks(fur, (abs(a)+.55*c)/5.7, b/12)
    if name.startswith("leg"):
        leg = blend([50, 35, 32], [138, 68, 33], ramp(.09, .58, world[:, 1]))
        fur = blend(leg, fur, ramp(.74, 1.4, world[:, 1]))
    return blend(rgb, fur, kinds == 8)


def lion(species, name, uvw, rig, world, rgb, kinds):
    red = species == "manticore"
    x, y, z = (uvw - rig[name]["grid"]).T
    if name.startswith("wing"):
        # Fan from the wrist to the trailing edge, with a brighter
        # translucent portion between each of the dark radial supports.
        reach = x + 28 if name == "wingR" else 28 - x
        arc = np.arctan2(z-13, reach-23)
        length = np.hypot(reach-23, z-13)
        rib = .5+.5*np.cos(10*arc + .04*length)
        membrane = blend([58, 15, 26], [138, 44, 31], rib*ramp(2, 24, length))
        return blend([40, 19, 22], membrane, ramp(37, 65, rgb[:, 0]))
    if name in ("tail", "tail2", "tail3", "stinger", "snakeHead"):
        if not red:
            return serpent(uvw, rig, name, rgb)
        shell = blend([40, 18, 20], [132, 61, 35], ramp(42, 112, rgb[:, 0]))
        if name == "stinger":
            return blend(shell, [202, 128, 54], ramp(-6, 8, y))
        return scales(shell, 1.2*np.arctan2(abs(x), y), z/5., .56)
    if name.startswith("goat"):
        if "Horn" in name:
            return value(rgb, .88 + .13*np.sin(y*1.63))
        hair = blend([46, 34, 30], [118, 99, 76], ramp(1, 9, y)*ramp(6, 3, abs(x)))
        if name == "goatHead":
            hair = blend(hair, [169, 137, 94], ramp(2.7, .8, abs(x))*ramp(-1, 5, z))
            hair = blend(hair, rgb, ramp(51, 17, rgb[:, 0]))
        return locks(hair, abs(x)/4., y/8., .6)
    if name.startswith("horn"):
        return value(rgb, 1.0+.14*np.sin(1.9*y))
    # Long mane swept out from the face. Keep the lion's eyes, cheeks
    # and muzzle from the sculpture, and the man's duskier complexion.
    u, v, w = local(world, rig["beastHead"]).T
    radius = np.hypot(u, v)
    angle = np.arctan2(abs(u), v)
    if red:
        mane = blend([41, 16, 17], [84, 32, 20], ramp(4, 22, radius))
        body = rgb*[.78, .88, .96]
    else:
        mane = blend([53, 35, 25], [115, 64, 29], ramp(2, 21, v))
        body = rgb*[.74, .68, .68]
    mane = locks(mane, angle*4.4 - .07*w, (radius-.48*w)/10., 1.17)
    if name == "beastHead":
        if red:
            return blend(rgb * [.85, .89, .90], mane, kinds == 8)
        face = ramp(1., 12., w)*ramp(21., 10., radius)
        return blend(mane, rgb*[.84, .81, .78], face)
    a, b, c = local(world, rig["beastBody"]).T
    fur = locks(body, (c+.42*b)/5.8, b/9., .47)
    if name.startswith("leg"):
        dark = [.44, .38, .36] if red else [.54, .46, .42]
        fur = blend(rgb * dark, fur, ramp(.03, .54, world[:, 1]))
    return blend(fur, mane, ramp(-31, -17, w)*ramp(30, 18, radius))


def paint(species, name, uvw, rig, rgb, kinds):
    part = rig[name]
    world = ((uvw-part["grid"]) @ quat_m(part["rot"]).T) * (.01375*part["scale"]) + part["pos"]
    if species == "hydra":
        result = hydra(name, uvw, rig, world)
    elif species == "basilisk":
        result = basilisk(name, uvw, rig, world, rgb, kinds)
    elif species in ("griffin", "phoenix"):
        result = bird(name, uvw, rig, world, rgb, kinds, species == "phoenix")
    elif species == "cerberus":
        result = hellhound(name, uvw, rig, world, rgb, kinds)
    else:
        result = lion(species, name, uvw, rig, world, rgb, kinds)
    # Preserve carved nostrils, eyes, metal, mouth, horns and claws. Only
    # identified beaks, crest spines and exposed teeth take a bone wash.
    keep = np.isin(kinds, (2, 3, 4, 6, 7, 9, 12))
    if species == "manticore" and name.startswith("wing"):
        keep &= kinds != 2
    if (species == "basilisk" and name == "crest") or name.startswith("goatHorn"):
        keep &= kinds != 6
    if species in ("griffin", "phoenix") and name == "beastHead":
        keep &= ~((kinds == 6) & (rgb[:, 0] > 120))
    if species not in ("griffin", "phoenix") and "head" in name.lower():
        teeth = (kinds == 6) & (rgb[:, 0] > 210)
        result = blend(result, [181, 159, 121], teeth)
        keep &= ~teeth
    return blend(result, rgb, keep)
