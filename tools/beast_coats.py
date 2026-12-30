"""Bake optional rest-pose colours into the original sculpt, without resampling its geometry.

Run from the repository root with Python, numpy and scipy. Editing a coat only
requires 'python3 tools/beast_coats.py [species ...]', not a complete resculpt.
"""
import base64
import json
from pathlib import Path
import sys
import numpy as np
from scipy.spatial import cKDTree

from dragon_coat import blend, ramp, scales
from beast_sculpts import quat_m


def python_skin(name, uvw, rig, rgb, kinds):
    # Dark saddles with warm centres wrap around the bright belly. Retain
    # the authored markings at rib height, including the dark eye stripe.
    x, y, z = (uvw - rig[name]['grid']).T
    a = np.arctan2(abs(x), y)
    length = z
    if name == 'neck':
        a = np.arctan2(abs(x), -z)
        length = y
    if name == 'beastHead':
        outer = ramp(2, 7, abs(x))
        stripe = ramp(2.6, .7, abs(y-1.5+.14*z))*ramp(8, 1, z)*outer
        skin = blend(rgb*.87, [46, 29, 24], stripe*.74)
        skin = scales(skin, x/4, z/4, .53)
    elif name == 'tongue':
        return rgb
    else:
        side = ramp(1.8, 2.45, a)
        ridge = .5+.5*np.cos(.33*length+1.35*np.cos(2*a))
        skin = blend(rgb*.76, [176, 110, 50], .47*ridge)
        skin = scales(skin, a*2.55, length/3.6, .8)
        belly = blend([120, 83, 49], [207, 174, 111], ramp(.05,.32,(length/4+.05*abs(x))%1))
        skin = blend(skin, belly, side)
    return blend(skin, rgb, kinds == 2)


def crocodile(name, uvw, rig, rgb, kinds):
    part = rig[name]
    x, y, z = (uvw - part['grid']).T
    # Tie the dorsal plates to the body frame so each articulated section
    # picks up the same rows along the spine.
    unit = .0275 * part['scale'] / 2
    world = (uvw - part['grid']) @ quat_m(part['rot']).T * unit + part['pos']
    row = world[:, 2] / .145
    around = np.arctan2(abs(x), y)
    base = blend(rgb*.81, [69,76,44], ramp(-4, 3, y)*.54)
    base = scales(base, around*(1.8 if name.startswith('tail') else 3.3), row, .75)
    if name.startswith('leg'):
        base = blend(rgb*.79, base, .46)
    elif name == 'beastHead':
        # Raised brow and a recessed stripe above the jawline.
        brow = ramp(1, 4, abs(x))*ramp(5, -3, z)
        base = blend(base, [42,40,24], brow*ramp(2.5,.5,abs(y-1+.09*z)))
        base = blend(base, [165,139,72], brow*ramp(2.4,.3,abs(y-3+.09*z))*.65)
    else:
        col = abs(x)/5.8
        seam = np.minimum((row+.08*col)%1, (1-row-.08*col)%1)
        width = abs(col%1-.5)
        facet = ramp(.04,.34,seam)*ramp(.49,.19,width)
        scute = blend([42,42,28], [122,113,60], facet)
        base = blend(base, scute, ramp(1.5,.74,around)*ramp(3.3,2.2,col))
    return np.where((kinds==8)[:,None], base, rgb)


def chitin(species, name, uvw, rig, rgb, kinds):
    x, y, z = (uvw - rig[name]['grid']).T
    q = uvw / (2*np.array(rig[name]['grid']))
    if species == 'spider':
        # Blue-black velvet and oxblood chevrons following the rump.
        value = .5+.5*np.sin(.46*z + .5*abs(x) + .23*y)
        shell = blend([20,16,22], [54,43,48], .61*value)
        if name == 'abdomen':
            band = (z - .66*abs(x) + .17*y)/8
            arc = ramp(1, .74, abs(band-np.round(band)) * 3.5)
            mask = ramp(-1, 9, y)*ramp(16, 9, abs(x))*ramp(18,12,abs(z))
            shell = blend(shell, [127,35,24], arc*mask)
            shell = blend(shell, [164,40,20], ramp(69,130,rgb[:,0])*.85)
        if name.startswith('leg'):
            # The distal upper leg and proximal shin meet at the same hinge.
            # A dark flexible join between two burnished russet cuffs.
            distance = abs((1-q[:,1]) if name.endswith('Lo') else q[:,1])
            cap = ramp(.23, .065, distance)
            lip = ramp(.064, .018, abs(distance-.115))
            shell = blend(shell, [93, 47, 28], cap*.83)
            shell = blend(shell, [138, 80, 45], lip*.73)
            shell = blend(shell, [26, 20, 21], ramp(.072, .014, distance))
        return np.where((kinds==11)[:,None],shell,rgb)
    # A desert scorpion. Tawny overlapping plates with a recessed edge,
    # burnt red pincers and a dark sting distinct from the segmented tail.
    base = rgb*.77
    if name.startswith('leg'):
        joint = ramp(.32,.05,np.minimum(q[:,1], 1-q[:,1]))
        base = blend(base, [90,51,30], joint*.72)
    elif name.startswith('claw'):
        base = blend(base, [154,65,26], ramp(.12,.6,q[:,2])*.85)
        base = blend(base, [44,26,24], ramp(.66,.99,q[:,2]))
    elif name == 'stinger':
        base = blend([38,23,20], [121,54,23], q[:,1])
    else:
        plate = (z/6 + .0035*x*x)%1
        base *= (.78+.34*ramp(.12,.57,plate))[:,None]
        base += (ramp(.52,.82,plate)*ramp(1,.84,plate))[:,None]*[26,19,9]
    return np.where((rgb.max(axis=1)<19)[:,None], rgb, base)


def ostrich(name, uvw, rig, rgb, kinds):
    x, y, z = (uvw - rig[name]['grid']).T
    if name in ('wingL','wingR','beastBody','plume'):
        # Swept layers of ivory primaries emerge under the dark coverts.
        run = z-.47*y+.04*y*y
        seam = np.cos(run*1.12 + .12*np.sin(y))
        pale = ramp(80, 160, rgb.mean(axis=1))
        ink = blend([25,20,22], [58,45,35], ramp(-10,12,y))
        quill = blend([126,111,98], [195,177,145], ramp(-6,5,-y))
        feathers = blend(ink, quill, pale)
        feathers *= (.94+.13*seam)[:,None]
        return np.where((kinds==8)[:,None], feathers, rgb*.78)
    if name.startswith('leg'):
        fold = ramp(.36,.08,(y/3+.05*z)%1)
        return rgb*(.79-.115*fold)[:,None]
    return blend(rgb*.78, [71,47,35], (kinds==2)*.36)


def paint(species, name, uvw, rig, rgb, kinds):
    if species == 'ostrich':
        return ostrich(name, uvw, rig, rgb, kinds)
    if species in ('spider','scorpion'):
        return chitin(species, name, uvw, rig, rgb, kinds)
    if species == 'crocodile':
        return crocodile(name, uvw, rig, rgb, kinds)
    if species == 'python':
        return python_skin(name, uvw, rig, rgb, kinds)
    import mammal_coats
    import mythic_coats
    for artist in (mammal_coats, mythic_coats):
        if species in artist.SPECIES:
            return artist.paint(species, name, uvw, rig, rgb, kinds)
    raise KeyError(species)


def encode(samples):
    if not np.isfinite(samples).all():
        raise ValueError('Non-finite coat sample')
    colors = np.clip(np.rint(samples),0,255).astype(np.uint32)
    packed = (colors[:,0]<<16) | (colors[:,1]<<8) | colors[:,2]
    return base64.b64encode(packed.astype('<u4').tobytes()).decode('ascii')


def bake(species, parts, sp):
    rig = {p['name']:p for p in sp['parts']}
    for name, part in parts.items():
        cells = np.asarray(part['cells']).reshape(-1,9)
        uvw = cells[:, :3]+.5
        kinds = (cells[:,8]>>24)&63
        rgb = ((cells[:,8,None]>>[16,8,0])&255).astype(float)
        fine = paint(species, name, uvw, rig, rgb.copy(), kinds)
        # Never project glowing eyes, flesh or mouth colours onto nearby skin.
        protect = np.isin(kinds,[7,9,12])
        fine[protect] = rgb[protect]
        part['scales'] = encode(fine)
        # The classic surface is indexed by original grid coordinate. Pick
        # the nearest authored skin swatch even where the two outlines differ.
        use = ~protect & (kinds != 6) & ((kinds!=2) | (rgb.max(axis=1)>64))
        if name.startswith(('horn', 'tusk')):
            use |= kinds == 6
        if not use.any():
            use = ~protect if not protect.all() else np.ones(len(kinds),bool)
        grid = np.indices(rig[name]['grid']).reshape(3,-1).T*2.+1
        nearest = cKDTree(uvw[use]).query(grid)[1]
        part['classic_scales'] = encode(fine[use][nearest])


if __name__ == '__main__':
    beasts = json.loads(Path('data/beasts.json').read_text())
    beasts.update(json.loads(Path('data/beasts_myth.json').read_text()))
    for species in sys.argv[1:] or sorted(beasts.keys()-{'dragon'}):
        sp = beasts[species]
        path = Path('data/fine_beasts', species+'.json')
        d = json.loads(path.read_text())
        bake(species, d['parts'], beasts[sp.get('as',species)])
        tmp = path.with_suffix('.tmp')
        tmp.write_text(json.dumps(d,separators=(',',':')))
        tmp.replace(path)
        print(species, len(d['parts']), flush=True)
