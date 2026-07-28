`timescale 1ns/1ps
// ============================================================
// Testbench : tb_bridge_top
// Project   : Low-Power 4x4 Systolic Array — AXI4-Lite Wrapper
// DUT       : Bridge_Top (wraps top → systolic_ctrl → systolic_array_4x4 → pe)
//
// Yeh testbench AXI4-Lite bus transactions ke through original
// 8 test cases run karta hai — exactly same results expected.
//
// Test Cases (same as original tb_systolic_arraypat.v):
//   Test 1 : Uniform W=2,  A=1    → acc[0][0] = 8
//   Test 2 : Zero activations     → acc[0][0] = 0
//   Test 3 : Zero weights         → acc[1][1] = 0
//   Test 4 : W=1, A=3             → acc[1][1] = 12
//   Test 5 : Negative W=-1, A=1   → acc[0][0] = -4
//   Test 6 : Max W=127, A=127     → acc[0][0] = 64516
//   Test 7 : Mixed matrix         → acc[2][2] = 30
//   Test 8 : All PEs valid check  → valid_out_row = 4'hF
//
// AXI Register Offsets:
//   0x00 CTRL        [0]=start, [1]=load_weights
//   0x04 STATUS      [0]=busy,  [1]=done, [5:2]=valid_out_row
//   0x08 SEL         [1:0]=sel_col, [3:2]=sel_row
//   0x0C ACC_OUT     acc_out[18:0] sign-extended
//   0x10 SERIAL_DATA [7:0]=byte
//   0x14 SERIAL_CTRL [4:0]=addr, [5]=we
// ============================================================

module tb_bridge_top;

    // -------------------------------------------------------
    // Parameters
    // -------------------------------------------------------
    parameter CLK_PERIOD = 20;  // 50 MHz — same as constraints

    // -------------------------------------------------------
    // AXI signals
    // -------------------------------------------------------
    reg         aclk    = 0;
    reg         aresetn = 0;

    // Write address channel
    reg  [6:0]  awaddr  = 0;
    reg  [2:0]  awprot  = 0;
    reg         awvalid = 0;
    wire        awready;

    // Write data channel
    reg  [31:0] wdata   = 0;
    reg  [3:0]  wstrb   = 4'hF;
    reg         wvalid  = 0;
    wire        wready;

    // Write response channel
    wire [1:0]  bresp;
    wire        bvalid;
    reg         bready  = 1;   // always accept response

    // Read address channel
    reg  [6:0]  araddr  = 0;
    reg  [2:0]  arprot  = 0;
    reg         arvalid = 0;
    wire        arready;

    // Read data channel
    wire [31:0] rdata;
    wire [1:0]  rresp;
    wire        rvalid;
    reg         rready  = 1;   // always accept data

    // -------------------------------------------------------
    // Pass/Fail counters
    // -------------------------------------------------------
    integer pass_count = 0;
    integer fail_count = 0;

    // -------------------------------------------------------
    // Clock generation — 50 MHz
    // -------------------------------------------------------
    always #(CLK_PERIOD/2) aclk = ~aclk;

    // -------------------------------------------------------
    // DUT Instantiation
    // -------------------------------------------------------
    Bridge_Top #(
        .C_S_AXI_DATA_WIDTH(32),
        .C_S_AXI_ADDR_WIDTH(7)
    ) u_dut (
        .s_axi_aclk    (aclk),
        .s_axi_aresetn (aresetn),
        .s_axi_awaddr  (awaddr),
        .s_axi_awprot  (awprot),
        .s_axi_awvalid (awvalid),
        .s_axi_awready (awready),
        .s_axi_wdata   (wdata),
        .s_axi_wstrb   (wstrb),
        .s_axi_wvalid  (wvalid),
        .s_axi_wready  (wready),
        .s_axi_bresp   (bresp),
        .s_axi_bvalid  (bvalid),
        .s_axi_bready  (bready),
        .s_axi_araddr  (araddr),
        .s_axi_arprot  (arprot),
        .s_axi_arvalid (arvalid),
        .s_axi_arready (arready),
        .s_axi_rdata   (rdata),
        .s_axi_rresp   (rresp),
        .s_axi_rvalid  (rvalid),
        .s_axi_rready  (rready)
    );

    // -------------------------------------------------------
    // Task : axi_write — single AXI4-Lite write transaction
    // -------------------------------------------------------
    task axi_write;
        input [6:0]  addr;
        input [31:0] data;
        begin
            // Drive address and data channels simultaneously
            // Keep valid HIGH until ready is seen (AXI4-Lite spec)
            @(posedge aclk); #1;
            awaddr  = addr;
            awvalid = 1;
            wdata   = data;
            wstrb   = 4'hF;
            wvalid  = 1;

            // Wait for AW channel handshake
            @(posedge aclk);
            while (!awready) @(posedge aclk);
            #1; awvalid = 0;

            // Wait for W channel handshake (may already be done)
            if (!wready) begin
                @(posedge aclk);
                while (!wready) @(posedge aclk);
            end
            #1; wvalid = 0;

            // Wait for write response
            @(posedge aclk);
            while (!bvalid) @(posedge aclk);
            @(posedge aclk); #1;
        end
    endtask

    // -------------------------------------------------------
    // Task : axi_read — single AXI4-Lite read transaction
    // -------------------------------------------------------
    task axi_read;
        input  [6:0]  addr;
        output [31:0] data;
        begin
            @(posedge aclk); #1;
            araddr  = addr;
            arvalid = 1;

            wait (arready);
            @(posedge aclk); #1;
            arvalid = 0;

            wait (rvalid);
            data = rdata;
            @(posedge aclk); #1;
        end
    endtask

    // -------------------------------------------------------
    // Task : serial_write_axi
    //   AXI ke through ek byte serial load karo
    //   we=1 → weight, we=0 → activation
    // -------------------------------------------------------
    task serial_write_axi;
        input        we;
        input [4:0]  addr;
        input [7:0]  data;
        begin
            // Step 1: SERIAL_DATA register mein byte likho
            axi_write(7'h10, {24'h0, data});
            // Step 2: SERIAL_CTRL likho — triggers auto serial_clk pulse
            axi_write(7'h14, {26'h0, we, addr});
        end
    endtask

    // -------------------------------------------------------
    // Task : load_weight_matrix_axi — 4x4 weight matrix
    // -------------------------------------------------------
    task load_weight_matrix_axi;
        input signed [7:0] w00,w01,w02,w03;
        input signed [7:0] w10,w11,w12,w13;
        input signed [7:0] w20,w21,w22,w23;
        input signed [7:0] w30,w31,w32,w33;
        begin
            // load_weights=1 set karo
            axi_write(7'h00, 32'h2);   // CTRL[1]=load_weights

            serial_write_axi(1, 5'd0,  w00); serial_write_axi(1, 5'd1,  w01);
            serial_write_axi(1, 5'd2,  w02); serial_write_axi(1, 5'd3,  w03);
            serial_write_axi(1, 5'd4,  w10); serial_write_axi(1, 5'd5,  w11);
            serial_write_axi(1, 5'd6,  w12); serial_write_axi(1, 5'd7,  w13);
            serial_write_axi(1, 5'd8,  w20); serial_write_axi(1, 5'd9,  w21);
            serial_write_axi(1, 5'd10, w22); serial_write_axi(1, 5'd11, w23);
            serial_write_axi(1, 5'd12, w30); serial_write_axi(1, 5'd13, w31);
            serial_write_axi(1, 5'd14, w32); serial_write_axi(1, 5'd15, w33);
        end
    endtask

    // -------------------------------------------------------
    // Task : load_act_matrix_axi — 4x4 activation matrix
    // -------------------------------------------------------
    task load_act_matrix_axi;
        input signed [7:0] a00,a01,a02,a03;
        input signed [7:0] a10,a11,a12,a13;
        input signed [7:0] a20,a21,a22,a23;
        input signed [7:0] a30,a31,a32,a33;
        begin
            serial_write_axi(0, 5'd0,  a00); serial_write_axi(0, 5'd1,  a01);
            serial_write_axi(0, 5'd2,  a02); serial_write_axi(0, 5'd3,  a03);
            serial_write_axi(0, 5'd4,  a10); serial_write_axi(0, 5'd5,  a11);
            serial_write_axi(0, 5'd6,  a12); serial_write_axi(0, 5'd7,  a13);
            serial_write_axi(0, 5'd8,  a20); serial_write_axi(0, 5'd9,  a21);
            serial_write_axi(0, 5'd10, a22); serial_write_axi(0, 5'd11, a23);
            serial_write_axi(0, 5'd12, a30); serial_write_axi(0, 5'd13, a31);
            serial_write_axi(0, 5'd14, a32); serial_write_axi(0, 5'd15, a33);
        end
    endtask

    // -------------------------------------------------------
    // Task : run_and_check_axi
    //   Computation start karo, done wait karo, result check karo
    // -------------------------------------------------------
    reg [31:0] rd_data;

    task run_and_check_axi;
        input [1:0]         row, col;
        input signed [18:0] expected;
        input [7:0]         test_num;
        reg  [31:0] status;
        reg  signed [31:0] result;
        begin
            // SEL register set karo
            axi_write(7'h08, {28'h0, row, col});

            // Start pulse — CTRL[0]=1, CTRL[1]=1 (load_weights still 1)
            axi_write(7'h00, 32'h3);

            // Poll STATUS register until done=1 (bit 1)
            status = 0;
            while (!status[1]) begin
                axi_read(7'h04, status);
                #(CLK_PERIOD);
            end

            // 2 extra cycles for stabilization
            @(posedge aclk); @(posedge aclk); #1;

            // Read ACC_OUT
            axi_read(7'h0C, rd_data);
            result = $signed(rd_data);

            if (result === $signed({{13{expected[18]}}, expected})) begin
                $display("[PASS] Test %0d: acc[%0d][%0d] = %0d",
                          test_num, row, col, result);
                pass_count = pass_count + 1;
            end else begin
                $display("[FAIL] Test %0d: acc[%0d][%0d] got=%0d, expected=%0d",
                          test_num, row, col, result,
                          $signed({{13{expected[18]}}, expected}));
                fail_count = fail_count + 1;
            end
            #(CLK_PERIOD * 5);
        end
    endtask

    // -------------------------------------------------------
    // Task : check_valid_axi — valid_out_row check
    // -------------------------------------------------------
    task check_valid_axi;
        input [3:0] expected_valid;
        input [7:0] test_num;
        reg [31:0] status;
        begin
            axi_write(7'h00, 32'h3);   // start + load_weights

            status = 0;
            while (!status[1]) begin
                axi_read(7'h04, status);
                #(CLK_PERIOD);
            end
            @(posedge aclk); @(posedge aclk); #1;

            // valid_out_row = STATUS[5:2]
            if (status[5:2] === expected_valid) begin
                $display("[PASS] Test %0d: valid_out_row = 4'h%0h",
                          test_num, status[5:2]);
                pass_count = pass_count + 1;
            end else begin
                $display("[FAIL] Test %0d: valid_out_row got=4'h%0h, expected=4'h%0h",
                          test_num, status[5:2], expected_valid);
                fail_count = fail_count + 1;
            end
            #(CLK_PERIOD * 5);
        end
    endtask

    // -------------------------------------------------------
    // MAIN TEST SEQUENCE
    // -------------------------------------------------------
    initial begin
        $dumpfile("tb_bridge_top.vcd");
        $dumpvars(0, tb_bridge_top);

        // ---- Reset sequence ----
        aresetn = 0;
        repeat(5) @(posedge aclk);
        aresetn = 1;
        repeat(3) @(posedge aclk);

        // ============================================================
        // TEST 1 : Uniform W=2, A=1 → acc[0][0] = 8
        // ============================================================
        $display("--- Test 1: Uniform W=2, A=1 => acc[0][0] = 8 ---");
        load_weight_matrix_axi(2,2,2,2, 2,2,2,2, 2,2,2,2, 2,2,2,2);
        load_act_matrix_axi   (1,1,1,1, 1,1,1,1, 1,1,1,1, 1,1,1,1);
        run_and_check_axi(0, 0, 19'sd8, 1);

        // ============================================================
        // TEST 2 : Zero Activations → acc[0][0] = 0
        // ============================================================
        $display("--- Test 2: Zero activations => acc[0][0] = 0 ---");
        load_weight_matrix_axi(5,5,5,5, 5,5,5,5, 5,5,5,5, 5,5,5,5);
        load_act_matrix_axi   (0,0,0,0, 0,0,0,0, 0,0,0,0, 0,0,0,0);
        run_and_check_axi(0, 0, 19'sd0, 2);

        // ============================================================
        // TEST 3 : Zero Weights → acc[1][1] = 0
        // ============================================================
        $display("--- Test 3: Zero weights => acc[1][1] = 0 ---");
        load_weight_matrix_axi(0,0,0,0, 0,0,0,0, 0,0,0,0, 0,0,0,0);
        load_act_matrix_axi   (7,7,7,7, 7,7,7,7, 7,7,7,7, 7,7,7,7);
        run_and_check_axi(1, 1, 19'sd0, 3);

        // ============================================================
        // TEST 4 : W=1, A=3 → acc[1][1] = 12
        // ============================================================
        $display("--- Test 4: W=1, A=3 => acc[1][1] = 12 ---");
        load_weight_matrix_axi(1,1,1,1, 1,1,1,1, 1,1,1,1, 1,1,1,1);
        load_act_matrix_axi   (3,3,3,3, 3,3,3,3, 3,3,3,3, 3,3,3,3);
        run_and_check_axi(1, 1, 19'sd12, 4);

        // ============================================================
        // TEST 5 : Negative Weights W=-1, A=1 → acc[0][0] = -4
        // ============================================================
        $display("--- Test 5: W=-1, A=1 => acc[0][0] = -4 ---");
        load_weight_matrix_axi(8'hFF,8'hFF,8'hFF,8'hFF,
                               8'hFF,8'hFF,8'hFF,8'hFF,
                               8'hFF,8'hFF,8'hFF,8'hFF,
                               8'hFF,8'hFF,8'hFF,8'hFF);
        load_act_matrix_axi   (1,1,1,1, 1,1,1,1, 1,1,1,1, 1,1,1,1);
        run_and_check_axi(0, 0, -19'sd4, 5);

        // ============================================================
        // TEST 6 : Max Values W=127, A=127 → acc[0][0] = 64516
        // ============================================================
        $display("--- Test 6: W=127, A=127 => acc[0][0] = 64516 ---");
        load_weight_matrix_axi(127,127,127,127, 127,127,127,127,
                               127,127,127,127, 127,127,127,127);
        load_act_matrix_axi   (127,127,127,127, 127,127,127,127,
                               127,127,127,127, 127,127,127,127);
        run_and_check_axi(0, 0, 19'sd64516, 6);

        // ============================================================
        // TEST 7 : Mixed Matrix → acc[2][2] = 30
        // W row2=[1,2,3,4], A col2=[3,3,3,3]
        // acc[2][2] = 1*3+2*3+3*3+4*3 = 30
        // ============================================================
        $display("--- Test 7: Mixed matrix => acc[2][2] = 30 ---");
        load_weight_matrix_axi(1,2,3,4, 1,2,3,4, 1,2,3,4, 1,2,3,4);
        load_act_matrix_axi   (1,2,3,4, 1,2,3,4, 1,2,3,4, 1,2,3,4);
        run_and_check_axi(2, 2, 19'sd30, 7);

        // ============================================================
        // TEST 8 : All PEs valid → valid_out_row = 4'hF
        // ============================================================
        $display("--- Test 8: All PEs valid => valid_out_row = 4'hF ---");
        load_weight_matrix_axi(1,1,1,1, 1,1,1,1, 1,1,1,1, 1,1,1,1);
        load_act_matrix_axi   (1,1,1,1, 1,1,1,1, 1,1,1,1, 1,1,1,1);
        check_valid_axi(4'hF, 8);

        // ============================================================
        // FINAL SUMMARY
        // ============================================================
        $display("");
        $display("============================================");
        $display("  TESTBENCH SUMMARY — Bridge_Top AXI");
        $display("  Total Tests : %0d", pass_count + fail_count);
        $display("  PASSED      : %0d", pass_count);
        $display("  FAILED      : %0d", fail_count);
        if (fail_count == 0)
            $display("  RESULT : *** ALL TESTS PASSED ***");
        else
            $display("  RESULT : *** SOME TESTS FAILED ***");
        $display("============================================");
        $finish;
    end

    // -------------------------------------------------------
    // Timeout guard — 5ms
    // -------------------------------------------------------
    initial begin
        #5000000;
        $display("[TIMEOUT] Simulation exceeded 5ms limit!");
        $finish;
    end

endmodule
