"""Offline foreground SFX. Each sound is driven by one recorded gesture."""
import numpy as np
import soxr
from scipy import signal
from scipy.ndimage import uniform_filter1d

from room_foley import RATE, EXPORT, RECIPES, band, design, render, rms

# Source, seeds, duration, playback speed, strongest 100 ms in dBFS.
TAKES = {
    "crust": ("ball/kick", (2, 3, 4), .177, 1.12, -13),
    "thrust": ("clapperboard/clap", (0, 1), .117, 1.03, -14),
    "smash": ("ball/kick", (0, 1), .345, .81, -12),
    "kernel": ("bubblewrap/pop", (0, 1, 2), .115, .79, -16),
    "wound": ("book/shut", (1, 3), .235, .83, -12),
    "gust": ("sword/swing", (0, 1), .305, 1.02, -16),
    "whirl": ("whoosh/spin", (1,), .535, .87, -15),
    "launch": ("cork/bottle", (0, 3), .115, 1.23, -17),
    "cannon": ("whoosh/plank", (1,), .340, 1.10, -15),
    "perfect": ("pass/car", (0,), .480, 1.0, -15),
    "cut": ("clapperboard/clap", (2,), .325, .91, -14),
    "reflect": ("ball/kick", (1,), .455, .81, -13),
    "glaze": RECIPES["ceramic"][:2],
}


def unit(x):
    return x / max(1e-7, rms(x))


def transient(x, t, name, rng):
    # Emphasize the attack of the actual recording. Roughness follows its pressure,
    # including the pauses; the lows are allowed to outlive the edge.
    weight, bite, decay, low, high = {
        "smash": (.66, .89, 15, 1500, 5700),
        "kernel": (.72, .43, 38, 1950, 6650),
        "launch": (.32, .35, 28, 1100, 5100),
    }[name]
    env = np.sqrt(np.maximum(0, uniform_filter1d(x*x, 200, mode="constant")))
    grain = rng.normal(size=t.size) * env
    edge = unit(band(x, low, high)) + .44 * unit(band(grain, low, high))
    body = unit(band(x, 85, 510)) + .30 * unit(band(grain, 100, 420))
    y = .78*x + weight*body + bite*unit(edge)*np.exp(-t*decay)
    return y * np.exp(-np.maximum(t-.050, 0) * (14 if name == "kernel" else 7))


def wind(x, t, name, rng):
    # Filtered turbulence, with the narrow band bending down past the listener.
    width = {"gust": .092, "whirl": .165, "cannon": .106}[name]
    air = rng.normal(size=t.size)
    u = t / width
    env = np.sqrt(np.maximum(0, uniform_filter1d(x*x, 820, mode="constant")))
    pressure = .48*env + .52*u * np.exp(1-u)
    sweep = band(air, 1300, 5200)*np.exp(-u) + band(air, 350, 1600)*(1-np.exp(-u))
    return .75*x + .78*unit(pressure*sweep) + .32*unit(pressure*band(air, 100, 420))


def impact(x, t, name):
    # The initial pressure excites both the low thump and a short, hard surface.
    # No pitch glide or late re-attack: the second thrust needs its own space.
    lo, hi, weight, edge, life = {
        "crust": (65, 157, .78, .67, .046),
        "thrust": (78, 181, .86, .75, .031),
        "wound": (52, 133, 1.10, .69, .064),
        "cut": (79, 179, .84, .89, .035),
        "reflect": (56, 136, 1.00, .80, .051),
    }[name]
    strike = x * np.exp(-np.maximum(0, t-.016)/.013)
    low = unit(band(strike, lo, hi))
    body = unit(band(strike, 190, 950))
    snap = unit(band(strike, 1450, 6600))
    y = weight*low + .57*body + edge*snap + .24*x*np.exp(-t/life)
    if name in ("cut", "reflect"):
        # Only the guard carries a metal response. Use the same strike to excite
        # short inharmonic modes, with a heavier, longer rim on the return.
        hz, decay = (364, .069) if name == "cut" else (248, .105)
        impulse = strike * np.exp(-t*165)
        for ratio, amp, life in [(1, .52, 1), (1.47, .32, .72), (2.73, .23, .64),
                                 (4.28, .19, .46), (7.14, .17, .29)]:
            b, a = signal.iirpeak(hz*ratio, np.pi*hz*ratio*decay*life, fs=RATE)
            y += amp * unit(signal.lfilter(b, a, impulse))
    return y


def pass_by(raw, t):
    # Read through the closest pass with a falling tape speed. Keep road hiss
    # and turbulent air; avoid the sustained engine note on either side.
    closest = np.argmax(uniform_filter1d(raw*raw, int(.065*RATE)))
    crossing = .074
    u = t-crossing
    cursor = np.cumsum(1.06-.32*np.tanh(u/.029))
    x = np.interp(closest + cursor-cursor[round(crossing*RATE)], np.arange(len(raw)), raw)
    pressure = 1 / (1 + (u / np.where(u < 0, .046, .085))**2)
    hiss = unit(band(x, 1400, 7200)) * (.49-.25*np.tanh(u/.047))
    wash = unit(band(x, 320, 1900))
    rumble = unit(band(x, 87, 330))
    return (.81*wash + hiss + .91*rumble) * pressure * np.minimum(1, t/.021)


def process(raw, name, seed, duration=0, speed=1, target=0):
    if name == "glaze":
        dry = design(raw, "ceramic", seed, *RECIPES["ceramic"][2:])
        # Match the accepted impact exactly; lift only the residual glaze and grit.
        t = np.arange(len(dry)) / RATE
        high = signal.sosfiltfilt(signal.butter(3, 2950, fs=RATE, btype="highpass",
                                               output="sos"), dry)
        return dry + 1.26*high*np.clip((t-.18)/.045, 0, 1)*np.minimum(1, (t[-1]-t)/.025)
    n = round(duration*RATE)
    t = np.arange(n) / RATE
    if name == "perfect":
        y = pass_by(raw, t)
    else:
        x = soxr.resample(raw, RATE, round(RATE/speed))
        energy = uniform_filter1d(x*x, 96, mode="constant")
        start = max(0, np.argmax(energy > energy.max()*.09) - 162)
        dry = name in ("crust", "thrust", "wound", "cut", "reflect")
        x = unit(band(np.pad(x[start:start+n], (0, max(0, start+n-len(x)))), 45 if dry else 75, 8000))
        rng = np.random.default_rng(122601 + seed)
        if dry:
            y = impact(x, t, name)
        elif name in ("gust", "whirl", "cannon"):
            y = wind(x, t, name, rng)
        else:
            y = transient(x, t, name, rng)
    y *= np.minimum(1, t/.0015) * np.minimum(1, (t[-1]-t)/min(.065, duration*.32))**2
    gain = 10**(target/20) / rms(y)
    for _ in range(4):
        out = .82 * np.tanh(y*gain/.82)
        gain *= 10**(target/20) / rms(out)
    return out


if __name__ == "__main__":
    render(TAKES, process, __file__, EXPORT.parent / "combat", "SFX-COMBAT-")
