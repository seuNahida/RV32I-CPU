# ================================================================
#  Vivado Simulation TCL Script
#
#  Usage (in Vivado Tcl Console):
#    source Artix.srcs/sim_1/new/run_sim.tcl
#
#  Or from command line:
#    vivado -mode batch -source Artix.srcs/sim_1/new/run_sim.tcl
# ================================================================

# Choose which testbench to run:
#   "unit"  - csr_unit_tb   (fast, direct CSR testing)
#   "cpu"   - csr_tb        (full CPU integration)
set TEST_MODE "unit"

# ---- Open project ----
open_project Artix.xpr

# ---- Update compile order ----
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

# ---- Set top & run ----
if {$TEST_MODE eq "unit"} {
    set_property top csr_unit_tb [get_filesets sim_1]
    puts "Running csr_unit_tb (CSR unit test)..."
} else {
    set_property top csr_tb [get_filesets sim_1]
    puts "Running csr_tb (CPU integration test)..."
}

# ---- Launch simulation ----
launch_simulation

# ---- Run until finish ----
run all

# ---- Close ----
close_sim
puts "Simulation complete."
puts "Check the Tcl Console for PASS/FAIL results."
