set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]

set_property PACKAGE_PIN R4 [get_ports i_sys_clk]
set_property IOSTANDARD LVCMOS33 [get_ports i_sys_clk]

set_property PACKAGE_PIN P20 [get_ports i_uart_rx]
set_property IOSTANDARD LVCMOS33 [get_ports i_uart_rx]

set_property PACKAGE_PIN T20 [get_ports o_uart_tx]
set_property IOSTANDARD LVCMOS33 [get_ports o_uart_tx]

#set_property PACKAGE_PIN T3 [get_ports i_key]
#set_property IOSTANDARD LVCMOS33 [get_ports i_key]








create_debug_core u_ila_0 ila
set_property ALL_PROBE_SAME_MU true [get_debug_cores u_ila_0]
set_property ALL_PROBE_SAME_MU_CNT 1 [get_debug_cores u_ila_0]
set_property C_ADV_TRIGGER false [get_debug_cores u_ila_0]
set_property C_DATA_DEPTH 1024 [get_debug_cores u_ila_0]
set_property C_EN_STRG_QUAL false [get_debug_cores u_ila_0]
set_property C_INPUT_PIPE_STAGES 0 [get_debug_cores u_ila_0]
set_property C_TRIGIN_EN false [get_debug_cores u_ila_0]
set_property C_TRIGOUT_EN false [get_debug_cores u_ila_0]
set_property port_width 1 [get_debug_ports u_ila_0/clk]
connect_debug_port u_ila_0/clk [get_nets [list pll_inst/inst/clk_out1]]
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe0]
set_property port_width 32 [get_debug_ports u_ila_0/probe0]
connect_debug_port u_ila_0/probe0 [get_nets [list {student_top_inst/bridge_inst/counter_inst/cnt_ms_bin[0]} {student_top_inst/bridge_inst/counter_inst/cnt_ms_bin[1]} {student_top_inst/bridge_inst/counter_inst/cnt_ms_bin[2]} {student_top_inst/bridge_inst/counter_inst/cnt_ms_bin[3]} {student_top_inst/bridge_inst/counter_inst/cnt_ms_bin[4]} {student_top_inst/bridge_inst/counter_inst/cnt_ms_bin[5]} {student_top_inst/bridge_inst/counter_inst/cnt_ms_bin[6]} {student_top_inst/bridge_inst/counter_inst/cnt_ms_bin[7]} {student_top_inst/bridge_inst/counter_inst/cnt_ms_bin[8]} {student_top_inst/bridge_inst/counter_inst/cnt_ms_bin[9]} {student_top_inst/bridge_inst/counter_inst/cnt_ms_bin[10]} {student_top_inst/bridge_inst/counter_inst/cnt_ms_bin[11]} {student_top_inst/bridge_inst/counter_inst/cnt_ms_bin[12]} {student_top_inst/bridge_inst/counter_inst/cnt_ms_bin[13]} {student_top_inst/bridge_inst/counter_inst/cnt_ms_bin[14]} {student_top_inst/bridge_inst/counter_inst/cnt_ms_bin[15]} {student_top_inst/bridge_inst/counter_inst/cnt_ms_bin[16]} {student_top_inst/bridge_inst/counter_inst/cnt_ms_bin[17]} {student_top_inst/bridge_inst/counter_inst/cnt_ms_bin[18]} {student_top_inst/bridge_inst/counter_inst/cnt_ms_bin[19]} {student_top_inst/bridge_inst/counter_inst/cnt_ms_bin[20]} {student_top_inst/bridge_inst/counter_inst/cnt_ms_bin[21]} {student_top_inst/bridge_inst/counter_inst/cnt_ms_bin[22]} {student_top_inst/bridge_inst/counter_inst/cnt_ms_bin[23]} {student_top_inst/bridge_inst/counter_inst/cnt_ms_bin[24]} {student_top_inst/bridge_inst/counter_inst/cnt_ms_bin[25]} {student_top_inst/bridge_inst/counter_inst/cnt_ms_bin[26]} {student_top_inst/bridge_inst/counter_inst/cnt_ms_bin[27]} {student_top_inst/bridge_inst/counter_inst/cnt_ms_bin[28]} {student_top_inst/bridge_inst/counter_inst/cnt_ms_bin[29]} {student_top_inst/bridge_inst/counter_inst/cnt_ms_bin[30]} {student_top_inst/bridge_inst/counter_inst/cnt_ms_bin[31]}]]
create_debug_core u_ila_1 ila
set_property ALL_PROBE_SAME_MU true [get_debug_cores u_ila_1]
set_property ALL_PROBE_SAME_MU_CNT 1 [get_debug_cores u_ila_1]
set_property C_ADV_TRIGGER false [get_debug_cores u_ila_1]
set_property C_DATA_DEPTH 1024 [get_debug_cores u_ila_1]
set_property C_EN_STRG_QUAL false [get_debug_cores u_ila_1]
set_property C_INPUT_PIPE_STAGES 0 [get_debug_cores u_ila_1]
set_property C_TRIGIN_EN false [get_debug_cores u_ila_1]
set_property C_TRIGOUT_EN false [get_debug_cores u_ila_1]
set_property port_width 1 [get_debug_ports u_ila_1/clk]
connect_debug_port u_ila_1/clk [get_nets [list pll_inst/inst/clk_out2]]
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_1/probe0]
set_property port_width 32 [get_debug_ports u_ila_1/probe0]
connect_debug_port u_ila_1/probe0 [get_nets [list {student_top_inst/bridge_inst/seg_wdata[0]} {student_top_inst/bridge_inst/seg_wdata[1]} {student_top_inst/bridge_inst/seg_wdata[2]} {student_top_inst/bridge_inst/seg_wdata[3]} {student_top_inst/bridge_inst/seg_wdata[4]} {student_top_inst/bridge_inst/seg_wdata[5]} {student_top_inst/bridge_inst/seg_wdata[6]} {student_top_inst/bridge_inst/seg_wdata[7]} {student_top_inst/bridge_inst/seg_wdata[8]} {student_top_inst/bridge_inst/seg_wdata[9]} {student_top_inst/bridge_inst/seg_wdata[10]} {student_top_inst/bridge_inst/seg_wdata[11]} {student_top_inst/bridge_inst/seg_wdata[12]} {student_top_inst/bridge_inst/seg_wdata[13]} {student_top_inst/bridge_inst/seg_wdata[14]} {student_top_inst/bridge_inst/seg_wdata[15]} {student_top_inst/bridge_inst/seg_wdata[16]} {student_top_inst/bridge_inst/seg_wdata[17]} {student_top_inst/bridge_inst/seg_wdata[18]} {student_top_inst/bridge_inst/seg_wdata[19]} {student_top_inst/bridge_inst/seg_wdata[20]} {student_top_inst/bridge_inst/seg_wdata[21]} {student_top_inst/bridge_inst/seg_wdata[22]} {student_top_inst/bridge_inst/seg_wdata[23]} {student_top_inst/bridge_inst/seg_wdata[24]} {student_top_inst/bridge_inst/seg_wdata[25]} {student_top_inst/bridge_inst/seg_wdata[26]} {student_top_inst/bridge_inst/seg_wdata[27]} {student_top_inst/bridge_inst/seg_wdata[28]} {student_top_inst/bridge_inst/seg_wdata[29]} {student_top_inst/bridge_inst/seg_wdata[30]} {student_top_inst/bridge_inst/seg_wdata[31]}]]
set_property C_CLK_INPUT_FREQ_HZ 300000000 [get_debug_cores dbg_hub]
set_property C_ENABLE_CLK_DIVIDER false [get_debug_cores dbg_hub]
set_property C_USER_SCAN_CHAIN 1 [get_debug_cores dbg_hub]
connect_debug_port dbg_hub/clk [get_nets cpu_clk]
