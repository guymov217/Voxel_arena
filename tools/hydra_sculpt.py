"""The Hydra's visible anatomy. Work in the moving frames of the heads and necks.

Distances are in fine cells. Keep the coarse skeleton, wound depth and hit
envelope from the original solid in beast_sculpts.hydra. The two faces of
each bite have to remain legible from a much shorter gladiator's eyeline.
"""
import numpy as np
import beast_sculpts as bs


def _local(sub, R, origin):
    xyz = (sub.X - origin[0], sub.Y - origin[1], sub.Z - origin[2])
    return [sum(x * k for x, k in zip(xyz, axis)) / sub.cell for axis in R.T]


def _ramp(x):
    t = np.clip(x, 0, 1)
    return t*t*(3 - 2*t)


def _plate(phase):
    # A long convex face and a short undercut on the overlapping edge.
    t = phase % 1
    return _ramp(t / .79) - _ramp((t - .79) / .21)


def chest(S, g, body):
    """A breast shield between the front legs and two muscular shoulder caps."""
    unit = g.cell
    x, y, z = (abs(g.X) / unit, (g.Y - body[1])/unit, (g.Z - body[2])/unit)
    edge = x / (10 + 4*_ramp((z-16)/13))
    course = _plate((z+1.22*y)/6.8 - .41*edge - .18*edge**2)
    S.d -= unit * (1.23*course - .28) * _ramp((z-10)/11) * _ramp((1.15-edge)*6) * _ramp((12-y)/8)
    for s in (-1, 1):
        shoulder = bs.ell(g, (s*.52, 1.10, .68), (.34, .40, .33))
        S.add(shoulder, .085)
        # Raised overlapping scales at the insertion of the deltoid.
        for i in range(3):
            S.add(bs.ell(g, (s*(.62+.016*i), 1.266-.135*i, .713+.026*i),
                         (.25-.01*i, .128, .273)), .035)


def neck(g, source, R, a, b, half):
    """Fluted serpent mantle, with a row of ventral scutes over the soft throat."""
    u = (b-a)/np.linalg.norm(b-a)
    axes = np.column_stack((R[:, 0], u, R[:, 2]))
    sub = bs._around(g, (a, b), .54)
    x, y, z = _local(sub, axes, a)
    y -= half
    t = (y+half)/(2*half-4)
    x = abs(x)
    weight = _ramp((t-.12)/.28) * _ramp((1.10-t)/.22)
    width = np.clip(5.2-.071*y, 4., 6.6)
    edge = x/width
    course = _plate(y/5.55 - .18*edge - .27*edge**2)
    throat = (1.22*course - .37) * _ramp((1.08-edge)*6) * _ramp((z+1)/2.8)
    # A shallow web under the cheeks. Three chevrons taper into the nape,
    # leaving the vulnerable middle of each neck close to its hit volume.
    flare = _ramp((t-.46)/.48)*_ramp((1.22-t)/.21)
    rib = _plate(y/5.8 - .085*x)
    mantle = (1.42 + 1.08*rib) * flare * _ramp((x-2)/3) * _ramp((1-z)/3.8)
    source[sub.sl] -= sub.cell * (weight*throat + mantle)
    return source


def _rank(name):
    return 0 if name == "beastHead" else (1 if name in ("head1", "head2") else 2)


def _viper(x, y, z, rank):
    """Broad venom glands, a raised orbital rim and a swept crown.

    Mirroring in the head frame makes the teeth line up on all five rotated
    lattices. The longest pair of horns identifies the central head.
    """
    x = np.abs(x)
    # The outer two skulls rest at a steeper upward angle on the physical rig.
    # Let their muzzles curve down towards the arena floor.
    down = (.29 + .045*rank) * np.maximum(z, 0)
    v = y + down
    def oval(cx, cy, cz, rx, ry, rz):
        return (np.sqrt(((x-cx)/rx)**2 + ((v-cy)/ry)**2 + ((z-cz)/rz)**2)-1)*min(rx,ry)

    def rod(a, b, r0, r1):
        dx, dy, dz = np.subtract(b, a)
        q = np.clip(((x-a[0])*dx + (v-a[1])*dy + (z-a[2])*dz)/(dx*dx+dy*dy+dz*dz), 0, 1)
        return (np.sqrt((x-a[0]-dx*q)**2 + (v-a[1]-dy*q)**2 + (z-a[2]-dz*q)**2)
                - r0 - (r1-r0)*q)

    skull = oval(0, 1, -5.8, 7.1, 5.95, 9.1)
    skull = bs.smin(skull, oval(5.55, -.25, -4.4, 3.9, 4.65, 7.6), 1.7)
    skull = bs.smin(skull, oval(0, -.8, -8.9, 5.95, 6.1, 5.8), 2.)
    # Broad, flattened bridge and two upturned, flared nostrils.
    bridge = bs.smin(oval(0, .9, 3.6, 5.9, 3.6, 10.1),
                     oval(0, .05, 10.9, 4.65, 2.93, 5.35), 1.55)
    bridge = bs.smin(bridge, oval(2.25, .75, 13.04, 2.04, 2.41, 3.25), 1.25)
    bridge = np.maximum(bridge, -1.68-v)
    skull = bs.smin(skull, bridge, 1.68)
    skull = bs.smin(skull, rod((0,5.3,-5), (0,2.7,11.2), 1.92, .78), 1.)
    # Front-facing orbital recesses and brows that overhang the eyes. The eyes
    # project a little below them so they remain visible from player height.
    orbit = oval(5.62, 2.50, 2.82, 2.94, 2.15, 2.58)
    skull = bs.smax(skull, -orbit, .86)
    brow = rod((3.22,3.55,5.), (7.14,5.58,-2.2), 1.18, 1.85)
    skull = bs.smin(skull, brow, .88)
    eye = oval(5.56, 2.30, 2.14, 1.75, 1.41, 1.89)
    skull = bs.smin(skull, eye, .56)
    # Paired keratin crests with thick continuous roots. Smaller lateral fins
    # carry the line of the brow back into the mantle.
    horn = bs.smin(rod((5.2,4.33,-3.25), (7.15,7.24,-8.55), 2.37, 1.67),
                   rod((7.15,7.24,-8.55), (9.53+rank*.77,14.6-rank*1.55,-12.75), 1.68,.54), .72)
    skull = bs.smin(skull, horn, .88)
    skull = bs.smin(skull, rod((6.15,.32,-1.8),(11.58,2.67,-11.7),2.31,.62), .76)
    skull = bs.smin(skull, rod((6.33,-1.51,-3.4),(10.86,-2.58,-11.4),2.01,.56), .68)
    # The tongue is part of a broad, continuous lower jaw. The dark hinge
    # behind the gape closes the throat all the way to the neck.
    jaw = bs.smin(rod((3.94,-3.75,-4.8), (2.46,-7.35,11.75), 2.54, 1.49),
                  oval(0,-6.69,6.25,3.35,1.8,8.96), 1.16)
    jaw = bs.smin(jaw, oval(0,-7.47,11.33,3.92,1.77,4.01), 1.0)
    hinge = oval(0,-3.85,-3.12,5.86,4.18,6.12)
    skull = bs.smin(skull, hinge, 1.07)
    tooth = np.minimum(rod((3.32,-.74,10.44),(3.09,-4.54,9.75),1.26,.56),
                       rod((4.13,-.92,5.44),(4.03,-3.6,5.36),.99,.58))
    skull = np.minimum(skull, tooth)
    return bs.smin(skull, jaw, .39), (skull, jaw, horn, eye, orbit, tooth, v)


def head(S, g, R, origin, name):
    sub = bs._around(g, (origin,), .92)
    xyz = _local(sub, R, origin)
    surface, _ = _viper(*xyz, _rank(name))
    S.add(surface*g.cell, .062, sub)


def refine(name, coords, sampled):
    """Evaluate the small details directly at cell centres. Keep the sampled
    shared surface at the back of the neck, where the joints overlap."""
    x,y,z = (coords - (10,10,16) + .5).T
    d, _ = _viper(x,y,z,_rank(name))
    blend = _ramp((z+10)/6) * _ramp((y+8)/4 + _ramp((z+4)/4))
    return sampled*(1-blend) + d*blend


def features(name, coords, kd, rgb):
    x,y,z = (coords - (10,10,16) + .5).T
    x = abs(x)
    _, (skull, jaw, horn, eye, orbit, tooth, v) = _viper(x,y,z,_rank(name))
    def pigment(mask, kind, color):
        kd[mask] = kind
        rgb[mask] = color
    socket = (orbit < .85) & (z > .5)
    pigment(socket, bs.NOSE, (19,33,30))
    iris = (eye <= .1) & (z >= 2) & (v > 1.+.22*(x-5)) & (v < 3.05+.30*(x-5))
    # Kind 12 has its own warm light in the shader, peaking at 2.6x.
    pigment(iris, bs.GLOW_KIND, (132,62,13))
    pigment(iris & (x < 5.1), bs.GLOW_KIND, (185,101,27))
    pigment((z > 14.25) & (abs(x-2.4)<1.) & (abs(v-1.15)<1.1), bs.NOSE, (17,23,20))
    horn_cells = (horn < .13) & (y > 5.72)
    rgb[horn_cells] = np.array([100,72,45]) + np.clip((y[horn_cells,None]-6.)/5.,0,1)*[102,106,86]
    kd[horn_cells] = bs.BONE
    # The hinge and underside of the jaw form a single moving skin.
    moving = (z >= -4.0) & (((jaw < skull) & (jaw < 1.)) | ((y < -6.) & (x < 4.) & (z < 0.)))
    mouth = (z > -.5) & (v < -1.12) & (v > -6.6) & (x < 2.5)
    pigment(mouth & ~moving, bs.MOIST, (54,15,20))
    pigment(mouth & moving, bs.MOIST, (101,28,36))
    fang = (tooth <= .06) & (v < -1.5) & ~moving
    pigment(fang, bs.BONE, (217,189,142))
    return moving
