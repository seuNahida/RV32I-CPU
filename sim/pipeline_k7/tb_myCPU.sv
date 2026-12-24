`timescale 1ns / 1ps

module tb_myCPU;
    reg clk;

    // 官方的 SoC 顶层例化
    top uut (
        .i_sys_clk_p(clk),
        .i_sys_clk_n(~clk),
        .i_uart_rx(1'b1),
        .o_uart_tx(),
        .virtual_led(),  
        .virtual_seg()
    );

    // 时钟生成：修正为 100MHz (周期 10ns，半周期 5ns)
    initial begin
        clk = 0;
        forever #5 clk = ~clk; 
    end

    // ==========================================
    // ???♂? 自动化 Diff 验证探针 (Pipeline 版) ???♂?
    // ==========================================
    integer trace_file;

    initial begin
        // 1. 打开专门给 Python 脚本看的文件
        trace_file = $fopen("trace_pipeline.txt", "w");
        if (trace_file == 0) begin
            $display("? 致命错误：无法创建 trace_pipeline.txt！");
            $finish;
        end
        $display("? 流水线 Trace 文件开启成功，开始监控写回(WB)阶段...");

        // 2. 设定超时时间，防止死循环 (50000ns = 5000个周期)
        #5000000;
        $display("?? 仿真超时结束，保存文件。");
        $fclose(trace_file);
        $display("===== Performance =====");
        $display("Cycles:       %0d", uut.student_top_inst.Core_cpu.perf_cycle_count);
        $display("Instructions: %0d", uut.student_top_inst.Core_cpu.perf_instr_count);
        $display("CPI:          %0f", 
        real'(uut.student_top_inst.Core_cpu.perf_cycle_count) / 
        real'(uut.student_top_inst.Core_cpu.perf_instr_count));
        $stop;
    end

    // 3. 在时钟边沿抓取内部深处的信号 (Pipeline 去重版)
    logic [31:0] last_trace_pc = 32'hFFFF_FFFF;

    always_ff @(posedge clk) begin
        if (uut.student_top_inst.Core_cpu.cpu_rst == 1'b0) begin 
            
            // 探针必须指向你新增加的第 6 级寄存器 (wb_)，而不是 mem_wb_
            if (uut.student_top_inst.Core_cpu.wb_pc !== 32'hxxxx_xxxx && 
                uut.student_top_inst.Core_cpu.wb_RegWrite == 1'b1 && 
                uut.student_top_inst.Core_cpu.wb_rd !== 5'b0 &&
                uut.student_top_inst.Core_cpu.wb_pc !== last_trace_pc) begin 
                
                // 打印第 6 级的 PC、目的寄存器和写入的数据
                $fdisplay(trace_file, "PC=%8h, R[%2d]=%8h", 
                    uut.student_top_inst.Core_cpu.wb_pc, 
                    uut.student_top_inst.Core_cpu.wb_rd, 
                    uut.student_top_inst.Core_cpu.torf_result);
                
                // 记录这次打印的 PC，防止 Stall 导致重复打印
                last_trace_pc <= uut.student_top_inst.Core_cpu.wb_pc; 
            end
        end
    end

endmodule