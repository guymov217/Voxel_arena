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


def hydra_plates(skin, edge, phase, weight):
    """Golden ivory, recessed at the seam and brighter at the rolled lip."""
    row = phase % 1
    lip = ramp(.38, .77, row)*ramp(1.06, .83, row)
    groove = ramp(.34, .01, row)
    tawny = .25*edge + .24*ramp(.56, .91, edge) + .57*groove
    shell = blend([209, 178, 122], [84, 59, 39], np.minimum(1, tawny))
    shell += lip[:, None]*[24, 32, 35]
    # A narrow channel of dark pine separates the scutes from the flanks.
    channel = blend([30, 52, 41], shell, ramp(1.04, .79, edge))
    return blend(skin, channel, weight*ramp(1.22, 1.01, edge))


def hydra_mask(index, x, y, z):
    """Five related faces. The centre has a gilded spear-point on the brow."""
    side = abs(x-10)
    # Follow the extra downturn of the outer heads in hydra_sculpt._viper.
    rank = (index+1)//2
    y = y + (.29 + .045*rank)*np.maximum(z-16, 0)
    accent = [[187, 148, 83], [177, 136, 71], [165, 121, 65]][rank]
    high = y + .14*(z-19)
    skin = blend([47, 85, 63], [111, 158, 102], ramp(6, 14, high))
    skin = blend(skin, [36, 70, 58], ramp(14, 20, high))
    skin = scales(skin, .21*y+.08*side, -z/5.3, .56)
    # Gold-edged cheek blades flare backwards from the eye to the hinge.
    hinge = ramp(3, 7, side)*ramp(2, 7, z)*ramp(20, 14, z)
    lower = y - 8.49 - .115*(z-12.6)
    upper = y - 10.32 + .21*(z-14.2)
    skin = blend(skin, [31, 57, 47], hinge*ramp(2.2, .7, abs(lower+1.25)))
    skin = blend(skin, [139, 164, 97], hinge*ramp(1.6, .3, abs(lower)))
    skin = blend(skin, accent, hinge*ramp(1.52, .28, abs(upper)))
    # Keep the sockets dark right up against the amber pupil.
    eye = y-12.3 + .2*(z-18.14) - .16*(side-5.56)
    socket = np.hypot(eye/2.16, (z-18.14)/4.3)
    outer = ramp(1.8, 4.7, side)
    skin = blend(skin, [20, 29, 26], outer*ramp(1.44, .68, socket))
    brow = ramp(8, 3, abs(z-18))*ramp(1.82, .45, abs(eye-2.27))
    skin = blend(skin, [155, 175, 108], outer*brow)
    bridge = ramp(8, 13, high)*ramp(10, 16, z)
    ridge = side + .28*abs(z-17)
    skin = blend(skin, [34, 65, 53], bridge*ramp(5.6, 3.6, ridge))
    crest = accent if index == 0 else [137, 170, 104]
    skin = blend(skin, crest, bridge*ramp(4.3, 2.4, ridge))
    # Echo the throat under the jaw, and darken the lip facing the fangs.
    mandible = y - 6.25 + .217*(z-11.2)
    chin = ramp(.5, -1.3, mandible)*ramp(7, 16, z)
    skin = blend(skin, [196, 160, 108], chin*ramp(7, 2, side))
    rim = ramp(1.62, .39, abs(mandible-.83))*ramp(7, 16, z)
    skin = blend(skin, [39, 50, 40], rim)
    lip = y-8.28
    return blend(skin, [39, 50, 40], ramp(14, 21, z)*ramp(1.7, .35, abs(lip)))


def hydra(name, uvw, rig, world):
    x, y, z = local(world, rig["beastBody"]).T
    angle = np.arctan2(abs(x), y)
    skin = blend([38, 60, 55], [77, 125, 76], ramp(.25, 1.89, angle))
    # Broad olive bars arc away from the central ridge towards the shoulders.
    arch = (z + 9*np.sin(1.33*angle))/11.
    stripe = ramp(.5, .04, abs(arch % 1 - .5))*ramp(2.18, .76, angle)
    skin = blend(skin, [98, 145, 98], .67*stripe)
    skin = scales(skin, angle*3.1, -z/6.3 + .49*np.sin(angle*2))
    chest = np.maximum(-y, z-20-.32*y)
    edge = abs(x)/(10 + 4*ramp(16, 29, z))
    phase = (z+1.22*y)/6.8 - .41*edge - .18*edge**2
    skin = hydra_plates(skin, edge, phase, ramp(2, 9, chest))
    if name.startswith("leg"):
        # One set of markings crosses both halves of a flexed leg.
        a, _, b = local(world, rig[name[:5]]).T
        arc = np.arctan2(abs(a), b)
        height = world[:, 1]
        leg = blend([32, 47, 42], [72, 120, 77], ramp(.04, .74, height))
        shin = ramp(.12, .58, height)*ramp(1.14, .85, height)*ramp(1.48, .3, arc)
        leg = blend(leg, [123, 155, 91], shin)
        leg = scales(leg, 1.36*arc, -y/5.2 + .2*np.sin(arc*2), .82)
        return blend(leg, skin, np.maximum(ramp(.76, 1.15, height), ramp(15, 9, abs(x))))
    if name == "tail":
        a, b, c = local(world, rig[name]).T
        arc = np.arctan2(abs(a), b)
        tail = blend([36, 59, 52], [82, 123, 75], ramp(.37, 1.94, arc))
        tail = scales(tail, 1.43*arc, -c/5.+.27*np.sin(arc*2), ramp(-19, 5, c))
        belly = abs(a)/np.clip(4.4+.17*c, 1, 6)
        tail = hydra_plates(tail, belly, c/5.6-.36*belly**2, ramp(-2, -6, b))
        return blend(tail, skin, ramp(9, 22, c))

    # Select one neck by proximity to its curved centreline. Both sides of a
    # shoulder joint then share the same painted scutes, regardless of owner.
    dist = np.full(len(world), np.inf)
    nearest = np.zeros((4, len(world)))
    for i in range(5):
        nk = rig["neck"+str(i)]
        a, b, c = local(world, nk).T
        h = nk["grid"][1]
        t = np.clip((b+h)/(2*h-4), 0, 1)
        c = c + 2.55*np.sin(np.pi*t)
        d = a*a + c*c + np.maximum(abs(b+2)-h+2, 0)**2
        take = d < dist
        nearest[:3, take] = a[take], b[take], c[take]
        nearest[3, take] = h
        dist = np.minimum(d, dist)
    a, b, c, h = nearest
    arc = np.arctan2(abs(a), -c)
    nape = blend([30, 56, 52], [83, 133, 88], ramp(.36, 2.14, arc))
    nape = scales(nape, arc*1.38, -b/5.55 + .38*np.sin(arc*2))
    # The chevrons under the jaw rise on the same course as the sculpt.
    t = (b+h)/(2*h-4)
    flare = ramp(.46, .94, t)*ramp(1.22, 1.01, t)*ramp(2, 5, abs(a))
    rib = (b/5.8-.085*abs(a)) % 1
    raised = ramp(.28, .78, rib)*ramp(1.05, .79, rib)
    nape = blend(nape, [114, 158, 108], flare*raised*ramp(2.3, 1.53, arc))
    border = abs(arc-1.88+.1*np.cos(.24*b))
    nape = blend(nape, [141, 165, 97], .86*ramp(.33, .05, border))
    edge = abs(a)/np.clip(5.2-.071*b, 4., 6.6)
    phase = b/5.55 - .18*edge - .27*edge**2
    nape = hydra_plates(nape, edge, phase, ramp(.4, 3.2, c))
    weight = ramp(-h-4, -h+6, b)*ramp(h+4, h-3, b)*ramp(14, 7, np.hypot(a, c))
    skin = blend(skin, nape, weight)
    if "head" in name.lower():
        i = 0 if name == "beastHead" else int(name[-1])
        face = hydra_mask(i, *uvw.T)
        skin = blend(skin, face, ramp(1, 9, uvw[:, 2]+.42*uvw[:, 1]))
    return skin


def basilisk(name, uvw, rig, world, rgb, kinds):
    x, y, z = (uvw-rig[name]["grid"]).T
    if name == "crest":
        # Swept ribs cast a narrow shadow over the next fold in the fan.
        height = ramp(-15, 2, y)
        rib = (z + .43*y + .004*y*y)/4.65
        web = blend([69, 39, 27], [165, 79, 45], height)
        web = value(web, .85 + .15*np.cos(6.283*rib) + .1*height)
        rim = ramp(.27, .075, abs(rib - np.round(rib)))
        spine = blend([102, 57, 34], [200, 134, 77], height)
        return blend(web, spine, np.maximum(.84*rim, .60*(kinds == 6)))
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
            primaries = blend([117, 33, 19], [216, 127, 44], ramp(.50, 1., travel))
            coverts = blend([190, 78, 30], [130, 36, 22], ramp(.14, .53, travel))
        else:
            # A tawny flight fan with a dark terminal band. Curve the bars
            # continuously across the shafts of the splayed primaries.
            primaries = blend([157, 112, 65], [53, 43, 36], ramp(.57, .95, travel))
            tip_bar = ramp(.055, .011, abs(travel - .79))
            primaries = blend(primaries, [183, 143, 87], .71*tip_bar)
            coverts = blend([201, 186, 156], [90, 62, 42], ramp(.19, .56, travel))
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
    # Pale throat over a dark chevron at the ends of the hackles.
    line = b + 17 - .61*abs(a) - .52*c
    throat = ramp(21, 33, c)*ramp(-1, 7, line)
    breast = blend(breast, feathers(np.array([193, 177, 145]), angle*3.1, b/8.2 + .08*c), throat*.76)
    breast = value(breast, 1 - .27*ramp(3, .3, abs(line))*ramp(13, 26, c))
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


def hound_fur(rgb, across, along, strength=1.):
    """Bring out overlapping bundles of guard hairs on the sculpted colour."""
    # Keep the black around the eyes. Cool the dark coat above that value
    # to separate it from the warm points when the arena sun is behind it.
    r = rgb[:, 0]
    mid = ramp(26, 56, r)*ramp(152, 76, r)
    pigment = rgb + mid[:, None]*[17, 17, 16]
    pigment += ramp(94, 163, r)[:, None]*[7, 9, 7]
    u = across + .15*np.sin(2.6*along + 1.3*across)
    v = along + .25*np.cos(u*2.1)
    ridge = .5 + .5*np.cos(2*np.pi*u)
    tuft = ridge*(.5 + .5*np.sin(2*np.pi*v))
    # Broad dark roots, staggered highlights tapering at the tips.
    shade = .19*ridge + .21*tuft - .14
    lift = ramp(.35, 1, tuft)*strength*ramp(31, 68, r)
    return value(pigment, 1 + shade*strength) + lift[:, None]*[17, 13, 8]


def hellhound(name, uvw, rig, world, rgb, kinds):
    x, y, z = (uvw-rig[name]["grid"]).T
    if "head" in name.lower():
        # Hair fans out from the nose towards the three swept cheek tufts.
        # The sculpt carries the different blaze, brow and ear markings.
        side = abs(x)
        arc = np.arctan2(side, y+1)
        run = np.hypot(side, y+1) - .56*z
        face = hound_fur(rgb, arc*2.23, run/9., .62)
        sweep = (y-.22*z)/4.8 + .18*np.sin(.4*side)
        cheek = hound_fur(rgb, sweep, (.41*side-z)/8.5)
        fur = blend(face, cheek, ramp(5, 9, side)*ramp(8, 2, y))
        # A warm plane below the eye and a fine catchlight above follow
        # the carved brow. Do not brighten the coal-black eye surround.
        brow = y - 6.98 - .42*(side-6.15)
        ridge = ramp(2.3, .45, abs(brow))*ramp(6.6, 2.1, abs(z-2.7))
        pad = ramp(5, 1, abs(y+.23*z))*ramp(1, 6, side)*ramp(17, 10, z)*ramp(2, 7, z)
        light = (.94*ridge + .77*pad)*ramp(47, 132, rgb[:, 0])
        fur += light[:, None]*[24, 21, 12]
    elif name == "tail":
        # A serpent in blackened bronze, picking up the copper of the ruff.
        arc = np.arctan2(abs(x), y)
        bronze = blend([48, 39, 43], [149, 83, 45], ramp(.72, 2.85, arc))
        serpent_skin = scales(bronze, .95*arc, z/4.4, .84)
        return blend(rgb, serpent_skin, kinds == 10)
    elif name.startswith("neck"):
        # Long, nearly vertical locks along each of the necks.
        arc = np.arctan2(abs(x), z)
        fur = hound_fur(rgb, arc*1.44+.028*y, y/10.)
    else:
        a, b, c = local(world, rig["beastBody"]).T
        # Follow the ribcage back to the haunch, fanning apart at the breast.
        arc = np.arctan2(abs(a), b)
        body = hound_fur(rgb, arc*2.63-.053*c, c/12.-.17*arc)
        bib = hound_fur(rgb, (abs(a)-.37*b)/5.6, (b+.4*c)/11.)
        fur = blend(body, bib, ramp(11, 31, c))
        if name.startswith("leg"):
            u, _, v = local(world, rig[name[:5]]).T
            shank = hound_fur(rgb, np.arctan2(abs(u), v)*1.12, b/9., .67)
            fur = blend(shank, fur, ramp(.78, 1.39, world[:, 1]))
    # Roll off the brightest copper and cream guards so they stay distinct
    # from the ivory teeth in hard sunlight. Keep the dark roots intact.
    fur -= np.maximum(fur - [118, 105, 80], 0)*[.33, .42, .45]
    warm = ramp(120, 172, fur[:, 0])*ramp(138, 103, fur[:, 1])
    fur += warm[:, None]*[0, 2, 5]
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
        membrane = blend([70, 39, 35], [142, 75, 48], rib*ramp(2, 24, length))
        return blend([54, 34, 29], membrane, ramp(37, 65, rgb[:, 0]))
    if name in ("tail", "tail2", "tail3", "stinger", "snakeHead"):
        if not red:
            # Olive dorsal scales grow out of the tawny coat at the root.
            scaled = serpent(uvw, rig, name, rgb)
            olive = scaled * [1.17, .92, .82]
            if name == "snakeHead":
                cheek = ramp(3., .4, abs(y-.14*z))*ramp(.5, 4., abs(x))
                olive = blend(olive, [184, 136, 67], cheek*.64)
            return blend([112, 69, 39], olive, ramp(1.94, 2.49, world[:, 1]))
        shell = blend([49, 37, 33], [115, 71, 48], ramp(42, 112, rgb[:, 0]))
        if name == "stinger":
            return blend(shell, [166, 110, 58], ramp(-6, 8, y))
        return scales(shell, 1.2*np.arctan2(abs(x), y), z/5., .56)
    if name.startswith("goat"):
        if "Horn" in name:
            # Some of the forehead follows the roots of the horn. Blend
            # this patch into the coat instead of putting bands across it.
            keratin = value(rgb, .82 + .13*np.sin(y*1.63))
            return blend([92, 68, 49], keratin, kinds == 6)
        hair = blend([69, 51, 38], [124, 98, 70], ramp(1, 9, y)*ramp(6, 3, abs(x)))
        if name == "goatHead":
            # An ibex's buff blaze continues down to the nostrils, framed
            # by dark tear stripes. Stay clear of the eyes on the brow.
            blaze = ramp(3.5, 1., abs(x))*ramp(-1, 5, z)
            hair = blend(hair, [186, 159, 117], blaze)
            tear = ramp(1.9, .31, abs(abs(x)-4.7+.16*z))*ramp(-.2, 3., z)
            hair = blend(hair, [37, 27, 23], tear)
            hair = blend(hair, [145, 117, 81], ramp(-4., -9., y))
            hair = blend(hair, rgb, ramp(17, 7, rgb[:, 0]))
        locks_goat = locks(hair, abs(x)/4., y/8., .6)
        if name == "goatHead":
            return locks_goat
        # Taper the dark hair across the shoulder blade shared with the
        # lion. Part boundaries stay hidden if either head turns.
        shoulder = blend([138, 91, 48], [82, 53, 34], ramp(.03, .43, world[:, 2]))
        return blend(shoulder, locks_goat, ramp(1.92, 2.49, world[:, 1]))
    # Long mane swept out from the face. Keep the lion's eyes, cheeks
    # and muzzle from the sculpture, and the man's duskier complexion.
    u, v, w = local(world, rig["beastHead"]).T
    radius = np.hypot(u, v)
    angle = np.arctan2(abs(u), v)
    if red:
        mane = blend([49, 33, 29], [83, 48, 36], ramp(4, 21, radius))
        roots = ramp(7.5, 11., abs(u))*ramp(16, 10, abs(v))*ramp(2., 8., w)
        mane = blend(mane, [109, 70, 47], .42*roots)
        # Warm russet made from the value of the existing red fur.
        body = blend([62, 42, 35], [116, 69, 46], ramp(70, 187, rgb[:, 0]))
        body = blend(body, [145, 98, 71], ramp(75, 146, rgb[:, 1]))
        # Where the folded wing rests on the flank its membrane was
        # projected onto the torso. Carry the ribs' coat underneath it.
        if name == "beastBody":
            body = blend(body, [111, 66, 45], kinds == 2)
    else:
        mane = blend([53, 35, 25], [124, 76, 39], ramp(2, 21, v))
        body = rgb*[.69, .63, .68]
    mane = locks(mane, angle*4.4 - .07*w, (radius-.48*w)/10., 1.17)
    if name == "beastHead" or name.startswith("horn"):
        if red:
            # Shorter hair around the lip joins the long beard at the chin.
            beard = locks(blend([56, 33, 25], [119, 73, 43], ramp(-7, -18, v)),
                          (abs(u)+v*.2)/3.6, v/7., 1.3)
            mane = blend(mane, beard, ramp(-4, -9, v)*ramp(5, 10, w))
            complexion = rgb * [.91, .90, .95]
            return blend(complexion, mane, kinds == 8)
        face = ramp(1., 12., w)*ramp(21., 10., radius)
        # Buff cheeks, muted whisker pads and an amber gaze. The orbital
        # shadow narrows as it crosses the bridge of the nose.
        cat = rgb * [.74, .72, .79]
        socket = np.hypot((abs(u)-4.4)/4.3, (v-2.7)/2.9)
        orbital = ramp(1.36, .3, socket)*ramp(7, 10, w)
        cat = blend(cat, [56, 32, 24], .41*orbital)
        spots = (np.cos(2.3*u+.87*v) > .55) & (np.cos(v*2.75) > -.14)
        pad = ramp(13, 17, w)*ramp(1.1, 3., abs(u))*ramp(-.2, -2, v)
        return blend(mane, value(cat, 1-.34*pad*spots), face)
    a, b, c = local(world, rig["beastBody"]).T
    fur = locks(body, (c+.42*b)/5.8, b/9., .47)
    if name.startswith("leg"):
        dark = body * [.5, .51, .56] if red else rgb * [.54, .46, .42]
        fur = blend(dark, fur, ramp(.03, .54, world[:, 1]))
    return blend(fur, mane, ramp(-31, -17, w)*ramp(30, 18, radius))


def paint(species, name, uvw, rig, rgb, kinds):
    part = rig[name]
    world = ((uvw-part["grid"]) @ quat_m(part["rot"]).T) * (.01375*part["scale"]) + part["pos"]
    if species == "hydra":
        return blend(rgb, hydra(name, uvw, rig, world), kinds == 10)
    elif species == "basilisk":
        result = basilisk(name, uvw, rig, world, rgb, kinds)
    elif species in ("griffin", "phoenix"):
        result = bird(name, uvw, rig, world, rgb, kinds, species == "phoenix")
    elif species == "cerberus":
        return hellhound(name, uvw, rig, world, rgb, kinds)
    else:
        result = lion(species, name, uvw, rig, world, rgb, kinds)
    # Preserve carved nostrils, eyes, metal, mouth, horns and claws. Only
    # identified beaks, crest spines and exposed teeth take a bone wash.
    keep = np.isin(kinds, (2, 3, 4, 6, 7, 9, 12))
    if species == "manticore" and (name.startswith("wing") or name == "beastBody"):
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
