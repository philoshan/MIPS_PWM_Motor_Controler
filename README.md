# MIPS PWM Motor Controller

## 1. Project title and one-sentence description

**MIPS PWM Motor Controller** — A 5-stage pipelined MIPS CPU that drives a PWM peripheral through Memory-Mapped I/O, running an assembly program that turns an external `switches` input into a live motor-speed (duty-cycle) command.

## 2. System block diagram

```
 ┌─────────────┐      ┌──────────────────┐      ┌─────────────────────┐
 │  MIPS CPU   │      │   data_memory    │      │   pwm_controller    │
 │ (5-stage    │ sw   │   (MMIO bridge)  │ duty │ 8-bit counter +     │
 │  pipeline)  ├─────►│  0x98 -> duty    ├─────►│ comparator          ├──► pwm_out
 │             │ lw   │  0x9C -> en      │ en   │ pwm_out =           │
 │  memfile.dat│◄─────┤  0x90 <- switches│      │  (counter < duty)   │
 └─────────────┘      └────────▲─────────┘      └─────────────────────┘
                               │
                       switches[7:0] (testbench input)
```

The CPU executes ordinary `lw` / `sw` instructions. The `data_memory` module decodes
special addresses to peripheral registers; everything else is normal RAM.

## 3. MMIO address map

| Address  | Device     | Direction  | Notes                       |
|----------|------------|------------|-----------------------------|
| `0x0000+`| RAM        | read/write | Normal data memory          |
| `0x0090` | switches   | read-only  | 8-bit external input        |
| `0x0098` | PWM duty   | write-only | 8-bit duty cycle (0-255)    |
| `0x009C` | PWM enable | write-only | 1-bit on/off                |

## 4. How to build and run

Requires [Icarus Verilog](http://iverilog.icarus.com/) (`iverilog`, `vvp`) and
[GTKWave](https://gtkwave.sourceforge.net/).

```bash
make            # compile all Verilog + run the simulation -> wave.vcd
make wave       # open the waveform in GTKWave
gtkwave wave.vcd  # (equivalent, opens the dump directly)
make clean      # remove sim.out and wave.vcd
```

## 5. What you'll see

The testbench drives `switches` through `0x00 -> 0x40 -> 0x80 -> 0xC0 -> 0xFF -> 0x00`.
The program (Option B) continuously reads `switches` and writes that value to the PWM
duty register. As a result:

- `pwm_duty` (0x98) follows `switches` after each change.
- `pwm_out` is a square wave whose **high-time fraction = duty / 256**:
  - `0x40` (64)  -> ~25% high
  - `0x80` (128) -> ~50% high
  - `0xC0` (192) -> ~75% high
  - `0xFF` (255) -> ~100% high
- Before the program writes `0x9C` (very start) and whenever duty is `0`, `pwm_out`
  stays low.

![Full profile](docs/waveform_profile.png)

## 6. File layout

```
MIPS_PWM_Motor_Controler/
├── README.md             # this file (Document 1)
├── Makefile              # `make` builds & runs, `make wave` opens GTKWave
├── memfile.dat           # motor-control program (Option B) in hex
├── mips.v                # top-level CPU (switches input, pwm_out output)
├── mips_tb.v             # testbench (drives switches, monitors pwm_out)
├── datapath.v            # 5-stage pipelined datapath
├── data_memory.v         # MMIO for switches + PWM
├── pwm_controller.v      # PWM peripheral (counter + comparator)
├── control_unit.v        # control unit (main + ALU decoder)
├── main_decoder.v        # opcode -> control signals
├── alu_decoder.v         # ALUOp + funct -> ALU control
├── alu.v                 # ALU
├── hazard_unit.v         # forwarding + load-use / branch stall
├── pc.v                  # program counter
├── instruction_memory.v  # instruction ROM (loads memfile.dat)
├── reg_file.v            # 32x32 register file
├── tools/
│   ├── wave.gtkw            # preloaded GTKWave signal list
│   └── export_waveform.tcl  # optional GTKWave helper script
└── docs/
    ├── design_report.md      # Document 2
    ├── test_report.md        # Document 3
    └── waveform_profile.png  # chosen motor profile
```
