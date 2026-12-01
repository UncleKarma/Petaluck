"""Bake linear thin-petal surface data from the production neutral petal UV field."""
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
ROSE = ROOT / 'app/src/main/assets/rose'
OUT = ROOT / 'art/PetalMaterial/Sources/Textures'


def bake():
    neutral = Image.open(ROSE / 'neutral.png').convert('L')
    assert neutral.size == (512, 512)
    # Remove broad pigment gradients, keeping the fibrous ridges for normal detail.
    smooth = np.asarray(neutral.filter(ImageFilter.GaussianBlur(1.1)), dtype=float)
    broad = np.asarray(neutral.filter(ImageFilter.GaussianBlur(8)), dtype=float)
    relief = np.clip((smooth - broad) / 24, -1, 1)
    dy, dx = np.gradient(relief)
    normal = np.stack((-dx, dy, np.ones_like(dx)), axis=-1)
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
    Image.fromarray(np.rint(127.5 * (normal + 1)).astype('uint8')).save(OUT / 'PetalNormal.png')

    # Root is at V=1. Thin rims transmit more light than the base and raised veins.
    v = np.linspace(0, 1, neutral.height)[:, None]
    ao = 0.98 - 0.08 * np.maximum(-relief, 0) - 0.04 * v
    roughness = 0.59 + 0.07 * v - 0.09 * relief
    u = np.linspace(0, 1, neutral.width)[None, :]
    # Build optical density from the whole blade. The centre stays translucent
    # while the attachment grows denser. Both mirrored pigment UVs use this field.
    across = np.sin(np.pi*u)
    blade = across * v*(2-v)
    root = v**3.5
    veins = .055*np.maximum(relief, 0)
    thickness = .035 + .18*blade*(1-root) + .57*root + veins
    roughness += .07*(1-blade)*(1-root)
    surface = np.stack((ao, roughness, np.zeros_like(ao), thickness), axis=-1)
    Image.fromarray(np.rint(255 * surface).astype('uint8')).save(OUT / 'PetalORMT.png')


if __name__ == '__main__':
    bake()
