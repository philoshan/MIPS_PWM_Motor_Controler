# Makefile for MIPS PWM Motor Controller (PBL)
#
# Targets:
#   make        : compile and run the simulation (produces wave.vcd)
#   make wave   : open the waveform in GTKWave
#   make clean  : remove generated files

# Source files (top-level CPU + all submodules)
SRC = mips.v control_unit.v hazard_unit.v \
      main_decoder.v alu_decoder.v \
      datapath.v pc.v instruction_memory.v \
      reg_file.v alu.v data_memory.v \
      pwm_controller.v

TB  = mips_tb.v
OUT = sim.out
VCD = wave.vcd

# Cross-platform clean (Windows cmd vs POSIX shell)
ifeq ($(OS),Windows_NT)
    RM = del /Q
else
    RM = rm -f
endif

all: compile run

compile:
	iverilog -g2012 -o $(OUT) $(TB) $(SRC)

run:
	vvp $(OUT)

wave:
	gtkwave $(VCD) &

clean:
	-$(RM) $(OUT) $(VCD)

.PHONY: all compile run wave clean
