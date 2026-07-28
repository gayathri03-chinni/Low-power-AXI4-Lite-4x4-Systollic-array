`timescale 1ns/1ps
// ============================================================
// Module  : systolic_ctrl
// Project : Low-Power 4x4 Systolic Array Accelerator
// FIX     : Added acc_clear output — pulses HIGH for 1 cycle
//           at the very start of COMPUTE state. This clears
//           all PE acc_regs before new data flows in, so
//           back-to-back test runs don't accumulate old values.
// ============================================================

module systolic_ctrl (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        start,
    output reg         busy,
    output reg         done,
    output reg         acc_clear,    // NEW: 1-cycle pulse to clear PE accumulators

    // Raw activations (4 rows x 4 cols = 16 values)
    input  wire signed [7:0] a00,a01,a02,a03,
    input  wire signed [7:0] a10,a11,a12,a13,
    input  wire signed [7:0] a20,a21,a22,a23,
    input  wire signed [7:0] a30,a31,a32,a33,

    // Skewed outputs to array
    output reg  signed [7:0] act_r0, act_r1, act_r2, act_r3,
    output reg  [3:0]  valid_row,
    output reg  [3:0]  row_active
);

    localparam IDLE    = 2'd0;
    localparam COMPUTE = 2'd1;
    localparam DRAIN   = 2'd2;
    localparam DONE    = 2'd3;

    reg [1:0] state;
    reg [3:0] cycle_cnt;
    reg [3:0] drain_cnt;

    // Store activation matrix internally
    reg signed [7:0] A [0:3][0:3];

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state      <= IDLE;
            busy       <= 1'b0;
            done       <= 1'b0;
            acc_clear  <= 1'b0;
            cycle_cnt  <= 4'd0;
            drain_cnt  <= 4'd0;
            row_active <= 4'b1111;
            valid_row  <= 4'b0000;
            act_r0 <= 8'sd0; act_r1 <= 8'sd0;
            act_r2 <= 8'sd0; act_r3 <= 8'sd0;
        end else begin
            done      <= 1'b0;
            acc_clear <= 1'b0;   // default: no clear

            case (state)
                IDLE: begin
                    busy      <= 1'b0;
                    valid_row <= 4'b0000;
                    if (start) begin
                        // Latch activation matrix
                        A[0][0]<=a00; A[0][1]<=a01; A[0][2]<=a02; A[0][3]<=a03;
                        A[1][0]<=a10; A[1][1]<=a11; A[1][2]<=a12; A[1][3]<=a13;
                        A[2][0]<=a20; A[2][1]<=a21; A[2][2]<=a22; A[2][3]<=a23;
                        A[3][0]<=a30; A[3][1]<=a31; A[3][2]<=a32; A[3][3]<=a33;
                        cycle_cnt  <= 4'd0;
                        row_active <= 4'b1111;
                        busy       <= 1'b1;
                        acc_clear  <= 1'b1;   // PULSE: clear all PE accumulators
                        state      <= COMPUTE;
                    end
                end

                COMPUTE: begin
                    cycle_cnt <= cycle_cnt + 1;

                    // Row 0: active cycles 0-3
                    if (cycle_cnt <= 3) begin
                        act_r0       <= A[0][cycle_cnt];
                        valid_row[0] <= 1'b1;
                    end else begin
                        act_r0       <= 8'sd0;
                        valid_row[0] <= 1'b0;
                    end

                    // Row 1: active cycles 1-4
                    if (cycle_cnt >= 1 && cycle_cnt <= 4) begin
                        act_r1       <= A[1][cycle_cnt - 1];
                        valid_row[1] <= 1'b1;
                    end else begin
                        act_r1       <= 8'sd0;
                        valid_row[1] <= 1'b0;
                    end

                    // Row 2: active cycles 2-5
                    if (cycle_cnt >= 2 && cycle_cnt <= 5) begin
                        act_r2       <= A[2][cycle_cnt - 2];
                        valid_row[2] <= 1'b1;
                    end else begin
                        act_r2       <= 8'sd0;
                        valid_row[2] <= 1'b0;
                    end

                    // Row 3: active cycles 3-6
                    if (cycle_cnt >= 3 && cycle_cnt <= 6) begin
                        act_r3       <= A[3][cycle_cnt - 3];
                        valid_row[3] <= 1'b1;
                    end else begin
                        act_r3       <= 8'sd0;
                        valid_row[3] <= 1'b0;
                    end

                    if (cycle_cnt == 4'd7) begin
                        state     <= DRAIN;
                        drain_cnt <= 4'd0;
                    end
                end

                DRAIN: begin
                    valid_row <= 4'b0000;
                    drain_cnt <= drain_cnt + 1;
                    if (drain_cnt == 4'd3)
                        state <= DONE;
                end

                DONE: begin
                    done  <= 1'b1;
                    busy  <= 1'b0;
                    state <= IDLE;
                end
            endcase
        end
    end

endmodule
