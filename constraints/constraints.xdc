# ============================================================
# Constraints : Bridge_Top — AXI4-Lite Wrapper
# Board       : ZC702 (xc7z020clg484-1)
# Top Module  : Bridge_Top
# Clock       : 50 MHz (period 20ns) — same as original design
# ============================================================

# Primary clock — AXI clock drives everything
create_clock -name s_axi_aclk -period 20.000 [get_ports s_axi_aclk]
set_clock_uncertainty -setup 0.200 [get_clocks s_axi_aclk]
set_clock_uncertainty -hold  0.100 [get_clocks s_axi_aclk]

# ---- Write address channel inputs ----
set_input_delay -clock s_axi_aclk -max 4.0 [get_ports {s_axi_awaddr s_axi_awvalid s_axi_awprot}]
set_input_delay -clock s_axi_aclk -min 1.0 [get_ports {s_axi_awaddr s_axi_awvalid s_axi_awprot}]

# ---- Write data channel inputs ----
set_input_delay -clock s_axi_aclk -max 4.0 [get_ports {s_axi_wdata s_axi_wstrb s_axi_wvalid}]
set_input_delay -clock s_axi_aclk -min 1.0 [get_ports {s_axi_wdata s_axi_wstrb s_axi_wvalid}]

# ---- Write response channel input ----
set_input_delay -clock s_axi_aclk -max 4.0 [get_ports {s_axi_bready}]
set_input_delay -clock s_axi_aclk -min 1.0 [get_ports {s_axi_bready}]

# ---- Read address channel inputs ----
set_input_delay -clock s_axi_aclk -max 4.0 [get_ports {s_axi_araddr s_axi_arvalid s_axi_arprot}]
set_input_delay -clock s_axi_aclk -min 1.0 [get_ports {s_axi_araddr s_axi_arvalid s_axi_arprot}]

# ---- Read data channel input ----
set_input_delay -clock s_axi_aclk -max 4.0 [get_ports {s_axi_rready}]
set_input_delay -clock s_axi_aclk -min 1.0 [get_ports {s_axi_rready}]

# ---- Reset input — false path (async reset, no timing needed) ----
set_input_delay -clock s_axi_aclk -max 4.0 [get_ports {s_axi_aresetn}]
set_input_delay -clock s_axi_aclk -min 1.0 [get_ports {s_axi_aresetn}]
set_false_path -from [get_ports s_axi_aresetn]

# ---- Write response channel outputs ----
set_output_delay -clock s_axi_aclk -max 4.0 [get_ports {s_axi_awready s_axi_wready}]
set_output_delay -clock s_axi_aclk -min 1.0 [get_ports {s_axi_awready s_axi_wready}]
set_output_delay -clock s_axi_aclk -max 4.0 [get_ports {s_axi_bresp s_axi_bvalid}]
set_output_delay -clock s_axi_aclk -min 1.0 [get_ports {s_axi_bresp s_axi_bvalid}]

# ---- Read data channel outputs ----
set_output_delay -clock s_axi_aclk -max 4.0 [get_ports {s_axi_arready}]
set_output_delay -clock s_axi_aclk -min 1.0 [get_ports {s_axi_arready}]
set_output_delay -clock s_axi_aclk -max 4.0 [get_ports {s_axi_rdata s_axi_rresp s_axi_rvalid}]
set_output_delay -clock s_axi_aclk -min 1.0 [get_ports {s_axi_rdata s_axi_rresp s_axi_rvalid}]

# ---- Allow bitstream without physical pin assignments ----
# (for simulation/demo — remove these for final board deployment)
set_property SEVERITY {Warning} [get_drc_checks NSTD-1]
set_property SEVERITY {Warning} [get_drc_checks UCIO-1]
