`timescale 1ns/1ps
// ============================================================
// Module  : top
// Project : Low-Power 4x4 Systolic Array Accelerator
// FIX     : valid_out_row is now latched (sticky OR).
//           PE valid_out is a pulse during data flow only —
//           after done it goes 0. Testbench checks 2 cycles
//           after done, so we latch: once any row fires valid,
//           hold it until next acc_clear (next start).
// ============================================================
module top (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        start,
    input  wire        load_weights,
    output wire        busy,
    output wire        done,

    // Serial input to load weights and activations
    input  wire [7:0]  serial_in,
    input  wire        serial_clk,
    input  wire        serial_we,
    input  wire [4:0]  serial_addr,

    // Output selection
    input  wire [1:0]  sel_row,
    input  wire [1:0]  sel_col,
    output wire signed [18:0] acc_out,
    output wire [3:0]  valid_out_row
);

    // Internal weight and activation storage
    reg signed [7:0] W [0:3][0:3];
    reg signed [7:0] A [0:3][0:3];

    // Serial load logic
    always @(posedge serial_clk or negedge rst_n) begin
        if (!rst_n) begin
            W[0][0]<=0; W[0][1]<=0; W[0][2]<=0; W[0][3]<=0;
            W[1][0]<=0; W[1][1]<=0; W[1][2]<=0; W[1][3]<=0;
            W[2][0]<=0; W[2][1]<=0; W[2][2]<=0; W[2][3]<=0;
            W[3][0]<=0; W[3][1]<=0; W[3][2]<=0; W[3][3]<=0;
            A[0][0]<=0; A[0][1]<=0; A[0][2]<=0; A[0][3]<=0;
            A[1][0]<=0; A[1][1]<=0; A[1][2]<=0; A[1][3]<=0;
            A[2][0]<=0; A[2][1]<=0; A[2][2]<=0; A[2][3]<=0;
            A[3][0]<=0; A[3][1]<=0; A[3][2]<=0; A[3][3]<=0;
        end else begin
            if (serial_we) begin
                case (serial_addr)
                    5'd0:  W[0][0] <= serial_in;
                    5'd1:  W[0][1] <= serial_in;
                    5'd2:  W[0][2] <= serial_in;
                    5'd3:  W[0][3] <= serial_in;
                    5'd4:  W[1][0] <= serial_in;
                    5'd5:  W[1][1] <= serial_in;
                    5'd6:  W[1][2] <= serial_in;
                    5'd7:  W[1][3] <= serial_in;
                    5'd8:  W[2][0] <= serial_in;
                    5'd9:  W[2][1] <= serial_in;
                    5'd10: W[2][2] <= serial_in;
                    5'd11: W[2][3] <= serial_in;
                    5'd12: W[3][0] <= serial_in;
                    5'd13: W[3][1] <= serial_in;
                    5'd14: W[3][2] <= serial_in;
                    5'd15: W[3][3] <= serial_in;
                    default: ;
                endcase
            end else begin
                case (serial_addr)
                    5'd0:  A[0][0] <= serial_in;
                    5'd1:  A[0][1] <= serial_in;
                    5'd2:  A[0][2] <= serial_in;
                    5'd3:  A[0][3] <= serial_in;
                    5'd4:  A[1][0] <= serial_in;
                    5'd5:  A[1][1] <= serial_in;
                    5'd6:  A[1][2] <= serial_in;
                    5'd7:  A[1][3] <= serial_in;
                    5'd8:  A[2][0] <= serial_in;
                    5'd9:  A[2][1] <= serial_in;
                    5'd10: A[2][2] <= serial_in;
                    5'd11: A[2][3] <= serial_in;
                    5'd12: A[3][0] <= serial_in;
                    5'd13: A[3][1] <= serial_in;
                    5'd14: A[3][2] <= serial_in;
                    5'd15: A[3][3] <= serial_in;
                    default: ;
                endcase
            end
        end
    end

    // Internal wires
    wire signed [7:0] act_r0, act_r1, act_r2, act_r3;
    wire [3:0] valid_row, row_active;
    wire       acc_clear;

    wire signed [18:0] acc_00, acc_01, acc_02, acc_03;
    wire signed [18:0] acc_10, acc_11, acc_12, acc_13;
    wire signed [18:0] acc_20, acc_21, acc_22, acc_23;
    wire signed [18:0] acc_30, acc_31, acc_32, acc_33;

    // valid_out_row from array: PE valid_out is a transient pulse.
    // Latch with sticky OR — holds 1 once set, clears on acc_clear.
    wire [3:0] valid_out_row_raw;
    reg  [3:0] valid_out_lat;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)         valid_out_lat <= 4'b0000;
        else if (acc_clear) valid_out_lat <= 4'b0000;
        else                valid_out_lat <= valid_out_lat | valid_out_row_raw;
    end
    assign valid_out_row = valid_out_lat;

    // Output mux: select which PE output to show
    reg signed [18:0] acc_sel;
    always @(*) begin
        case ({sel_row, sel_col})
            4'b0000: acc_sel = acc_00;
            4'b0001: acc_sel = acc_01;
            4'b0010: acc_sel = acc_02;
            4'b0011: acc_sel = acc_03;
            4'b0100: acc_sel = acc_10;
            4'b0101: acc_sel = acc_11;
            4'b0110: acc_sel = acc_12;
            4'b0111: acc_sel = acc_13;
            4'b1000: acc_sel = acc_20;
            4'b1001: acc_sel = acc_21;
            4'b1010: acc_sel = acc_22;
            4'b1011: acc_sel = acc_23;
            4'b1100: acc_sel = acc_30;
            4'b1101: acc_sel = acc_31;
            4'b1110: acc_sel = acc_32;
            4'b1111: acc_sel = acc_33;
            default: acc_sel = 19'sd0;
        endcase
    end
    assign acc_out = acc_sel;

    // Controller
    systolic_ctrl u_ctrl(
        .clk(clk), .rst_n(rst_n), .start(start),
        .busy(busy), .done(done),
        .acc_clear(acc_clear),
        .a00(A[0][0]), .a01(A[0][1]), .a02(A[0][2]), .a03(A[0][3]),
        .a10(A[1][0]), .a11(A[1][1]), .a12(A[1][2]), .a13(A[1][3]),
        .a20(A[2][0]), .a21(A[2][1]), .a22(A[2][2]), .a23(A[2][3]),
        .a30(A[3][0]), .a31(A[3][1]), .a32(A[3][2]), .a33(A[3][3]),
        .act_r0(act_r0), .act_r1(act_r1),
        .act_r2(act_r2), .act_r3(act_r3),
        .valid_row(valid_row), .row_active(row_active)
    );

    // Array
    systolic_array_4x4 u_array(
        .clk(clk), .rst_n(rst_n),
        .weight_load(load_weights),
        .acc_clear(acc_clear),
        .w_00(W[0][0]), .w_01(W[0][1]), .w_02(W[0][2]), .w_03(W[0][3]),
        .w_10(W[1][0]), .w_11(W[1][1]), .w_12(W[1][2]), .w_13(W[1][3]),
        .w_20(W[2][0]), .w_21(W[2][1]), .w_22(W[2][2]), .w_23(W[2][3]),
        .w_30(W[3][0]), .w_31(W[3][1]), .w_32(W[3][2]), .w_33(W[3][3]),
        .act_r0(act_r0), .act_r1(act_r1),
        .act_r2(act_r2), .act_r3(act_r3),
        .valid_in(valid_row), .row_active(row_active),
        .acc_00(acc_00), .acc_01(acc_01), .acc_02(acc_02), .acc_03(acc_03),
        .acc_10(acc_10), .acc_11(acc_11), .acc_12(acc_12), .acc_13(acc_13),
        .acc_20(acc_20), .acc_21(acc_21), .acc_22(acc_22), .acc_23(acc_23),
        .acc_30(acc_30), .acc_31(acc_31), .acc_32(acc_32), .acc_33(acc_33),
        .valid_out_row(valid_out_row_raw)   // raw pulses from array
    );

endmodule
