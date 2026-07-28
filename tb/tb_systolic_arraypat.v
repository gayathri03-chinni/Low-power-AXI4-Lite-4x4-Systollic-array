`timescale 1ns/1ps
// ============================================================
// Testbench : tb_systolic_array
// Project   : Low-Power 4x4 Systolic Array MAC Accelerator
// Device    : Zynq xc7z020clg484-1 (ZC702)
// Author    : Verified Complete Testbench
//
// Test Cases:
//   Test 1 : Uniform matrix  W=2,  A=1  → acc[0][0] = 8
//   Test 2 : Zero activations           → acc[0][0] = 0
//   Test 3 : Zero weights               → acc[1][1] = 0
//   Test 4 : Identity-like  W=1, A=3    → acc[1][1] = 12
//   Test 5 : Negative weights W=-1,A=1  → acc[0][0] = -4
//   Test 6 : Max positive   W=127,A=127 → acc[0][0] = 64516
//   Test 7 : Mixed matrix (known result) → acc[2][2] checked
//   Test 8 : All PEs valid check        → valid_out_row = 4'hF
// ============================================================

module tb_systolic_array;

    // -------------------------------------------------------
    // Clock & Reset
    // -------------------------------------------------------
    reg clk   = 0;
    reg rst_n = 0;
    always #5 clk = ~clk;   // 100 MHz clock

    // -------------------------------------------------------
    // DUT Port Declarations
    // -------------------------------------------------------
    reg        start        = 0;
    reg        load_weights = 0;
    wire       busy;
    wire       done;

    reg [7:0]  serial_in   = 0;
    reg        serial_clk  = 0;
    reg        serial_we   = 0;
    reg [4:0]  serial_addr = 0;

    reg [1:0]  sel_row = 0;
    reg [1:0]  sel_col = 0;

    wire signed [18:0] acc_out;
    wire [3:0]         valid_out_row;

    // -------------------------------------------------------
    // Pass / Fail Counters
    // -------------------------------------------------------
    integer pass_count = 0;
    integer fail_count = 0;

    // -------------------------------------------------------
    // DUT Instantiation
    // -------------------------------------------------------
    top u_dut (
        .clk           (clk),
        .rst_n         (rst_n),
        .start         (start),
        .load_weights  (load_weights),
        .busy          (busy),
        .done          (done),
        .serial_in     (serial_in),
        .serial_clk    (serial_clk),
        .serial_we     (serial_we),
        .serial_addr   (serial_addr),
        .sel_row       (sel_row),
        .sel_col       (sel_col),
        .acc_out       (acc_out),
        .valid_out_row (valid_out_row)
    );

    // -------------------------------------------------------
    // Task : serial_write — ek single value serial load karo
    // -------------------------------------------------------
    task serial_write;
        input        we;
        input [4:0]  addr;
        input [7:0]  data;
        begin
            @(negedge clk);
            serial_we   = we;
            serial_addr = addr;
            serial_in   = data;
            #2; serial_clk = 1; #3;
            serial_clk = 0; #5;
        end
    endtask

    // -------------------------------------------------------
    // Task : load_weight_matrix — 4x4 weight matrix load karo
    // -------------------------------------------------------
    task load_weight_matrix;
        input signed [7:0] w00,w01,w02,w03;
        input signed [7:0] w10,w11,w12,w13;
        input signed [7:0] w20,w21,w22,w23;
        input signed [7:0] w30,w31,w32,w33;
        begin
            load_weights = 1;
            serial_write(1, 0,  w00); serial_write(1, 1,  w01);
            serial_write(1, 2,  w02); serial_write(1, 3,  w03);
            serial_write(1, 4,  w10); serial_write(1, 5,  w11);
            serial_write(1, 6,  w12); serial_write(1, 7,  w13);
            serial_write(1, 8,  w20); serial_write(1, 9,  w21);
            serial_write(1, 10, w22); serial_write(1, 11, w23);
            serial_write(1, 12, w30); serial_write(1, 13, w31);
            serial_write(1, 14, w32); serial_write(1, 15, w33);
            load_weights = 0;
        end
    endtask

    // -------------------------------------------------------
    // Task : load_act_matrix — 4x4 activation matrix load karo
    // -------------------------------------------------------
    task load_act_matrix;
        input signed [7:0] a00,a01,a02,a03;
        input signed [7:0] a10,a11,a12,a13;
        input signed [7:0] a20,a21,a22,a23;
        input signed [7:0] a30,a31,a32,a33;
        begin
            serial_write(0, 0,  a00); serial_write(0, 1,  a01);
            serial_write(0, 2,  a02); serial_write(0, 3,  a03);
            serial_write(0, 4,  a10); serial_write(0, 5,  a11);
            serial_write(0, 6,  a12); serial_write(0, 7,  a13);
            serial_write(0, 8,  a20); serial_write(0, 9,  a21);
            serial_write(0, 10, a22); serial_write(0, 11, a23);
            serial_write(0, 12, a30); serial_write(0, 13, a31);
            serial_write(0, 14, a32); serial_write(0, 15, a33);
        end
    endtask

    // -------------------------------------------------------
    // Task : run_and_check — computation run karo + result check
    // -------------------------------------------------------
    task run_and_check;
        input [1:0]          row, col;
        input signed [18:0]  expected;
        input [7:0]          test_num;
        begin
            sel_row = row;
            sel_col = col;
            @(posedge clk); #1;
            start = 1;
            @(posedge clk); #1;
            start = 0;
            wait (done == 1);
            // 2 extra cycles for acc_out stabilization
            @(posedge clk); @(posedge clk); #1;
            if ($signed(acc_out) === expected) begin
                $display("[PASS] Test %0d: acc[%0d][%0d] = %0d",
                          test_num, row, col, $signed(acc_out));
                pass_count = pass_count + 1;
            end else begin
                $display("[FAIL] Test %0d: acc[%0d][%0d] got=%0d, expected=%0d",
                          test_num, row, col, $signed(acc_out), expected);
                fail_count = fail_count + 1;
            end
            #50;
        end
    endtask

    // -------------------------------------------------------
    // Task : check_valid — valid_out_row check karo
    // -------------------------------------------------------
    task check_valid;
        input [3:0]  expected_valid;
        input [7:0]  test_num;
        begin
            @(posedge clk); #1;
            start = 1;
            @(posedge clk); #1;
            start = 0;
            wait (done == 1);
            @(posedge clk); @(posedge clk); #1;
            if (valid_out_row === expected_valid) begin
                $display("[PASS] Test %0d: valid_out_row = 4'h%0h (all PEs valid)",
                          test_num, valid_out_row);
                pass_count = pass_count + 1;
            end else begin
                $display("[FAIL] Test %0d: valid_out_row got=4'h%0h, expected=4'h%0h",
                          test_num, valid_out_row, expected_valid);
                fail_count = fail_count + 1;
            end
            #50;
        end
    endtask

    // -------------------------------------------------------
    // MAIN TEST SEQUENCE
    // -------------------------------------------------------
    initial begin
        $dumpfile("tb_systolic_array.vcd");
        $dumpvars(0, tb_systolic_array);

        // ---- Reset sequence ----
        rst_n = 0;
        #30;
        rst_n = 1;
        #20;

        // ============================================================
        // TEST 1 : Uniform Matrix — W=2(all), A=1(all)
        // Expected: acc[0][0] = 1*2 + 1*2 + 1*2 + 1*2 = 8
        // ============================================================
        $display("--- Test 1: Uniform W=2, A=1 => acc[0][0] = 8 ---");
        load_weight_matrix(2,2,2,2,  2,2,2,2,  2,2,2,2,  2,2,2,2);
        load_act_matrix   (1,1,1,1,  1,1,1,1,  1,1,1,1,  1,1,1,1);
        run_and_check(0, 0, 19'sd8, 1);

        // ============================================================
        // TEST 2 : Zero Activations
        // Expected: acc[0][0] = 0 (koi bhi weight ho)
        // ============================================================
        $display("--- Test 2: Zero activations => acc[0][0] = 0 ---");
        load_weight_matrix(5,5,5,5,  5,5,5,5,  5,5,5,5,  5,5,5,5);
        load_act_matrix   (0,0,0,0,  0,0,0,0,  0,0,0,0,  0,0,0,0);
        run_and_check(0, 0, 19'sd0, 2);

        // ============================================================
        // TEST 3 : Zero Weights
        // Expected: acc[1][1] = 0 (koi bhi activation ho)
        // ============================================================
        $display("--- Test 3: Zero weights => acc[1][1] = 0 ---");
        load_weight_matrix(0,0,0,0,  0,0,0,0,  0,0,0,0,  0,0,0,0);
        load_act_matrix   (7,7,7,7,  7,7,7,7,  7,7,7,7,  7,7,7,7);
        run_and_check(1, 1, 19'sd0, 3);

        // ============================================================
        // TEST 4 : Identity-Like — W=1(all), A=3(all)
        // Expected: acc[1][1] = 3*1 + 3*1 + 3*1 + 3*1 = 12
        // ============================================================
        $display("--- Test 4: W=1, A=3 => acc[1][1] = 12 ---");
        load_weight_matrix(1,1,1,1,  1,1,1,1,  1,1,1,1,  1,1,1,1);
        load_act_matrix   (3,3,3,3,  3,3,3,3,  3,3,3,3,  3,3,3,3);
        run_and_check(1, 1, 19'sd12, 4);

        // ============================================================
        // TEST 5 : Negative Weights (sign extension check)
        // W = -1 (8'hFF in 2's complement), A = 1
        // Expected: acc[0][0] = (-1)*1 + (-1)*1 + (-1)*1 + (-1)*1 = -4
        // ============================================================
        $display("--- Test 5: W=-1(all), A=1(all) => acc[0][0] = -4 ---");
        load_weight_matrix(8'hFF,8'hFF,8'hFF,8'hFF,
                           8'hFF,8'hFF,8'hFF,8'hFF,
                           8'hFF,8'hFF,8'hFF,8'hFF,
                           8'hFF,8'hFF,8'hFF,8'hFF);
        load_act_matrix   (1,1,1,1,  1,1,1,1,  1,1,1,1,  1,1,1,1);
        run_and_check(0, 0, -19'sd4, 5);

        // ============================================================
        // TEST 6 : Maximum Positive Value (overflow boundary check)
        // W=127, A=127 → acc[0][0] = 127*127*4 = 64516
        // 19-bit signed max = 262143 — no overflow
        // ============================================================
        $display("--- Test 6: W=127, A=127 => acc[0][0] = 64516 ---");
        load_weight_matrix(127,127,127,127,  127,127,127,127,
                           127,127,127,127,  127,127,127,127);
        load_act_matrix   (127,127,127,127,  127,127,127,127,
                           127,127,127,127,  127,127,127,127);
        run_and_check(0, 0, 19'sd64516, 6);

        // ============================================================
        // TEST 7 : Mixed Matrix — acc[2][2] check
        // Row 2 of W = [1, 2, 3, 4]
        // Col 2 of A = [1, 2, 3, 4]  (A stored row-major)
        // acc[2][2] = W[2][0]*A[0][2] + W[2][1]*A[1][2]
        //           + W[2][2]*A[2][2] + W[2][3]*A[3][2]
        //           = 1*3 + 2*3 + 3*3 + 4*3 = 3+6+9+12 = 30
        // ============================================================
        $display("--- Test 7: Mixed matrix => acc[2][2] = 30 ---");
        load_weight_matrix(
            1, 2, 3, 4,
            1, 2, 3, 4,
            1, 2, 3, 4,
            1, 2, 3, 4
        );
        load_act_matrix(
            1, 2, 3, 4,
            1, 2, 3, 4,
            1, 2, 3, 4,
            1, 2, 3, 4
        );
        run_and_check(2, 2, 19'sd30, 7);

        // ============================================================
        // TEST 8 : All PEs Valid Check
        // valid_out_row should be 4'hF after computation
        // ============================================================
        $display("--- Test 8: All PEs valid => valid_out_row = 4'hF ---");
        load_weight_matrix(1,1,1,1,  1,1,1,1,  1,1,1,1,  1,1,1,1);
        load_act_matrix   (1,1,1,1,  1,1,1,1,  1,1,1,1,  1,1,1,1);
        check_valid(4'hF, 8);

        // ============================================================
        // FINAL SUMMARY
        // ============================================================
        $display("");
        $display("============================================");
        $display("  TESTBENCH SUMMARY");
        $display("  Total Tests : %0d", pass_count + fail_count);
        $display("  PASSED      : %0d", pass_count);
        $display("  FAILED      : %0d", fail_count);
        if (fail_count == 0)
            $display("  RESULT      : *** ALL TESTS PASSED *** ");
        else
            $display("  RESULT      : *** SOME TESTS FAILED *** ");
        $display("============================================");
        $finish;
    end

    // -------------------------------------------------------
    // Timeout Guard — 2ms simulation time limit
    // -------------------------------------------------------
    initial begin
        #2000000;
        $display("[TIMEOUT] Simulation exceeded time limit!");
        $finish;
    end

endmodule
