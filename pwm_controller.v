//==============================================================================
// PWM Controller (counter + comparator)
//==============================================================================
// Description:
// 8-bit free-running counter + comparator.
//   - When enable=1, counter cycles 0 -> 255 -> 0 ...
//   - pwm_out = (counter < duty_cycle)
// The high-time fraction of one period equals duty_cycle / 256, so duty_cycle
// directly sets the average power delivered to the motor.
//
// PWM period = 256 * T_clk. With a 10 ns clock that is 2.56 us per period.
//==============================================================================
`timescale 1ns / 1ps

module pwm_controller (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        enable,
    input  wire [7:0]  duty_cycle,   // 0-255 = 0-100%
    output reg         pwm_out
);
    reg [7:0] counter;

    // Free-running 8-bit counter
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            counter <= 8'b0;
        else if (enable)
            counter <= counter + 8'd1; // wraps at 256
        else
            counter <= 8'b0;
    end

    // Comparator: high while counter < duty
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            pwm_out <= 1'b0;
        else if (enable)
            pwm_out <= (counter < duty_cycle);
        else
            pwm_out <= 1'b0;
    end
endmodule
