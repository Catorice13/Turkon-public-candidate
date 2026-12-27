"""Three alternative dry confirmations, all driven by the same soft bag impact."""
import numpy as np
from scipy.ndimage import uniform_filter1d

from room_foley import EXPORT, RATE, band, render, rms

TAKES = {name: ("bag/drop", (0,), duration) for name, duration in
         (("rise", .318), ("lift", .298), ("catch", .184))}


def unit(x):
    return x / max(1e-7, rms(x))


def process(raw, name, seed, duration):
    energy = uniform_filter1d(raw*raw, 144, mode="constant")
    start = max(0, np.argmax(energy > energy.max()*.09)-100)
    t = np.arange(round(duration*RATE)) / RATE
    x = np.pad(raw[start:], (0, len(t)))[:len(t)]
    # A soft cavity excited by one contact. Its upper modes die first, leaving
    # just enough low-mid texture to carry the gesture on small speakers.
    drive = unit(band(x, 62, 1400) * np.exp(-t/.016))
    grain = unit(band(x, 320, 2250) * np.exp(-t/.042))

    def pressure(age, hz, life):
        u = np.maximum(age, 0)
        phase = 2*np.pi*np.cumsum(np.broadcast_to(hz, t.shape))/RATE
        i = np.searchsorted(age, 0)
        phase -= phase[i]
        y = np.zeros_like(t)
        for ratio, amp, decay in [(1, 1, 1), (1.94, .39, .75), (3.21, .21, .52)]:
            env = (1-np.exp(-u/.005))*np.exp(-u/(life*decay))
            y += amp*env*np.sin(phase*ratio)
        return unit(y)

    if name == "rise":
        # One accelerating roll, without restarting the bright attack.
        y = (.86*pressure(t, 96, .046) + .89*pressure(t-.078, 146, .044)
             + pressure(t-.139, 218, .057))
    elif name == "lift":
        u = np.minimum(t/.177, 1)
        hz = 93 + 138*u*u*(3-2*u)
        y = pressure(t, hz, .134) * (.64+.62*u)
    else:
        # Pull the soft surface in towards a single sharply damped stop.
        pull = unit(band(x[::-1], 180, 1250) * np.exp(-abs(t-.065)/.027))
        y = .62*pressure(t, 90, .039) + pressure(t-.063, 172, .023) + .33*pull
    y = unit(y) + .39*drive + .23*grain
    y *= np.minimum(1, t/.003) * np.minimum(1, (t[-1]-t)/.056)**2
    return .82*np.tanh(unit(y)*10**(-13.5/20)/.82)


if __name__ == "__main__":
    render(TAKES, process, __file__, EXPORT.parent / "combat", "SFX-DODGE-")
