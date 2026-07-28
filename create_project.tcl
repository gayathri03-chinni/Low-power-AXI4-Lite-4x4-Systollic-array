# ============================================================
# create_project.tcl
# Vivado Tcl Console mein run karo:
#   source {C:/path/to/systolic_array_wrapper/create_project.tcl}
# ============================================================

set project_name "systolic_axi_wrapper"
set project_dir  [file dirname [info script]]
set part_name    "xc7z020clg484-1"

create_project $project_name $project_dir/$project_name -part $part_name -force
set_property board_part xilinx.com:zc702:part0:1.4 [current_project]
set_property target_language Verilog [current_project]
set_property simulator_language Mixed [current_project]

# RTL sources
add_files -norecurse [list \
    $project_dir/rtl/pe.v \
    $project_dir/rtl/systolic_array_4x4.v \
    $project_dir/rtl/systolic_ctrl.v \
    $project_dir/rtl/top.v \
    $project_dir/rtl/Bridge_Top.v \
]

# Constraints
add_files -fileset constrs_1 -norecurse \
    $project_dir/constraints/constraints.xdc

# Simulation — NEW AXI testbench
add_files -fileset sim_1 -norecurse \
    $project_dir/tb/tb_bridge_top.v

# Set tops
set_property top Bridge_Top [current_fileset]
set_property top tb_bridge_top [get_filesets sim_1]
set_property top_lib xil_defaultlib [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

puts ""
puts "============================================"
puts "  Project created!"
puts "  Design Top  : Bridge_Top"
puts "  Sim Top     : tb_bridge_top"
puts "  Next steps  :"
puts "  1. Flow -> Run Simulation"
puts "  2. Flow -> Run Synthesis"
puts "  3. Run Implementation"
puts "  4. Generate Bitstream"
puts "============================================"
