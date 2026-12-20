#!/usr/bin/env python3
"""Makes mod/limiter.wav, the sound Manual Gears plays on the rev limiter: an engine bouncing off its limiter, as a
seamless loop.

The sound is a six-cylinder at about 7,500 rpm firing into its exhaust. The ignition cuts 12.5 times a second: each
cut drops the revs a little and lets a pop or two go in the exhaust. Everything locked to the crank turns a whole,
even number of times over the loop, pulses that run past the end carry on at the start, and the filters work on the
loop as a circle, so the loop has no seam. The random parts come from a fixed seed, so it's the same file every time.

    python3 tools/make-limiter-sound.py [out.wav]      (numpy; writes mod/limiter.wav by default)
"""
import sys
import wave

import numpy as np

SR = 44100
BOUNCES = 15            # cuts in the loop
BOUNCE_HZ = 12.5        # cuts a second
FIRE = 0.58             # the share of each bounce that fires; the rest is the cut
RPM_LOW, RPM_HIGH = 7350.0, 7750.0
CYLINDERS = [1.00, 0.86, 0.95, 0.90, 1.05, 0.82]  # each cylinder's own strength, in firing order
# the exhaust's ring after each firing: (Hz, decay in seconds, gain)
RINGS = [(420.0, 0.0030, 1.00), (1150.0, 0.0015, 0.55), (2600.0, 0.0007, 0.25)]


def main(out):
    rng = np.random.default_rng(20261220)
    n = int(round(SR * BOUNCES / BOUNCE_HZ))
    idx = np.arange(n)
    cycle = n / BOUNCES
    pos = (idx % cycle) / cycle                       # 0 to 1 through each bounce

    # the revs: climbing while it fires, falling through the cut
    rise = RPM_LOW + (RPM_HIGH - RPM_LOW) * pos / FIRE
    fall = RPM_HIGH - (RPM_HIGH - RPM_LOW) * (pos - FIRE) / (1 - FIRE)
    crank = np.where(pos < FIRE, rise, fall) / 60.0  # crank turns a second
    turns = crank.sum() / SR
    crank *= (2 * round(turns / 2)) / turns          # a whole, even number of turns: the pattern repeats exactly
    theta = np.cumsum(crank) / SR                    # turns so far

    x = np.zeros(n)
    burst = np.zeros(n)                              # where combustion noise goes

    def add(at, wave_of, length):
        """Adds wave_of(tau) from fractional sample AT, wrapping round the loop's end."""
        start = int(np.ceil(at))
        k = np.arange(start, start + length)
        tau = (k - at) / SR
        np.add.at(x, k % n, wave_of(tau))

    # three firings a turn (a four-stroke six); only those in a bounce's firing part
    fires = int(round(theta[-1] * 3))
    at = np.interp(np.arange(fires) / 3.0, theta, idx.astype(float))
    for f, a in enumerate(at):
        p = (a % cycle) / cycle
        if p >= FIRE:
            continue
        lead = min(1.0, p / (FIRE * 0.08))           # comes in fast after the cut, a little harder at first
        amp = CYLINDERS[f % 6] * (0.55 + 0.45 * lead) * (1.0 + 0.25 * max(0.0, 1 - p / (FIRE * 0.3)))
        amp *= 1.0 + rng.uniform(-0.06, 0.06)
        phase = rng.uniform(-0.3, 0.3)

        def pulse(tau, amp=amp, phase=phase):
            s = np.zeros_like(tau)
            for hz, decay, gain in RINGS:
                s += gain * np.exp(-tau / decay) * np.sin(2 * np.pi * hz * tau + phase)
            return amp * s
        add(a, pulse, int(SR * 0.02))
        k = int(np.ceil(a))
        span = np.arange(k, k + int(SR * 0.004))
        np.add.at(burst, span % n, amp * np.exp(-(span - a) / (SR * 0.0008)))

    # pops in the exhaust as each cut begins
    for b in range(BOUNCES):
        cut = (b + FIRE) * cycle
        for _ in range(int(rng.integers(1, 3))):
            at_pop = cut + rng.uniform(0.002, 0.022) * SR
            decay = rng.uniform(0.004, 0.010)
            amp = rng.uniform(0.45, 0.85)
            length = int(SR * decay * 6)
            noise = rng.standard_normal(length + 2)

            def pop(tau, decay=decay, amp=amp, noise=noise):
                attack = 1 - np.exp(-tau / 0.0004)
                return amp * attack * np.exp(-tau / decay) * noise[:len(tau)]
            add(at_pop, pop, length)

    def circular(sig, low=None, high=None):
        """Band-limits SIG as a loop (no seam): high-passes at LOW Hz and low-passes at HIGH Hz, gently."""
        spec = np.fft.rfft(sig)
        hz = np.fft.rfftfreq(len(sig), 1 / SR)
        gain = np.ones_like(hz)
        if low:
            gain *= 1 / np.sqrt(1 + (low / np.maximum(hz, 1e-6)) ** 4)
        if high:
            gain *= 1 / np.sqrt(1 + (hz / high) ** 4)
        return np.fft.irfft(spec * gain, len(sig))

    # combustion's rasp, riding on the firings; the engine's hum, which goes on through the cuts
    rasp = circular(rng.standard_normal(n), low=900, high=5000) * burst * 0.35
    firing = 3 * theta
    hum = 0.035 * np.sin(2 * np.pi * firing) + 0.025 * np.sin(2 * np.pi * firing / 2 + 0.7) + \
        0.015 * np.sin(2 * np.pi * firing * 2 + 1.9)
    wind = circular(rng.standard_normal(n), low=200, high=1500) * 0.012

    mix = circular(x + rasp, low=40, high=6500) + hum + wind
    mix = np.tanh(1.6 * mix / np.max(np.abs(mix)))  # a little grit, as an exhaust has
    mix = circular(mix, low=35, high=7000)
    mix *= 0.89 / np.max(np.abs(mix))

    pcm = np.round(mix * 32767).astype("<i2")
    with wave.open(out, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    print(f"{out}: {n} samples, {n / SR:.2f} s, {BOUNCES} bounces at {BOUNCE_HZ} Hz")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "mod/limiter.wav")
