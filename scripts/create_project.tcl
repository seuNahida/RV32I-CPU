# ==============================================================================
# Vivado Project Recreation Script for JYD2025-RV32I-CPU
# ==============================================================================
# Usage (from repo root or Vivado Tcl Console):
#   vivado -mode batch -source scripts/create_project.tcl -tclargs k7
#   vivado -mode gui   -source scripts/create_project.tcl -tclargs k7 test_src
#   vivado -mode gui   -source scripts/create_project.tcl -tclargs a7 src2
#   vivado -mode gui   -source scripts/create_project.tcl -tclargs single src0
#
# Arguments:
#   arg0 (target)  : k7 (default) | a7 | single
#   arg1 (coe_set) : test_src | src0 | src1 | src2 | rv32i_cpu
# ==============================================================================

set script_dir [file normalize [file dirname [info script]]]
set repo_root  [file normalize [file join $script_dir ".."]]

# Parse arguments
set target "k7"
if { $argc >= 1 } {
    set target [string tolower [lindex $argv 0]]
}

set coe_set ""
if { $argc >= 2 } {
    set coe_set [lindex $argv 1]
}

switch -- $target {
    "k7" {
        set proj_name "rv32i_pipeline_k7"
        set part_name "xc7k325tffg900-2"
        set rtl_sub   "pipeline_k7"
        set sim_sub   "pipeline_k7"
        set xdc_file  [file join $repo_root "xdc" "kintex7_digital_twin.xdc"]
        if { $coe_set eq "" } { set coe_set "test_src" }
    }
    "a7" {
        set proj_name "rv32i_pipeline_a7"
        set part_name "xc7a35tfgg484-1"
        set rtl_sub   "pipeline_a7"
        set sim_sub   "pipeline_a7"
        set xdc_file  [file join $repo_root "xdc" "artix7_a704.xdc"]
        if { $coe_set eq "" } { set coe_set "src2" }
    }
    "single" {
        set proj_name "rv32i_single_golden"
        set part_name "xc7k325tffg900-2"
        set rtl_sub   "single_golden"
        set sim_sub   "single_golden"
        set xdc_file  [file join $repo_root "xdc" "kintex7_digital_twin.xdc"]
        if { $coe_set eq "" } { set coe_set "src0" }
    }
    default {
        error "Unknown target '$target'. Valid targets: k7, a7, single"
    }
}

set build_dir [file join $repo_root "build" $proj_name]
set irom_coe  [file normalize [file join $repo_root "coe" $coe_set "irom.coe"]]
set dram_coe  [file normalize [file join $repo_root "coe" $coe_set "dram.coe"]]

if { ![file exists $irom_coe] } {
    error "IROM COE file not found: $irom_coe"
}
if { ![file exists $dram_coe] } {
    error "DRAM COE file not found: $dram_coe"
}

puts "============================================================"
puts "Creating Vivado Project : $proj_name"
puts "Target FPGA Part        : $part_name"
puts "Output Directory        : $build_dir"
puts "IROM COE                : $irom_coe"
puts "DRAM COE                : $dram_coe"
puts "============================================================"

# Create project
create_project $proj_name $build_dir -part $part_name -force
set_property target_language Verilog [current_project]
set_property default_lib xil_defaultlib [current_project]

# ------------------------------------------------------------------------------
# 1. Add RTL sources (sources_1)
# ------------------------------------------------------------------------------
set rtl_core_dir [file join $repo_root "rtl" $rtl_sub "core"]
set rtl_soc_dir  [file join $repo_root "rtl" $rtl_sub "soc"]

set rtl_files [concat \
    [glob -nocomplain -directory $rtl_core_dir *.sv *.v] \
    [glob -nocomplain -directory $rtl_soc_dir  *.sv *.v] \
]
add_files -fileset sources_1 -norecurse $rtl_files

# ------------------------------------------------------------------------------
# 2. Add Constraints (constrs_1)
# ------------------------------------------------------------------------------
add_files -fileset constrs_1 -norecurse $xdc_file

# ------------------------------------------------------------------------------
# 3. Add Simulation sources (sim_1)
# ------------------------------------------------------------------------------
set sim_dir   [file join $repo_root "sim" $sim_sub]
set sim_files [glob -nocomplain -directory $sim_dir *.sv *.v]
if { [llength $sim_files] > 0 } {
    add_files -fileset sim_1 -norecurse $sim_files
}

# ------------------------------------------------------------------------------
# 4. Recreate IP Cores (IROM, DRAM, pll)
# ------------------------------------------------------------------------------
if { $target eq "k7" } {
    # IROM: 32-bit x 65536 Single Port ROM (BRAM)
    create_ip -name blk_mem_gen -vendor xilinx.com -library ip -module_name IROM
    set_property -dict [list \
        CONFIG.Memory_Type {Single_Port_ROM} \
        CONFIG.Write_Width_A {32} \
        CONFIG.Write_Depth_A {65536} \
        CONFIG.Enable_A {Always_Enabled} \
        CONFIG.Register_PortA_Output_of_Memory_Primitives {false} \
        CONFIG.Load_Init_File {true} \
        CONFIG.Coe_File $irom_coe \
    ] [get_ips IROM]

    # DRAM: 32-bit x 65536 Single Port RAM with Byte Write Enable (BRAM)
    create_ip -name blk_mem_gen -vendor xilinx.com -library ip -module_name DRAM
    set_property -dict [list \
        CONFIG.Memory_Type {Single_Port_RAM} \
        CONFIG.Use_Byte_Write_Enable {true} \
        CONFIG.Byte_Size {8} \
        CONFIG.Write_Width_A {32} \
        CONFIG.Write_Depth_A {65536} \
        CONFIG.Enable_A {Always_Enabled} \
        CONFIG.Register_PortA_Output_of_Memory_Primitives {false} \
        CONFIG.Load_Init_File {true} \
        CONFIG.Coe_File $dram_coe \
    ] [get_ips DRAM]

    # PLL: 200 MHz Diff In -> 100 MHz clk_out1 & clk_out2
    create_ip -name clk_wiz -vendor xilinx.com -library ip -module_name pll
    set_property -dict [list \
        CONFIG.PRIMITIVE {PLL} \
        CONFIG.PRIM_SOURCE {Differential_clock_capable_pin} \
        CONFIG.PRIM_IN_FREQ {200.000} \
        CONFIG.CLKOUT1_REQUESTED_OUT_FREQ {100.000} \
        CONFIG.CLKOUT2_USED {true} \
        CONFIG.CLKOUT2_REQUESTED_OUT_FREQ {100.000} \
        CONFIG.USE_RESET {false} \
        CONFIG.USE_LOCKED {true} \
    ] [get_ips pll]

} elseif { $target eq "a7" } {
    # IROM: 32-bit x 32768 Single Port ROM (BRAM, sized for Artix-7 35T)
    create_ip -name blk_mem_gen -vendor xilinx.com -library ip -module_name IROM
    set_property -dict [list \
        CONFIG.Memory_Type {Single_Port_ROM} \
        CONFIG.Write_Width_A {32} \
        CONFIG.Write_Depth_A {32768} \
        CONFIG.Enable_A {Always_Enabled} \
        CONFIG.Register_PortA_Output_of_Memory_Primitives {false} \
        CONFIG.Load_Init_File {true} \
        CONFIG.Coe_File $irom_coe \
    ] [get_ips IROM]

    # DRAM: 32-bit x 16384 Single Port RAM with Byte Write Enable (BRAM, sized for Artix-7 35T)
    create_ip -name blk_mem_gen -vendor xilinx.com -library ip -module_name DRAM
    set_property -dict [list \
        CONFIG.Memory_Type {Single_Port_RAM} \
        CONFIG.Use_Byte_Write_Enable {true} \
        CONFIG.Byte_Size {8} \
        CONFIG.Write_Width_A {32} \
        CONFIG.Write_Depth_A {16384} \
        CONFIG.Enable_A {Always_Enabled} \
        CONFIG.Register_PortA_Output_of_Memory_Primitives {false} \
        CONFIG.Load_Init_File {true} \
        CONFIG.Coe_File $dram_coe \
    ] [get_ips DRAM]

    # PLL (MMCM): 50 MHz Single-Ended In -> 120 MHz clk_out1 & clk_out2
    create_ip -name clk_wiz -vendor xilinx.com -library ip -module_name pll
    set_property -dict [list \
        CONFIG.PRIMITIVE {MMCM} \
        CONFIG.PRIM_SOURCE {Single_ended_clock_capable_pin} \
        CONFIG.PRIM_IN_FREQ {50.000} \
        CONFIG.CLKOUT1_REQUESTED_OUT_FREQ {120.000} \
        CONFIG.CLKOUT2_USED {true} \
        CONFIG.CLKOUT2_REQUESTED_OUT_FREQ {120.000} \
        CONFIG.USE_RESET {false} \
        CONFIG.USE_LOCKED {true} \
    ] [get_ips pll]

} elseif { $target eq "single" } {
    # IROM: 32-bit x 4096 Distributed ROM
    create_ip -name dist_mem_gen -vendor xilinx.com -library ip -module_name IROM
    set_property -dict [list \
        CONFIG.depth {4096} \
        CONFIG.data_width {32} \
        CONFIG.memory_type {rom} \
        CONFIG.coefficient_file $irom_coe \
    ] [get_ips IROM]

    # DRAM: 32-bit x 65536 Distributed Single Port RAM
    create_ip -name dist_mem_gen -vendor xilinx.com -library ip -module_name DRAM
    set_property -dict [list \
        CONFIG.depth {65536} \
        CONFIG.data_width {32} \
        CONFIG.memory_type {single_port_ram} \
        CONFIG.coefficient_file $dram_coe \
    ] [get_ips DRAM]

    # PLL: 200 MHz Diff In -> 80 MHz clk_out1 & clk_out2
    create_ip -name clk_wiz -vendor xilinx.com -library ip -module_name pll
    set_property -dict [list \
        CONFIG.PRIMITIVE {PLL} \
        CONFIG.PRIM_SOURCE {Differential_clock_capable_pin} \
        CONFIG.PRIM_IN_FREQ {200.000} \
        CONFIG.CLKOUT1_REQUESTED_OUT_FREQ {80.000} \
        CONFIG.CLKOUT2_USED {true} \
        CONFIG.CLKOUT2_REQUESTED_OUT_FREQ {80.000} \
        CONFIG.USE_RESET {false} \
        CONFIG.USE_LOCKED {true} \
    ] [get_ips pll]
}

# ------------------------------------------------------------------------------
# 5. Set Top Modules & Update Compile Order
# ------------------------------------------------------------------------------
set_property top top [get_filesets sources_1]
set_property top tb_myCPU [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

puts "============================================================"
puts "Project '$proj_name' created successfully at: $build_dir"
puts "============================================================"
