`timescale 1ns/1ps
// ============================================================
// Module  : pe (Processing Element)
// Project : Low-Power 4x4 Systolic Array Accelerator
// FIX     : Single always block on plain clk (ungated).
//           acc_clear is handled reliably because clk always
//           runs. Clock gating removed from acc_reg path —
//           it was causing acc_clear to be missed when PE was
//           idle (clk_en_latch=0), leading to accumulator
//           bleed across back-to-back test runs.
//           Operand isolation (act_iso/wgt_iso=0 when idle)
//           preserves power-saving intent without a gated clk.
// ============================================================

module pe (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        acc_clear,
    input  wire        valid_in,
    input  wire signed [7:0]  act_in,
    input  wire signed [7:0]  weight_in,
    input  wire        weight_load,
    output reg  signed [7:0]  act_out,
    output reg  signed [18:0] acc_out,
    output reg         valid_out
);

    reg signed [7:0]  weight_reg;
    reg signed [18:0] acc_reg;

    // Operand isolation — zeros when not valid (power saving)
    wire signed [7:0]  act_iso = valid_in ? act_in     : 8'sd0;
    wire signed [7:0]  wgt_iso = valid_in ? weight_reg : 8'sd0;
    wire signed [15:0] product = act_iso * wgt_iso;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            weight_reg <= 8'sd0;
            acc_reg    <= 19'sd0;
            acc_out    <= 19'sd0;
            act_out    <= 8'sd0;
            valid_out  <= 1'b0;
        end else begin
            // acc_clear: flush accumulator before new computation
            if (acc_clear) begin
                acc_reg <= 19'sd0;
                acc_out <= 19'sd0;
            end

            if (weight_load)
                weight_reg <= weight_in;

            if (valid_in) begin
                acc_reg   <= (acc_clear ? 19'sd0 : acc_reg) + {{3{product[15]}}, product};
                acc_out   <= (acc_clear ? 19'sd0 : acc_reg) + {{3{product[15]}}, product};
                act_out   <= act_in;
                valid_out <= 1'b1;
            end else if (!acc_clear) begin
                valid_out <= 1'b0;
            end
        end
    end

endmodule
