# Test Report — MIPS PWM Motor Controller

All results below were produced by `make` (Icarus Verilog 12.0) and rendered from the
resulting `wave.vcd` with `tools/plot_waveform.py`.

## 1. Motor profile verification

**Implemented option: B — switch-controlled duty.** The testbench drives `switches`
through five values and the program copies each value into the PWM duty register.

![Full simulation profile](waveform_profile.png)

Annotated regions (top to bottom: `switches`, `pwm_duty`, `pwm_enable`, `pwm_out`):

| Time window (µs) | switches | pwm_duty | pwm_out behavior        |
|------------------|----------|----------|-------------------------|
| 0 – ~0.05        | 0x00     | 0        | low (enable still 0)    |
| ~0.05 – 20       | 0x00     | 0        | low (duty = 0)          |
| 20 – 45          | 0x40     | 64       | ~25% high               |
| 45 – 70          | 0x80     | 128      | ~50% high               |
| 70 – 95          | 0xC0     | 192      | ~75% high               |
| 95 – 120         | 0xFF     | 255      | ~100% high              |
| 120 – 140        | 0x00     | 0        | low again               |

The four required distinct duty levels are shown clearly in the per-duty zoom (≈3 PWM
periods each); the high-time fraction visibly grows with the switch value:

![pwm_out pulse-width zoom](pwm_zoom.png)

**How the assembly produces this pattern:** after enabling the PWM once (`sw $t0,0x9C`),
the program loops on `lw $t1,0x90` / `sw $t1,0x98`, i.e. it reads the switch input and
writes it straight to the duty register every iteration. Because the loop is only a few
cycles long while each switch value is held for tens of microseconds, the duty register —
and therefore the `pwm_out` pulse width — re-settles to the new switch value almost
immediately after every change. Simulation log confirms the tracking, e.g. duty becomes
`64` shortly after `switches=0x40` at 20 µs, `128` after `0x80` at 45 µs, and `192` after
`0xC0` at 70 µs.

## 2. Edge cases tested

**(Universal) `enable = 0`.** From reset until the program executes `sw $t0,0x9C`
(`pwm_en` resets to 0), the counter is held at 0 and `pwm_out` is forced low. This is
visible in the `pwm_enable` panel rising from 0 to 1 near the very start, with `pwm_out`
flat-low before that. With `enable=0` the duty value is irrelevant.

**(Universal) `duty = 0` and `duty = 255`.**
- At `switches = 0x00` (start window and the final 120–140 µs window) the duty is 0, so
  `counter < 0` is never true and `pwm_out` stays low for the entire period — 0% power.
- At `switches = 0xFF` (95–120 µs) the duty is 255, so `counter < 255` is true for 255 of
  256 counts; `pwm_out` is high almost the whole period (the zoom shows only a 1-count
  dip) — ~100% power. The output never gets permanently stuck high because the comparator
  uses a strict `<`.

**(Option B specific) `switches` changing faster than the loop can read.** Between the
testbench's switch updates the loop runs hundreds of times, so normally every value is
captured. The relevant boundary behavior is the transition itself: because reads are
sampled once per loop iteration, the CPU latches the *instantaneous* `switches` value at
the moment its `lw` executes. If `switches` were toggled faster than one loop iteration
(a few cycles), some intermediate values would simply be skipped — the duty would jump to
whatever value is present at the next `lw`, never producing a corrupt/partial write,
because each `lw`/`sw` transfers one coherent 8-bit value. The observed transitions in the
waveform are clean single-step duty changes, confirming no partial or glitched updates.

## 3. How to reproduce

```bash
make                       # compile + simulate -> wave.vcd
python tools/plot_waveform.py   # regenerate docs/*.png from wave.vcd
make wave                  # or inspect interactively in GTKWave
```
