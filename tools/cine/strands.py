"""Mechones para el pelaje, en una lámina que se repite: R = largo de cada pelo, G = número al
azar de ese pelo, B = para qué lado se junta el mechón.  Uso: python3 strands.py SALIDA"""
import sys
import numpy as np
from PIL import Image
n, rng = 256, np.random.default_rng(5)
h, g = np.zeros((n, n)), np.full((n, n), .5)
side = 27
for i in range(side * side):  # uno por casilla, corrido: parejo pero sin cuadrícula
    x, y = ((i % side + rng.random()) / side * n, (i // side + rng.random()) / side * n)
    r, tall, tone = rng.uniform(6.2, 9.0), rng.uniform(.50, 1.0), rng.random()
    X, Y = np.meshgrid(np.arange(-14, 15), np.arange(-14, 15)); d = np.hypot(X, Y) / r
    q = np.clip(1 - d ** .95, 0, 1) * tall
    a, b = (int(y) + Y) % n, (int(x) + X) % n
    up = q > h[a, b]; h[a, b] = np.where(up, q, h[a, b]); g[a, b] = np.where(up, tone, g[a, b])
f = np.fft.fft2(rng.random((n, n))); k = np.hypot(*np.meshgrid(np.fft.fftfreq(n), np.fft.fftfreq(n))) * n
c = np.real(np.fft.ifft2(f * np.exp(-(k / 7) ** 2) * (k > 0))); c = (c - c.min()) / (c.max() - c.min())
Image.fromarray((np.dstack([h, g, c]) * 255).astype('uint8')).save(sys.argv[1] + '/strand.png')
print(h.mean())
