`timescale 1ns/1ps
// ============================================================
// Module  : systolic_array_4x4
// Project : Low-Power 4x4 Systolic Array Accelerator
// FIX     : Added acc_clear port — passed to every PE so each
//           PE's accumulator is cleared before a new run.
// ============================================================

module systolic_array_4x4 (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        weight_load,
    input  wire        acc_clear,    // NEW: passed from controller

    // Weights: w_rC where r=row, C=col (16 ports, 8-bit each)
    input  wire signed [7:0] w_00, w_01, w_02, w_03,
    input  wire signed [7:0] w_10, w_11, w_12, w_13,
    input  wire signed [7:0] w_20, w_21, w_22, w_23,
    input  wire signed [7:0] w_30, w_31, w_32, w_33,

    // Activations (one per row, skewed by controller)
    input  wire signed [7:0] act_r0, act_r1, act_r2, act_r3,
    input  wire [3:0]  valid_in,
    input  wire [3:0]  row_active,

    // Outputs: acc_rC (16 ports, 19-bit each)
    output wire signed [18:0] acc_00, acc_01, acc_02, acc_03,
    output wire signed [18:0] acc_10, acc_11, acc_12, acc_13,
    output wire signed [18:0] acc_20, acc_21, acc_22, acc_23,
    output wire signed [18:0] acc_30, acc_31, acc_32, acc_33,

    output wire [3:0]  valid_out_row
);

    // Internal activation wires [row][col 0..4]
    wire signed [7:0] a [0:3][0:4];
    wire              v [0:3][0:4];

    assign a[0][0] = act_r0; assign v[0][0] = valid_in[0] & row_active[0];
    assign a[1][0] = act_r1; assign v[1][0] = valid_in[1] & row_active[1];
    assign a[2][0] = act_r2; assign v[2][0] = valid_in[2] & row_active[2];
    assign a[3][0] = act_r3; assign v[3][0] = valid_in[3] & row_active[3];

    // Row 0
    pe pe00(.clk(clk),.rst_n(rst_n),.acc_clear(acc_clear),.valid_in(v[0][0]),.act_in(a[0][0]),.weight_in(w_00),.weight_load(weight_load),.act_out(a[0][1]),.acc_out(acc_00),.valid_out(v[0][1]));
    pe pe01(.clk(clk),.rst_n(rst_n),.acc_clear(acc_clear),.valid_in(v[0][1]),.act_in(a[0][1]),.weight_in(w_01),.weight_load(weight_load),.act_out(a[0][2]),.acc_out(acc_01),.valid_out(v[0][2]));
    pe pe02(.clk(clk),.rst_n(rst_n),.acc_clear(acc_clear),.valid_in(v[0][2]),.act_in(a[0][2]),.weight_in(w_02),.weight_load(weight_load),.act_out(a[0][3]),.acc_out(acc_02),.valid_out(v[0][3]));
    pe pe03(.clk(clk),.rst_n(rst_n),.acc_clear(acc_clear),.valid_in(v[0][3]),.act_in(a[0][3]),.weight_in(w_03),.weight_load(weight_load),.act_out(a[0][4]),.acc_out(acc_03),.valid_out(v[0][4]));

    // Row 1
    pe pe10(.clk(clk),.rst_n(rst_n),.acc_clear(acc_clear),.valid_in(v[1][0]),.act_in(a[1][0]),.weight_in(w_10),.weight_load(weight_load),.act_out(a[1][1]),.acc_out(acc_10),.valid_out(v[1][1]));
    pe pe11(.clk(clk),.rst_n(rst_n),.acc_clear(acc_clear),.valid_in(v[1][1]),.act_in(a[1][1]),.weight_in(w_11),.weight_load(weight_load),.act_out(a[1][2]),.acc_out(acc_11),.valid_out(v[1][2]));
    pe pe12(.clk(clk),.rst_n(rst_n),.acc_clear(acc_clear),.valid_in(v[1][2]),.act_in(a[1][2]),.weight_in(w_12),.weight_load(weight_load),.act_out(a[1][3]),.acc_out(acc_12),.valid_out(v[1][3]));
    pe pe13(.clk(clk),.rst_n(rst_n),.acc_clear(acc_clear),.valid_in(v[1][3]),.act_in(a[1][3]),.weight_in(w_13),.weight_load(weight_load),.act_out(a[1][4]),.acc_out(acc_13),.valid_out(v[1][4]));

    // Row 2
    pe pe20(.clk(clk),.rst_n(rst_n),.acc_clear(acc_clear),.valid_in(v[2][0]),.act_in(a[2][0]),.weight_in(w_20),.weight_load(weight_load),.act_out(a[2][1]),.acc_out(acc_20),.valid_out(v[2][1]));
    pe pe21(.clk(clk),.rst_n(rst_n),.acc_clear(acc_clear),.valid_in(v[2][1]),.act_in(a[2][1]),.weight_in(w_21),.weight_load(weight_load),.act_out(a[2][2]),.acc_out(acc_21),.valid_out(v[2][2]));
    pe pe22(.clk(clk),.rst_n(rst_n),.acc_clear(acc_clear),.valid_in(v[2][2]),.act_in(a[2][2]),.weight_in(w_22),.weight_load(weight_load),.act_out(a[2][3]),.acc_out(acc_22),.valid_out(v[2][3]));
    pe pe23(.clk(clk),.rst_n(rst_n),.acc_clear(acc_clear),.valid_in(v[2][3]),.act_in(a[2][3]),.weight_in(w_23),.weight_load(weight_load),.act_out(a[2][4]),.acc_out(acc_23),.valid_out(v[2][4]));

    // Row 3
    pe pe30(.clk(clk),.rst_n(rst_n),.acc_clear(acc_clear),.valid_in(v[3][0]),.act_in(a[3][0]),.weight_in(w_30),.weight_load(weight_load),.act_out(a[3][1]),.acc_out(acc_30),.valid_out(v[3][1]));
    pe pe31(.clk(clk),.rst_n(rst_n),.acc_clear(acc_clear),.valid_in(v[3][1]),.act_in(a[3][1]),.weight_in(w_31),.weight_load(weight_load),.act_out(a[3][2]),.acc_out(acc_31),.valid_out(v[3][2]));
    pe pe32(.clk(clk),.rst_n(rst_n),.acc_clear(acc_clear),.valid_in(v[3][2]),.act_in(a[3][2]),.weight_in(w_32),.weight_load(weight_load),.act_out(a[3][3]),.acc_out(acc_32),.valid_out(v[3][3]));
    pe pe33(.clk(clk),.rst_n(rst_n),.acc_clear(acc_clear),.valid_in(v[3][3]),.act_in(a[3][3]),.weight_in(w_33),.weight_load(weight_load),.act_out(a[3][4]),.acc_out(acc_33),.valid_out(v[3][4]));

    assign valid_out_row = {v[3][4], v[2][4], v[1][4], v[0][4]};

endmodule
