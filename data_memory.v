//==============================================================================
// Data Memory with MMIO (Memory-Mapped I/O)
//==============================================================================
// Description:
// Standard RAM for data storage, plus memory-mapped registers that bridge the
// CPU to the PWM peripheral and an external switches input.
//
// Address Map:
//   0x0000+ : RAM        (read/write) - normal data memory
//   0x0090  : switches   (read-only)  - 8-bit external input from testbench
//   0x0098  : PWM duty    (write-only) - 8-bit duty cycle
//   0x009C  : PWM enable  (write-only) - 1-bit on/off
//
// Writes are SYNCHRONOUS (registered on posedge clk) so peripheral state only
// changes on a clock edge, matching real hardware registers.
// Reads are COMBINATIONAL so a lw returns data within the MEM stage.
//==============================================================================
`timescale 1ns / 1ps

module data_memory (
    input  wire        clk,
    input  wire        rst_n,           // reset for PWM peripheral
    input  wire        mem_write_en,
    input  wire [31:0] addr,
    input  wire [31:0] write_data,

    // External IO
    input  wire [7:0]  switches,        // 0x90 (read-only)

    // Peripheral output
    output wire        pwm_out,

    // Debug observability
    output wire [7:0]  pwm_duty_out,
    output wire        pwm_en_out,

    output reg  [31:0] read_data
);
    // 1. Internal RAM (synchronous write, combinational read)
    reg [31:0] ram [0:63]; // 64 words is plenty for these programs
    wire [31:0] ram_out;
    assign ram_out = ram[addr[7:2]]; // word-aligned

    // 2. MMIO Registers
    reg [7:0] pwm_duty;   // 0x98
    reg       pwm_en;     // 0x9C

    // PWM Controller instance
    pwm_controller u_pwm (
        .clk(clk),
        .rst_n(rst_n),
        .enable(pwm_en),
        .duty_cycle(pwm_duty),
        .pwm_out(pwm_out)
    );

    // --- Synchronous Writes (address decode) ---
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pwm_duty <= 8'h00;
            pwm_en   <= 1'b0;
        end else if (mem_write_en) begin
            case (addr)
                32'h00000098: pwm_duty <= write_data[7:0];
                32'h0000009c: pwm_en   <= write_data[0];
                default:      ram[addr[7:2]] <= write_data;
            endcase

            // Console logging for debug
            if (addr == 32'h00000098)
                $display("[%0t] MMIO WRITE: PWM Duty   = %0d / 255", $time, write_data[7:0]);
            if (addr == 32'h0000009c)
                $display("[%0t] MMIO WRITE: PWM Enable = %b", $time, write_data[0]);
        end
    end

    // --- Combinational Reads (address decode) ---
    always @(*) begin
        case (addr)
            32'h00000090: read_data = {24'b0, switches};   // switches (read-only)
            32'h00000098: read_data = {24'b0, pwm_duty};
            32'h0000009c: read_data = {31'b0, pwm_en};
            default:      read_data = ram_out;
        endcase
    end

    assign pwm_duty_out = pwm_duty;
    assign pwm_en_out   = pwm_en;

endmodule
