# ============================================================
# tb_bridge_top.tcl — Vivado Simulation Script
# Run karne ka tarika:
#   Vivado → Flow → Run Simulation → Run Behavioral Simulation
#   (Simulation settings mein tb_bridge_top select karo)
# ============================================================

# Waveform setup
add_wave_divider "=== CLOCK & RESET ==="
add_wave /tb_bridge_top/aclk
add_wave /tb_bridge_top/aresetn

add_wave_divider "=== AXI WRITE ADDRESS ==="
add_wave /tb_bridge_top/awaddr
add_wave /tb_bridge_top/awvalid
add_wave /tb_bridge_top/awready

add_wave_divider "=== AXI WRITE DATA ==="
add_wave /tb_bridge_top/wdata
add_wave /tb_bridge_top/wvalid
add_wave /tb_bridge_top/wready

add_wave_divider "=== AXI WRITE RESPONSE ==="
add_wave /tb_bridge_top/bvalid
add_wave /tb_bridge_top/bresp
add_wave /tb_bridge_top/bready

add_wave_divider "=== AXI READ ADDRESS ==="
add_wave /tb_bridge_top/araddr
add_wave /tb_bridge_top/arvalid
add_wave /tb_bridge_top/arready

add_wave_divider "=== AXI READ DATA ==="
add_wave /tb_bridge_top/rdata
add_wave /tb_bridge_top/rvalid
add_wave /tb_bridge_top/rready

add_wave_divider "=== SYSTOLIC ARRAY INTERNALS ==="
add_wave /tb_bridge_top/u_dut/u_top/arr_busy
add_wave /tb_bridge_top/u_dut/u_top/arr_done
add_wave -radix decimal /tb_bridge_top/u_dut/u_top/arr_acc_out
add_wave /tb_bridge_top/u_dut/u_top/arr_valid_out_row

# Run simulation
run 50ms
