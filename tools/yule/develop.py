"""From light to a picture: glow around what is bright, then the film curve. Linear in, 8 bit out."""
import glob, os, sys
import numpy as np
import OpenEXR
import PyOpenColorIO as ocio
from scipy.ndimage import gaussian_filter, zoom

def read(path, names=None):
    """The layers of an EXR file, as height × width × channels."""
    out = {k: v.pixels.astype(np.float32) for p in OpenEXR.File(path).parts for k, v in p.channels.items()}
    return out if names is None else [out[n] for n in names]
_cpu = {}
def curve(look="AgX - Medium High Contrast"):
    if look not in _cpu:
        import importlib.util; root = os.path.dirname(importlib.util.find_spec("bpy").origin); k = ocio.Config.CreateFromFile(glob.glob(root + "/*/datafiles/colormanagement/config.ocio")[0])
        t = ocio.DisplayViewTransform(src=ocio.ROLE_SCENE_LINEAR, display="sRGB", view="AgX"); v = ocio.LegacyViewingPipeline(); v.setDisplayViewTransform(t); v.setLooksOverrideEnabled(True); v.setLooksOverride(look)
        _cpu[look] = v.getProcessor(k).getDefaultCPUProcessor()
    return _cpu[look]
def glow(a, k=1.0, over=1.0):
    """What a lens adds around lamps: a small bright halo and a wide faint one, in the colour of the lamp."""
    h = a.shape[0] / 1920; b = np.minimum(np.maximum(a - over, 0), 30); out = np.zeros_like(a); H, W = a.shape[:2]
    for r, w, q in ((3.2, .16, 1), (10, .10, 2), (32, .055, 4), (95, .035, 8)):
        q = q if min(H, W) > 700 else max(1, q // 2); s = b[: H // q * q, : W // q * q].reshape(H // q, q, W // q, q, 3).mean((1, 3)); g = np.stack([gaussian_filter(s[..., c], r * h / q) for c in range(3)], -1)
        if q > 1: g = zoom(g, (H / g.shape[0], W / g.shape[1], 1), order=1, grid_mode=True, mode="nearest")
        out += w * g[:H, :W]
    return a + k * out
def picture(a, stops=0.0, k=1.0, look="AgX - Medium High Contrast", sat=1.0, grain=None):
    a = glow(np.maximum(a, 0) * 2 ** stops, k)
    if sat != 1: l = a @ np.array([.2126, .7152, .0722], np.float32); a = np.maximum(l[..., None] + (a - l[..., None]) * sat, 0)
    b = np.ascontiguousarray(a, np.float32).copy(); curve(look).applyRGB(b)
    if grain is not None: b = b + grain
    return (np.clip(b, 0, 1) * 255 + .5).astype(np.uint8)
if __name__ == "__main__":
    from PIL import Image
    c = read(sys.argv[1]); a = sum(c.values()) if "steady" in c else c.get("Combined", c.get("RGBA", c.get("ViewLayer.Combined", c.get("RGB")))); a = a if a is not None else next(iter(c.values())); Image.fromarray(picture(a[..., :3], float(sys.argv[3]) if len(sys.argv) > 3 else 0, sat=float(sys.argv[4]) if len(sys.argv) > 4 else 1)).save(sys.argv[2])
