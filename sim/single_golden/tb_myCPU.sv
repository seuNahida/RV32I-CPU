`timescale 1ns / 1ps

module tb_myCPU;
    reg clk;

    // ==========================================
    // 1. 官方的 SoC 顶层例化
    // ==========================================
    top uut (
        .i_sys_clk_p(clk),
        .i_sys_clk_n(~clk),
        .i_uart_rx(1'b1),
        .o_uart_tx(),
        .virtual_led(),  
        .virtual_seg()
    );

    // ==========================================
    // 2. 时钟生成 (保持和流水线工程 100% 一致)
    // ==========================================
    // 强烈建议两边的仿真时钟和超时时间保持绝对一致
    // 100MHz (周期 10ns，半周期 5ns)
    initial begin
        clk = 0;
        forever #5 clk = ~clk; 
    end

    // ==========================================
    // 3. ???♂? 自动化 Diff 验证探针 (Golden 单周期版)
    // ==========================================
    integer trace_file;

    initial begin
        // 打开专门给 Python 脚本看的文件 (单周期生成的叫 trace_golden.txt)
        trace_file = $fopen("trace_golden.txt", "w");
        if (trace_file == 0) begin
            $display("? 致命错误：无法创建 trace_golden.txt！");
            $finish;
        end
        $display("? Golden Trace 文件开启成功，开始记录单周期标准答案...");

        // 设定超时时间，务必和你流水线里设置的完全一样！(例如 50000ns)
        #10000000;
        $display("?? 仿真超时结束，保存文件。");
        $fclose(trace_file);
        $stop;
    end

   // 4. 核心抓取逻辑 (Golden 去重版)
    logic [31:0] last_trace_pc = 32'hFFFF_FFFF; // 用于记录上一次打印的 PC

    always_ff @(posedge clk) begin
        if (uut.student_top_inst.Core_cpu.cpu_rst == 1'b0) begin 
            
            if (uut.student_top_inst.Core_cpu.RegWrite == 1'b1 && 
                uut.student_top_inst.Core_cpu.instr[11:7] !== 5'b0 &&
                uut.student_top_inst.Core_cpu.pc !== last_trace_pc) begin // <--- 关键防抖滤镜！
                
                $fdisplay(trace_file, "PC=%8h, R[%2d]=%8h", 
                    uut.student_top_inst.Core_cpu.pc,               
                    uut.student_top_inst.Core_cpu.instr[11:7],      
                    uut.student_top_inst.Core_cpu.wdata);           
                
                // 更新记录
                last_trace_pc <= uut.student_top_inst.Core_cpu.pc;
            end
        end
    end

endmodule