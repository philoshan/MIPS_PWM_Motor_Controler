//==============================================================================
// Instruction Memory
//==============================================================================
// Description:
// Read-only instruction memory initialized from memfile.dat (hex words).
//==============================================================================
`timescale 1ns / 1ps

module instruction_memory #(
    parameter WIDTH      = 32,
    parameter DEPTH      = 256,
    parameter PROG_WORDS = 5      // number of instruction words in memfile.dat
)(
    input  wire [31:0] addr,       // byte address
    output wire [31:0] rd          // instruction
);
    reg [WIDTH-1:0] ram [0:DEPTH-1];

    integer i;
    initial begin
        for (i = 0; i < DEPTH; i = i + 1) ram[i] = 32'h00000000; // default NOP
        // Bounded read avoids the "not enough words" warning while leaving the
        // rest of the ROM as NOPs (e.g. for the jump delay slot).
        $readmemh("memfile.dat", ram, 0, PROG_WORDS - 1);
    end

    assign rd = ram[addr[31:2]];   // word aligned
endmodule
