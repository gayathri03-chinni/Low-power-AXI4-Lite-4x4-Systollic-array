`timescale 1ns/1ps
// ============================================================
// Module  : Bridge_Top
// Project : Low-Power 4x4 Systolic Array Accelerator
// Board   : ZC702 (xc7z020clg484-1)
// Purpose : AXI4-Lite wrapper — Zynq PS <-> systolic array top
//
// AXI4-Lite Register Map (byte address = offset):
//
//   Offset  | Name        | R/W | Description
//   --------|-------------|-----|----------------------------------
//   0x00    | CTRL        | R/W | [0]=start (auto-clear)
//           |             |     | [1]=load_weights (level)
//   0x04    | STATUS      | RO  | [0]=busy, [1]=done
//           |             |     | [5:2]=valid_out_row
//   0x08    | SEL         | R/W | [1:0]=sel_col, [3:2]=sel_row
//   0x0C    | ACC_OUT     | RO  | acc_out[18:0] sign-ext to 32b
//   0x10    | SERIAL_DATA | WO  | [7:0]=serial_in byte
//   0x14    | SERIAL_CTRL | WO  | [4:0]=serial_addr
//           |             |     | [5]=serial_we (1=weight,0=act)
//           |             |     | writing this reg auto-pulses
//           |             |     | serial_clk for 1 cycle
//
// How to use from PS (C code):
//   // Load weight W[0][0] = 5 at addr 0
//   WRITE(BASE + 0x10, 5);
//   WRITE(BASE + 0x14, (1<<5) | 0);   // we=1, addr=0
//
//   // Load activation A[0][0] = 3 at addr 0
//   WRITE(BASE + 0x10, 3);
//   WRITE(BASE + 0x14, (0<<5) | 0);   // we=0, addr=0
//
//   // Trigger computation
//   WRITE(BASE + 0x00, 0x3);           // load_weights=1, start=1
//
//   // Poll until done
//   while (!(READ(BASE + 0x04) & 0x2));
//
//   // Read result PE[row=1][col=2]
//   WRITE(BASE + 0x08, (1<<2)|2);
//   int32_t result = READ(BASE + 0x0C);
// ============================================================

module Bridge_Top #(
    parameter C_S_AXI_DATA_WIDTH = 32,
    parameter C_S_AXI_ADDR_WIDTH = 7
)(
    // AXI4-Lite Slave Interface
    input  wire                             s_axi_aclk,
    input  wire                             s_axi_aresetn,

    // Write address channel
    input  wire [C_S_AXI_ADDR_WIDTH-1:0]   s_axi_awaddr,
    input  wire [2:0]                       s_axi_awprot,
    input  wire                             s_axi_awvalid,
    output reg                              s_axi_awready,

    // Write data channel
    input  wire [C_S_AXI_DATA_WIDTH-1:0]   s_axi_wdata,
    input  wire [C_S_AXI_DATA_WIDTH/8-1:0] s_axi_wstrb,
    input  wire                             s_axi_wvalid,
    output reg                              s_axi_wready,

    // Write response channel
    output reg  [1:0]                       s_axi_bresp,
    output reg                              s_axi_bvalid,
    input  wire                             s_axi_bready,

    // Read address channel
    input  wire [C_S_AXI_ADDR_WIDTH-1:0]   s_axi_araddr,
    input  wire [2:0]                       s_axi_arprot,
    input  wire                             s_axi_arvalid,
    output reg                              s_axi_arready,

    // Read data channel
    output reg  [C_S_AXI_DATA_WIDTH-1:0]   s_axi_rdata,
    output reg  [1:0]                       s_axi_rresp,
    output reg                              s_axi_rvalid,
    input  wire                             s_axi_rready
);

    // ----------------------------------------------------------------
    // Internal registers (PS-writable)
    // ----------------------------------------------------------------
    reg         reg_start;          // CTRL[0]  — self-clearing
    reg         reg_load_weights;   // CTRL[1]  — level signal
    reg [1:0]   reg_sel_col;        // SEL[1:0]
    reg [1:0]   reg_sel_row;        // SEL[3:2]
    reg [7:0]   reg_serial_data;    // SERIAL_DATA[7:0]
    reg [4:0]   reg_serial_addr;    // SERIAL_CTRL[4:0]
    reg         reg_serial_we;      // SERIAL_CTRL[5]
    reg         reg_serial_clk;     // 1-cycle auto pulse
    reg         serial_clk_next;    // pipeline for pulse

    // ----------------------------------------------------------------
    // Wires from systolic array
    // ----------------------------------------------------------------
    wire        arr_busy;
    wire        arr_done;
    wire signed [18:0] arr_acc_out;
    wire [3:0]  arr_valid_out_row;

    // ----------------------------------------------------------------
    // Systolic array top instantiation
    // ----------------------------------------------------------------
    top u_top (
        .clk          (s_axi_aclk),
        .rst_n        (s_axi_aresetn),
        .start        (reg_start),
        .load_weights (reg_load_weights),
        .busy         (arr_busy),
        .done         (arr_done),
        .serial_in    (reg_serial_data),
        .serial_clk   (reg_serial_clk),
        .serial_we    (reg_serial_we),
        .serial_addr  (reg_serial_addr),
        .sel_row      (reg_sel_row),
        .sel_col      (reg_sel_col),
        .acc_out      (arr_acc_out),
        .valid_out_row(arr_valid_out_row)
    );

    // ----------------------------------------------------------------
    // AXI Write state machine
    // ----------------------------------------------------------------
    reg [C_S_AXI_ADDR_WIDTH-1:0] wr_addr_lat;
    reg [C_S_AXI_DATA_WIDTH-1:0] wr_data_lat;
    reg                           wr_pending;

    always @(posedge s_axi_aclk or negedge s_axi_aresetn) begin
        if (!s_axi_aresetn) begin
            s_axi_awready    <= 1'b0;
            s_axi_wready     <= 1'b0;
            s_axi_bvalid     <= 1'b0;
            s_axi_bresp      <= 2'b00;
            wr_addr_lat      <= {C_S_AXI_ADDR_WIDTH{1'b0}};
            wr_data_lat      <= {C_S_AXI_DATA_WIDTH{1'b0}};
            wr_pending       <= 1'b0;
            reg_start        <= 1'b0;
            reg_load_weights <= 1'b0;
            reg_sel_col      <= 2'b00;
            reg_sel_row      <= 2'b00;
            reg_serial_data  <= 8'h00;
            reg_serial_addr  <= 5'd0;
            reg_serial_we    <= 1'b0;
            reg_serial_clk   <= 1'b0;
            serial_clk_next  <= 1'b0;
        end else begin
            // Auto-clear start after 1 cycle
            reg_start       <= 1'b0;
            // Serial clock 1-cycle pulse
            reg_serial_clk  <= serial_clk_next;
            serial_clk_next <= 1'b0;

            // Accept write address
            if (s_axi_awvalid && !wr_pending && !s_axi_bvalid) begin
                s_axi_awready <= 1'b1;
                wr_addr_lat   <= s_axi_awaddr;
            end else
                s_axi_awready <= 1'b0;

            // Accept write data
            if (s_axi_wvalid && !wr_pending && !s_axi_bvalid) begin
                s_axi_wready <= 1'b1;
                wr_data_lat  <= s_axi_wdata;
            end else
                s_axi_wready <= 1'b0;

            // Both channels accepted → mark pending
            // Use current-cycle valid+condition (not registered ready)
            // because ready is registered and would miss the same cycle
            if ((s_axi_awvalid && !wr_pending && !s_axi_bvalid) &&
                (s_axi_wvalid  && !wr_pending && !s_axi_bvalid))
                wr_pending <= 1'b1;

            // Commit write
            if (wr_pending) begin
                case (wr_addr_lat[6:2])
                    5'h00: begin  // 0x00 CTRL
                        reg_start        <= wr_data_lat[0];
                        reg_load_weights <= wr_data_lat[1];
                    end
                    // 0x04 STATUS — read only, ignore
                    5'h02: begin  // 0x08 SEL
                        reg_sel_col <= wr_data_lat[1:0];
                        reg_sel_row <= wr_data_lat[3:2];
                    end
                    // 0x0C ACC_OUT — read only, ignore
                    5'h04: begin  // 0x10 SERIAL_DATA
                        reg_serial_data <= wr_data_lat[7:0];
                    end
                    5'h05: begin  // 0x14 SERIAL_CTRL — triggers serial_clk
                        reg_serial_addr <= wr_data_lat[4:0];
                        reg_serial_we   <= wr_data_lat[5];
                        serial_clk_next <= 1'b1;
                    end
                    default: ;
                endcase

                wr_pending   <= 1'b0;
                s_axi_bvalid <= 1'b1;
                s_axi_bresp  <= 2'b00;  // OKAY
            end

            // Release write response
            if (s_axi_bvalid && s_axi_bready)
                s_axi_bvalid <= 1'b0;
        end
    end

    // ----------------------------------------------------------------
    // AXI Read state machine
    // ----------------------------------------------------------------
    always @(posedge s_axi_aclk or negedge s_axi_aresetn) begin
        if (!s_axi_aresetn) begin
            s_axi_arready <= 1'b0;
            s_axi_rvalid  <= 1'b0;
            s_axi_rdata   <= {C_S_AXI_DATA_WIDTH{1'b0}};
            s_axi_rresp   <= 2'b00;
        end else begin
            if (s_axi_arvalid && !s_axi_rvalid) begin
                s_axi_arready <= 1'b1;

                case (s_axi_araddr[6:2])
                    5'h00:  // 0x00 CTRL
                        s_axi_rdata <= {{30{1'b0}},
                                        reg_load_weights, reg_start};
                    5'h01:  // 0x04 STATUS
                        s_axi_rdata <= {{26{1'b0}},
                                        arr_valid_out_row,
                                        arr_done, arr_busy};
                    5'h02:  // 0x08 SEL
                        s_axi_rdata <= {{28{1'b0}},
                                        reg_sel_row, reg_sel_col};
                    5'h03:  // 0x0C ACC_OUT (19-bit sign-extended to 32)
                        s_axi_rdata <= {{13{arr_acc_out[18]}},
                                        arr_acc_out};
                    5'h04:  // 0x10 SERIAL_DATA
                        s_axi_rdata <= {{24{1'b0}}, reg_serial_data};
                    5'h05:  // 0x14 SERIAL_CTRL
                        s_axi_rdata <= {{26{1'b0}},
                                        reg_serial_we, reg_serial_addr};
                    default:
                        s_axi_rdata <= 32'hDEAD_BEEF;
                endcase

                s_axi_rresp  <= 2'b00;
                s_axi_rvalid <= 1'b1;
            end else
                s_axi_arready <= 1'b0;

            if (s_axi_rvalid && s_axi_rready)
                s_axi_rvalid <= 1'b0;
        end
    end

endmodule
