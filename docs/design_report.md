# Design Report — MIPS PWM Motor Controller

## 1. Introduction

This project is a complete, simulated embedded system: a 5-stage pipelined MIPS CPU
executes a small assembly program that, through Memory-Mapped I/O (MMIO), drives a PWM
peripheral. The PWM output (`pwm_out`) is a square wave whose duty cycle sets the average
power that would be delivered to a motor. It matters because it ties together every layer
of the course — datapath, hazard handling, peripheral integration, and software — into one
working software-controls-hardware loop.

## 2. System architecture

```
 ┌─────────────┐      ┌──────────────────┐      ┌─────────────────────┐
 │  MIPS CPU   │ sw   │   data_memory    │ duty │   pwm_controller    │
 │ (5-stage)   ├─────►│   (MMIO bridge)  ├─────►│ counter + comparator├──► pwm_out
 │             │◄─────┤  0x90 switches   │ en   │                     │
 └─────────────┘ lw   └────────▲─────────┘      └─────────────────────┘
                               │
                       switches[7:0]
```

| Module | Job (one sentence) |
|--------|--------------------|
| `mips.v` | Top level; wires the control unit, hazard unit, and datapath, and exposes `switches`/`pwm_out`. |
| `datapath.v` | Implements the IF/ID/EX/MEM/WB pipeline, forwarding muxes, branch/jump logic, and pipeline registers. |
| `control_unit.v` | Produces datapath control signals from the opcode/funct (via `main_decoder` + `alu_decoder`). |
| `hazard_unit.v` | Computes forwarding selects and load-use / branch stalls. |
| `alu.v` | Performs AND/OR/ADD/SUB/SLT. |
| `reg_file.v` | 32×32-bit register file; `$0` hardwired to 0. |
| `pc.v` | Program counter with stall enable. |
| `instruction_memory.v` | Instruction ROM loaded from `memfile.dat`. |
| `data_memory.v` | RAM plus MMIO address decode for switches/duty/enable; instantiates the PWM. |
| `pwm_controller.v` | 8-bit free-running counter + comparator generating `pwm_out`. |

The pipeline keeps itself correct with three mechanisms required by the spec:
**early branch resolution in ID** (1-cycle branch penalty), **data forwarding** from the
MEM/WB pipeline registers into the ALU and the ID branch comparator, and a **load-use
stall** that inserts one bubble when an instruction needs a value still being loaded.

## 3. MMIO design

| Address  | Device     | Direction  | Notes                    |
|----------|------------|------------|--------------------------|
| `0x0000+`| RAM        | read/write | Normal data memory       |
| `0x0090` | switches   | read-only  | 8-bit external input     |
| `0x0098` | PWM duty   | write-only | 8-bit duty cycle (0-255) |
| `0x009C` | PWM enable | write-only | 1-bit on/off             |

`data_memory.v` decodes addresses with a `case` statement on the byte address. On a write,
`0x98` loads the `pwm_duty` register, `0x9C` loads the `pwm_en` register, and any other
address writes RAM. On a read, `0x90` returns the live `switches` value, `0x98`/`0x9C`
return the current peripheral registers, and anything else returns RAM.

**Writes are synchronous** (registered on `posedge clk`): peripheral state is hardware
state, so it should only change on a clock edge, which also avoids glitches and matches the
behavior of real memory-mapped registers. **Reads are combinational** so that a `lw` issued
in the MEM stage returns its data within the same cycle, exactly like the RAM read path,
keeping the load latency at a single cycle.

## 4. PWM controller design

`pwm_controller.v` is the classic counter + comparator:

- An 8-bit counter increments every clock while `enable=1`, wrapping `255 -> 0`.
- The comparator drives `pwm_out = (counter < duty_cycle)`.

So during each 256-clock period the output is high for exactly `duty_cycle` clocks, i.e. the
high-time fraction is `duty_cycle / 256`. Duty `64` ≈ 25%, `128` ≈ 50%, `192` ≈ 75%, `255`
≈ 100%. When `enable=0` the counter is held at 0 and `pwm_out` is forced low.

**Frequency:** one full period is `256 × T_clk`. With the testbench's 10 ns clock
(100 MHz), `T_period = 256 × 10 ns = 2.56 µs`, so `f_pwm ≈ 390.6 kHz`.

## 5. Software algorithm

**Profile chosen: Option B — switch-controlled duty.** It exercises all three MMIO
addresses (read `0x90`, write `0x98`, write `0x9C`), is robust, and makes the
hardware-software link obvious: turning the switches immediately changes the motor command.

Pseudocode:

```
enable_pwm()                 # sw 1 -> 0x9C
loop forever:
    duty = read_switches()   # lw  <- 0x90
    set_duty(duty)           # sw  -> 0x98
```

Assembly (`memfile.dat`, hand-encoded to hex):

```assembly
        addi $t0, $zero, 1     # 20080001  $t0 = 1
        sw   $t0, 0x9C($zero)  # AC08009C  enable PWM
loop:   lw   $t1, 0x90($zero)  # 8C090090  $t1 = switches
        sw   $t1, 0x98($zero)  # AC090098  duty = $t1
        j    loop              # 08000002  repeat
```

**Why this rate:** there is no explicit delay loop — the loop is intentionally tight so the
duty register tracks `switches` almost immediately. The `lw`→`sw` pair is a load-use
dependency, so the hazard unit inserts one stall and then forwards the loaded value from WB
into the store's EX stage; the loop therefore takes a handful of cycles (tens of ns) per
iteration, far shorter than the µs-scale intervals over which `switches` changes. This means
each new switch value is reflected in `pwm_out` within well under one PWM period.

## 6. Reflection

**Harder than expected:** getting the `lw`→`sw` load-use case right. Naively, forwarding the
loaded value from the MEM stage would forward the *address* (the ALU result), not the loaded
data. The one-cycle load-use stall plus WB-stage forwarding is what makes the store write the
correct switch value, and confirming that in the waveform took careful tracing.

**Would change with more time:** add a software delay loop and switch to Option A (a
self-contained ramp) on top of Option B, and add a debounce/edge filter on `switches` so the
design models a real noisy mechanical input rather than a clean testbench stimulus.
