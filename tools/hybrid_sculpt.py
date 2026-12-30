"""Anatomy on the drawing layer of three mythological cats.

The existing solids still supply contact, tissue and the nearest damage
voxel. All coordinates are metres in the rest pose unless noted otherwise.
"""
from types import SimpleNamespace

import numpy as np
from scipy.ndimage import map_coordinates

from beast_sculpts import (
    BONE, FUR, GLOW_KIND, MOIST, NOSE, SCALE_KIND, _around, _limb_ends,
    _part_info, _feather, cap, ell, smin, smax,
)
from dragon_coat import ramp


def _wings(g, info, distance, col, kind, feathered):
    """Bend the existing individual flight feathers or bat fingers as a
    single continuous sheet. The arc peaks at the wrist and the trailing
    edge hangs below it. Pin the first few cells to the shoulder blade."""
    for side in ("wingL", "wingR"):
        rot, pos, half, joint = info[side][:4]
        normal = rot[:, 1]
        span = (pos - joint) / half[0]
        u = ((g.X-joint[0])*span[0] + (g.Y-joint[1])*span[1]) / (2*half[0])
        v = (g.Z-joint[2])/half[2]
        w = (g.X-pos[0])*normal[0] + (g.Y-pos[1])*normal[1]
        near = (u > .07) & (abs(v) < 1.27) & (abs(w) < .52)
        u, v, w = u[near], v[near], w[near]
        root = ramp(.07, .30, u)
        elbow = np.exp(-((u-.48)/.24)**2)
        arch = .13*elbow + .14*v - .18*np.maximum(0, -v)**2 - .09*ramp(.72, 1., u)
        if not feathered:
            arch *= .72
        # Round the leading edge, leaving the fingers and barbs free.
        thick = 1 + .55*ramp(-.3, .55, v)*ramp(.88, .42, u)
        offset = root * (w - (w-arch)/thick)
        points = np.array(np.nonzero(near)) - normal[:, None]*offset/g.cell
        distance[near] = map_coordinates(distance, points, order=1, mode='nearest')
        kind[near] = map_coordinates(kind, points, order=0, mode='nearest')
        for channel in np.moveaxis(col, -1, 0):
            channel[near] = map_coordinates(channel, points, order=0, mode='nearest')

        if feathered:
            # A bent sheet only a cell thick can lose whole strips on a
            # second sampling pass. Lay broader vanes *on the bend*, with
            # a full width and minimum thickness on the new lattice.
            uw = u*half[0]*2
            vw = v*half[2]
            plane = w - root*arch
            fan = np.full_like(u, np.inf)
            for i in range(8):
                a = .074 + .111*i
                tip = (a+.105, -.515-.031*np.sin(i*.85))
                f = _feather(uw, vw, plane+.008*(i%2), (a, .105), tip,
                             .097, .071, .047)
                fan = np.minimum(fan, f)
            # Long primaries run from the hand back towards the elbow.
            # Only the ends separate, with a curved scallop at each tip.
            for i, tip in enumerate(((1.08, -.48), (1.24, -.42), (1.40, -.33),
                                     (1.56, -.21), (1.69, -.065),
                                     (1.81, .091), (1.86, .244))):
                f = _feather(uw, vw, plane-.009*(i%2), (.736+.077*i, .16+.013*i),
                             tip, .14, .067, .044)
                fan = np.minimum(fan, f)
            # Trim the old narrow distal spines, retaining the wrist and
            # coverts. The sheath joins the pinions from above.
            old = distance[near]
            trim = np.minimum(ramp(.075, .23, u), np.maximum(
                ramp(.61, .79, u), ramp(.11, -.18, v)))
            old = np.maximum(old, -.184+.38*trim)
            tint = (fan < old) & (fan < .055)
            pigment = col[near]
            pigment[tint] = [.44, .30, .19]
            col[near] = pigment
            kinds = kind[near]
            kinds[tint] = FUR
            kind[near] = kinds
            distance[near] = smin(old, fan, .033)


def _griffin(g, info, distance, col, kind):
    _wings(g, info, distance, col, kind, True)
    # A broad keel rising into the throat. Overlapping hackles point away
    # from the beak, filling the transition from the neck into the breast.
    patch = _around(g, [(0, 1.72, .74)], .82)
    h = SimpleNamespace(X=abs(patch.X), Y=patch.Y, Z=patch.Z)
    chest = ell(h, (0, 1.65, .60), (.473, .51, .495))
    chest = smin(chest, cap(h, (0, 1.77, .83), (0, 2.14, 1.20), .375, .253), .095)
    for i in range(4):
        start = (.122+.037*i, 2.22-.098*i, 1.225-.056*i)
        tip = (.29+.043*i, 2.11-.119*i, .904-.063*i)
        chest = smin(chest, cap(h, start, tip, .111, .029), .037)
    old = distance[patch.sl]
    new = (chest < old) & (chest < .04)
    col[patch.sl][new] = [.76, .705, .61]
    kind[patch.sl][new] = FUR
    old[:] = smin(chest, old, .066)
    # Swept crown and short cheek feathers, the tips lying against the
    # neck. Keep the eye sockets clear from below and from the side.
    patch = _around(g, [info["beastHead"][1]], .56)
    h = SimpleNamespace(X=abs(patch.X), Y=patch.Y, Z=patch.Z)
    plume = cap(h, (.123, 2.346, 1.24), (.175, 2.48, .982), .089, .033)
    for i in range(3):
        feather = cap(h, (.147, 2.25-.087*i, 1.3), (.305, 2.276-.109*i, .986),
                      .091, .027)
        plume = smin(plume, feather, .023)
    old = distance[patch.sl]
    new = (plume < old) & (plume < .04)
    col[patch.sl][new] = [.72, .65, .55]
    kind[patch.sl][new] = FUR
    old[:] = smin(old, plume, .055)
    # A real bend in the talons. Draw in each toe's own forward direction
    # and leave the tips clear of the sand throughout the planted pose.
    for name in ("legFRLo", "legFLLo"):
        sole = _limb_ends(info, name)[1] - [0., 0., .02]
        patch = _around(g, [sole], .43)
        for angle in (-.55, 0., .55):
            f = np.array([np.sin(angle), 0, np.cos(angle)])
            pad = sole + (.205 if angle == 0. else .173)*f + [0., .035, 0.]
            bend = pad + .071*f + [0., .021, 0.]
            tip = bend + .051*f - [0., .067, 0.]
            toe = cap(patch, pad-.072*f, pad, .036, .031)
            hook = smin(cap(patch, pad, bend, .029, .025),
                        cap(patch, bend, tip, .025, .009), .018)
            old = distance[patch.sl]
            new = (toe < old) & (toe < .02)
            col[patch.sl][new] = [.65, .415, .15]
            kind[patch.sl][new] = SCALE_KIND
            new = (hook < .014) & (hook < toe+.004)
            col[patch.sl][new] = [.154, .116, .091]
            kind[patch.sl][new] = BONE
            old[:] = smin(old, smin(toe, hook, .008), .012)


def sculpt(name, sp, g, solid, col, kind):
    info = _part_info(sp)
    visual = solid.copy()
    if name == "griffin":
        _griffin(g, info, visual, col, kind)
    elif name == "manticore":
        _wings(g, info, visual, col, kind, False)
        _manticore(g, info, visual, col, kind)
    else:
        _chimera(g, info, visual, col, kind)
    return visual, col, kind


def _manticore(g, info, distance, col, kind):
    """A human brow and hooked nose, but with the cheek ruffs and sabres
    of the cat. Work in fine head cells so the teeth and eyes read in play."""
    centre = info["beastHead"][1]
    patch = _around(g, [centre], 24*g.cell)
    x = abs(patch.X - centre[0])/g.cell
    y = (patch.Y - centre[1])/g.cell
    z = (patch.Z - centre[2])/g.cell
    h = SimpleNamespace(X=x, Y=y, Z=z)
    shell = distance[patch.sl]/g.cell
    # Remove the old face, including the straight edge across the forehead.
    recess = ell(h, (0, 0, 13), (12.2, 14.8, 12.5))
    shell = smax(shell, -recess, 1.5)
    brow = cap(h, (.95, 5.35, 12.25), (7.8, 7.4, 8.1), 1.65, 1.82)
    temples = ell(h, (6.2, 4.55, 5.2), (4.8, 6.6, 5.1))
    skull = ell(h, (0, 3.35, 3.25), (10, 9.6, 9.1))
    skull = smin(skull, temples, 1.9)
    skull = smin(skull, brow, .93)
    cheeks = cap(h, (4.1, .25, 10.95), (8.39, 1.55, 7.63), 1.96, 2.34)
    jaw = cap(h, (8.38, -.98, 6.12), (3.9, -7.97, 8.88), 2.5, 2.33)
    skull = smin(skull, smin(cheeks, jaw, 1.6), 1.75)
    # The eyes turn around the head rather than facing straight forward.
    u = .85*(x-4.51)-.53*(z-10.88)
    dep = .53*(x-4.51)+.85*(z-10.88)
    lid = y-2.97-.25*u
    socket = np.sqrt((u/3.76)**2+(lid/2.0)**2+((dep-.68)/2.36)**2)-1
    skull = smax(skull, -2*socket, .38)
    eye = np.sqrt((u/2.03)**2 + (lid/1.06)**2 + (dep/1.4)**2)-1
    skull = np.minimum(skull, eye)
    nose = cap(h, (.0, 5.2, 11.5), (0., -.98, 15.31), 1.29, 1.87)
    nose = smin(nose, ell(h, (1.71, -1.25, 13.9), (1.47, 1.28, 1.4)), .6)
    nostril = ell(h, (1.83, -1.87, 15.05), (.89, .71, .85))
    skull = smin(skull, smax(nose, -nostril, .28), .7)
    muzzle = ell(h, (0, -3.6, 9.18), (6.96, 4.27, 4.65))
    chin = ell(h, (0, -8.34, 8.98), (5.97, 3.37, 4.3))
    skull = smin(skull, smin(muzzle, chin, 1.3), 1.33)
    # Cut back the upper lip and leave a dark throat behind the two tusks.
    mouth = ell(h, (0, -5.62, 13.), (6.33, 1.81, 5.58))
    skull = smax(skull, -mouth, .43)
    tusk = cap(h, (4.32, -3.12, 12.58), (4.48, -6.56, 13.38), 1.21, .89)
    tusk = smin(tusk, cap(h, (4.48, -6.56, 13.38), (4.34, -8.84, 12.95), .89, .48), .42)
    skull = np.minimum(skull, tusk)
    # Long swept sideburns overlap the cheekbones. A forked beard brings the
    # jaw forward from the collar and catches a narrow line of warm light.
    locks = cap(h, (8.87, 5.06, 7.75), (15.27, 8.64, 2.98), 2.91, .84)
    for i in range(3):
        lock = cap(h, (8.8-.64*i, 1.5-3.94*i, 8.8+.37*i),
                   (15.21-1.3*i, -2.47-5.22*i, 4.31+i), 2.68, .77)
        locks = smin(locks, lock, .78)
    beard = cap(h, (3.2, -9.89, 9.57), (1.24, -18.41, 9.13), 3.25, 1.04)
    locks = smin(locks, beard, 1.)
    sculpt = smin(skull, locks, 1.)
    distance[patch.sl] = smin(shell, sculpt, 1.25)*g.cell
    # Warm ochre skin with darker temples, swept brows and two planes
    # of light on the forehead and cheek. Recesses stay deep in sunlight.
    tone = .72 + .25*ramp(6, 14, z) - .16*ramp(4, 9, x)
    tone += .13*ramp(1.4, .19, abs(cheeks)) + .09*ramp(1.3, .21, abs(brow))
    tone -= .24*ramp(.64, -.3, socket)
    tone -= .19*ramp(1.5, .13, abs(x-3.2+.51*(y+2)))*ramp(1, -2, y)
    skin = (skull < shell+.28) & (locks > skull-.54) & (z > 4.5)
    skin &= y < 9.67 - .066*(x-3.1)**2
    skin &= (y > -7.1 + .42*x) & (x < 9.52 - .31*abs(y-.4))
    color, k = col[patch.sl], kind[patch.sl]
    # All signs of the previous face belong to the mane outside this mask.
    hair = (recess < 2) | (locks < .57)
    color[hair] = [.24, .13, .092]
    k[hair] = FUR
    color[skin] = tone[skin, None]*[.655, .439, .287]
    k[skin] = 0
    for mask, rgb, material in [
        ((socket < .25) & (lid > -.12), [.118, .07, .046], NOSE),
        ((brow < .44) & (y < 5.88+.33*x), [.18, .084, .051], FUR),
        (nostril < .53, [.122, .058, .041], NOSE),
        (mouth < .61, [.149, .044, .038], MOIST),
        ((tusk < .19) & (y < -3.6), [.796, .682, .472], BONE),
        (eye < .12, [.86, .514, .167], GLOW_KIND),
    ]:
        color[mask], k[mask] = rgb, material


def jaw_mask(cells):
    """The tusks stay with the top lip when the beard follows the chin."""
    _, y, z = cells[:, :3].T + .5
    enamel = (cells[:, 8] >> 24) & 63 == BONE
    return (z >= 22.) & (y < 18.4) & ~enamel


def _chimera(g, info, distance, col, kind):
    """Separate the billy goat's profile from the lion's mane. Lift the
    goat's forehead, keep his beard clear of the lion's ears and open up
    the silhouette between the two horns. Keep the snake over the rump."""
    x, y, z = abs(g.X), g.Y, g.Z
    # Displace along the neck, then cast the horns slightly outwards.
    # Pull the lion's mane into a parting underneath the chin.
    rise = ramp(2.12, 2.79, y)*ramp(.92, .53, z)*ramp(-.94, -.7, z)
    rise *= ramp(.08, .42, y-2.05 - .58*np.maximum(0, z-.14))
    spread = ramp(3.23, 3.62, y)*rise
    parting = ramp(2.1, 2.52, y)*ramp(2.72, 2.52, y)*ramp(.37, .9, z)*ramp(.5, .04, x)
    # Target coordinates use the goat and lion as two distinct surfaces:
    # separate them at the front tip of the beard before interpolating.
    neck = (rise > 0) & (y > 2.47 + .41*np.maximum(z-.07, 0))
    offset = np.where(neck, .114*rise, -.131*parting)
    region = offset != 0
    coords = np.asarray(np.nonzero(region), float)
    coords[0] -= .102*spread[region]*np.sign(g.X[region])/g.cell
    coords[1] -= offset[region]/g.cell
    distance[region] = map_coordinates(distance, coords, order=1, mode='nearest')
    kind[region] = map_coordinates(kind, coords, order=0, mode='nearest')
    for channel in np.moveaxis(col, -1, 0):
        channel[region] = map_coordinates(channel, coords, order=0, mode='nearest')

    # The trapezius sweeps down to the same shoulder blade as the lion.
    # A short brush of coarse hair marks the front edge of this neck.
    patch = _around(g, [info["goatNeck"][1]], .89)
    h = SimpleNamespace(X=abs(patch.X), Y=patch.Y, Z=patch.Z)
    back = cap(h, (.05, 2.65, .025), (.27, 2., .404), .156, .227)
    ruff = cap(h, (.06, 2.7, .005), (.08, 2.21, -.32), .132, .112)
    for i in range(3):
        tuft = cap(h, (.084, 2.73-.161*i, .019), (.217+.048*i, 2.51-.166*i, -.106),
                   .094, .027)
        ruff = smin(ruff, tuft, .037)
    fold = smin(back, ruff, .089)
    old = distance[patch.sl]
    new = (fold < old) & (fold < .035)
    col[patch.sl][new] = [.36, .25, .175]
    kind[patch.sl][new] = FUR
    old[:] = smin(old, fold, .055)
    # Flared ear with a folded rim. The broad base is continuous with
    # the cranium, the tips clear of the horn roots.
    ear = cap(h, (.132, 3.076, .115), (.376, 3.196, .027), .081, .025)
    cup = cap(h, (.211, 3.11, .151), (.348, 3.175, .077), .05, .026)
    ear = smax(ear, -cup, .019)
    new = (ear < old) & (ear < .025)
    col[patch.sl][new] = [.262, .18, .13]
    kind[patch.sl][new] = FUR
    old[:] = smin(old, ear, .036)
    # Narrow hood behind the head of the viper, above the existing hinge.
    patch = _around(g, [info["snakeHead"][1]], .545)
    h = SimpleNamespace(X=abs(patch.X), Y=patch.Y, Z=patch.Z)
    hood = cap(h, (.087, 3.18, -1.47), (.173, 3.47, -1.49), .052, .093)
    old = distance[patch.sl]
    new = (hood < old) & (hood < .032)
    col[patch.sl][new] = [.18, .236, .136]
    kind[patch.sl][new] = SCALE_KIND
    old[:] = smin(old, hood, .048)


def amber_eyes(xyz, kinds, rgb):
    """Reserve a dark pupil on the upper iris. On the tilted socket the
    iris projects only three cells across after sampling."""
    x, y, _ = (xyz + .5).T
    iris = kinds == GLOW_KIND
    pupil = iris & (abs(x-22) == 4.5) & (y > 27)
    rgb[iris] = (154, 85, 30)
    kinds[pupil] = NOSE
    rgb[pupil] = (24, 16, 12)
