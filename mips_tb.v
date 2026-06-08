//==============================================================================
// MIPS Processor Testbench (PBL: PWM Motor Controller, Option B)
//==============================================================================
// Description:
// Drives the switches input through several values and monitors how the PWM
// duty register and pwm_out track those values. Option B = switch-controlled
// duty: the program reads switches[7:0] and uses it directly as the PWM duty.
//
// Dumps a VCD file (wave.vcd) for GTKWave.
//==============================================================================
`timescale 1ns / 1ps

module mips_tb;
    reg         clk;
    reg         rst_n;

    // IO Ports
    reg  [7:0]  switches;
    wire        pwm_out;

    // Debug Monitoring
    wire [7:0]  pwm_duty_out;
    wire        pwm_en_out;
    wire [31:0] pc_out;
    wire [31:0] alu_result;

    // Unit Under Test (UUT)
    mips uut (
        .clk(clk),
        .rst_n(rst_n),
        .switches(switches),
        .pwm_out(pwm_out),
        .pwm_duty_out(pwm_duty_out),
        .pwm_en_out(pwm_en_out),
        .pc_out(pc_out),
        .alu_result(alu_result)
    );

    // Clock Generation (10ns period -> 100 MHz)
    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    // Trace Generation
    initial begin
        $dumpfile("wave.vcd");
        $dumpvars(0, mips_tb);
    end

    // Stimulus: drive switches to several distinct values
    initial begin
        rst_n    = 1'b0;
        switches = 8'h00;       // start at duty 0 (edge case: duty = 0)
        #15;
        rst_n = 1'b1;

        $display("===========================================");
        $display("   PBL MIPS PWM Motor Controller (Option B) ");
        $display("===========================================");

        // Startup window: PWM enable is still 0 until the program writes 0x9C.
        // (Edge case: enable = 0 -> pwm_out stays 0)
        #20000;  switches = 8'h40; // 64  -> ~25% duty
        #25000;  switches = 8'h80; // 128 -> ~50% duty
        #25000;  switches = 8'hC0; // 192 -> ~75% duty
        #25000;  switches = 8'hFF; // 255 -> ~100% duty (edge case: duty = 255)
        #25000;  switches = 8'h00; // back to 0 (edge case: duty = 0 again)
        #20000;

        $display("===========================================");
        $display("   Simulation Complete                      ");
        $display("===========================================");
        $finish;
    end

    // Report switch changes and the resulting duty
    always @(switches)
        $display("[%0t] switches -> 0x%02h (%0d)", $time, switches, switches);

endmodule
