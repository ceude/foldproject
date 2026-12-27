"""What happens when in the DIY film: seven boxes, one sheet of paper each. Read by craft.py, which draws, and by diy.py, which puts it together. Seconds, unless it says beats."""
BEAT = .5 # 120 a minute
# name of the box: how long it is (beats), the word on it, how it folds (when, how far), what else happens
SHOTS = {
    "gift": dict(long=12, title="Gift box", fold=[(1.75, 0), (2.55, .30), (3.05, .30), (3.70, .605), (4.20, .605), (5.10, 1)], cut=(0, 1.25), waste=1.30, glue=(2.55, 2.95, 3.55), goods=3.70, zoom=(3.70, 4.95), closer=(1.40, 2.45, 262)),
    "pillow": dict(long=8, title="Pillow box", fold=[(.70, 0), (1.35, .42), (1.70, .42), (2.15, .69), (2.62, .69), (3.15, 1)], waste=.25, glue=(1.32, 1.65, 2.05), goods=2.02, tie=3.20),
    "popcorn": dict(long=8, title="Popcorn cup", fold=[(.70, 0), (1.25, .55), (1.65, .55), (2.15, 1)], waste=.25, glue=(1.25, 1.60, 2.05), goods=2.15),
    "pyramid": dict(long=8, title="Pyramid box", fold=[(.70, 0), (1.45, .52), (1.80, .52), (2.45, 1)], waste=.25, goods=1.45, tie=2.62),
    "cracker": dict(long=8, title="Candy box", fold=[(.70, 0), (1.15, .21), (1.45, .21), (1.92, .61), (2.78, .61), (3.16, 1)], waste=.25, glue=(1.15, 1.42, 1.88), goods=1.84, tie=3.20, aside=(1.30, 2.62, 21, 1.17)),
    "milk": dict(long=10, title="Milk carton", fold=[(.70, 0), (1.05, .19), (1.38, .19), (1.80, .365), (2.10, .45), (2.60, .665), (2.92, .765), (3.36, .765), (3.95, 1)], waste=.25, glue=(1.05, 1.34, 1.75), goods=2.90, tie=4.05),
    "house": dict(long=10, title="House box", fold=[(.70, 0), (1.20, .238), (1.55, .238), (2.05, .455), (2.60, .455), (3.10, .67), (3.90, 1)], waste=.25, glue=(1.20, 1.50, 2.0), roof=(2.05, 2.35, 3.0), goods=2.05),
}
HOOK = 5; ALL = 5; CARD = 10 # beats
ORDER = list(SHOTS)
def start(n):
    """The beat on which a box begins."""
    return HOOK + sum(SHOTS[q]["long"] for q in ORDER[:ORDER.index(n)])
END = HOOK + sum(q["long"] for q in SHOTS.values()) + ALL + CARD
FPS = 30
# from then on nothing moves any more
STILL = {"gift": 5.13, "pillow": 3.50, "popcorn": 3.60, "pyramid": 3.0, "cracker": 3.67, "milk": 4.27, "house": 3.97}
def drawn(n, f):
    """The number of the picture that is there at that moment: what stands still is drawn once."""
    if n not in SHOTS: return 0
    return 0 if "cut" not in SHOTS[n] and f / FPS < SHOTS[n]["waste"] else min(f, round(STILL[n] * FPS))
