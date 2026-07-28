# ============================================================
# Simulation TCL : tb_systolic_array.tcl
# FIX: Changed "run 1000ns" to "run -all" so all 5 testbench
#      tests complete before simulation ends.
#      Previously 1000ns was not enough for 5 test cases
#      (each test needs ~600-800ns), causing Tests 3-5 to
#      never execute and the $finish to never be reached.
# ============================================================

set curr_wave [current_wave_config]
if { [string length $curr_wave] == 0 } {
    if { [llength [get_objects]] > 0 } {
        add_wave /
        set_property needs_save false [current_wave_config]
    } else {
        send_msg_id Add_Wave-1 WARNING \
            "No top level signals found. Simulator will start without a wave window."
    }
}

# FIX: run -all  (was: run 1000ns)
run -all
