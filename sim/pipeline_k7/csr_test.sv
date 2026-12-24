`timescale 1ns/1ps

module tb_rtthread_csr_smoke;
    localparam DATAWIDTH = 32;

    logic clk;
    logic rst;

    // csr_file I/O
    logic [11:0] csr_raddr;
    logic [11:0] csr_waddr;
    logic [DATAWIDTH-1:0] csr_wdata;
    logic csr_we;
    logic [DATAWIDTH-1:0] csr_rdata;

    logic exception_valid;
    logic [DATAWIDTH-1:0] exception_pc;
    logic [DATAWIDTH-1:0] exception_cause;
    logic mret_valid;

    logic [DATAWIDTH-1:0] mtvec_out;
    logic [DATAWIDTH-1:0] mepc_out;

    logic timer_IT;
    logic timer_trap;

    // CCTL I/O
    logic [DATAWIDTH-1:0] instr;
    logic [DATAWIDTH-1:0] cctl_exception_cause;
    logic cctl_is_mret;
    logic cctl_csr_flag;
    logic cctl_csr_flush;
    logic cctl_csr_we;

    // CSR_ALU I/O
    logic [DATAWIDTH-1:0] r1data;
    logic [DATAWIDTH-1:0] csr_val;
    logic [4:0] imm_;
    logic [2:0] funct3;
    logic [DATAWIDTH-1:0] back_CSR;
    logic [DATAWIDTH-1:0] back_RF;

    csr_file #(.DATAWIDTH(DATAWIDTH)) u_csr_file (
        .clk(clk),
        .rst(rst),
        .csr_raddr(csr_raddr),
        .csr_waddr(csr_waddr),
        .csr_wdata(csr_wdata),
        .csr_we(csr_we),
        .csr_rdata(csr_rdata),
        .exception_valid(exception_valid),
        .exception_pc(exception_pc),
        .exception_cause(exception_cause),
        .mret_valid(mret_valid),
        .mtvec_out(mtvec_out),
        .mepc_out(mepc_out),
        .timer_IT(timer_IT),
        .timer_trap(timer_trap)
    );

    CCTL #(.DATAWIDTH(DATAWIDTH)) u_cctl (
        .instr(instr),
        .exception_cause(cctl_exception_cause),
        .is_mret(cctl_is_mret),
        .csr_flag(cctl_csr_flag),
        .csr_flush(cctl_csr_flush),
        .csr_we(cctl_csr_we)
    );

    CSR_ALU #(.DATAWIDTH(DATAWIDTH)) u_csr_alu (
        .r1data(r1data),
        .csr_val(csr_val),
        .imm_(imm_),
        .funct3(funct3),
        .back_CSR(back_CSR),
        .back_RF(back_RF)
    );

    always #5 clk = ~clk;

    task automatic csr_write(input [11:0] addr, input [31:0] data);
        begin
            @(negedge clk);
            csr_waddr = addr;
            csr_wdata = data;
            csr_we = 1'b1;
            @(negedge clk);
            csr_we = 1'b0;
        end
    endtask

    task automatic csr_read_check(input [11:0] addr, input [31:0] expected, input string name);
        begin
            csr_raddr = addr;
            #1;
            if (csr_rdata !== expected) begin
                $error("%s mismatch: got=0x%08x expected=0x%08x", name, csr_rdata, expected);
                $fatal(1);
            end
        end
    endtask

    task automatic check(input logic cond, input string msg);
        begin
            if (!cond) begin
                $error("CHECK FAILED: %s", msg);
                $fatal(1);
            end
        end
    endtask

    initial begin
        $display("[TB] RT-Thread CSR smoke test start");

        clk = 1'b0;
        rst = 1'b1;

        csr_raddr = '0;
        csr_waddr = '0;
        csr_wdata = '0;
        csr_we = 1'b0;

        exception_valid = 1'b0;
        exception_pc = '0;
        exception_cause = '0;
        mret_valid = 1'b0;

        timer_IT = 1'b0;

        instr = 32'h0000_0013; // nop

        r1data = '0;
        csr_val = '0;
        imm_ = '0;
        funct3 = 3'b000;

        repeat (2) @(negedge clk);
        rst = 1'b0;
        @(negedge clk);

        // 1) reset state sanity
        csr_read_check(12'h300, 32'h0000_0000, "mstatus after reset");
        csr_read_check(12'h304, 32'h0000_0000, "mie after reset");
        csr_read_check(12'h305, 32'h0000_0000, "mtvec after reset");

        // 2) CSR instruction decode checks (CCTL)
        instr = 32'h0000_0073; // ecall
        #1;
        check(cctl_csr_flag  == 1'b1, "ecall should set csr_flag");
        check(cctl_csr_flush == 1'b1, "ecall should flush");
        check(cctl_csr_we    == 1'b0, "ecall should not write csr");
        check(cctl_is_mret   == 1'b0, "ecall is not mret");
        check(cctl_exception_cause == 32'd11, "ecall cause should be 11");

        instr = 32'h3020_0073; // mret
        #1;
        check(cctl_csr_flag  == 1'b1, "mret should set csr_flag");
        check(cctl_csr_flush == 1'b1, "mret should flush");
        check(cctl_is_mret   == 1'b1, "mret decode failed");

        instr = 32'h3040_10f3; // csrrw x1,mie,x0 (just for decode path)
        #1;
        check(cctl_csr_flag  == 1'b1, "csr op should set csr_flag");
        check(cctl_csr_flush == 1'b0, "csr op should not flush");
        check(cctl_csr_we    == 1'b1, "csr op should enable csr write");

        // 3) CSR_ALU behavior checks (csrrs/csrrc/csrrwi family)
        csr_val = 32'h0000_0008;
        r1data  = 32'h0000_0080;
        funct3  = 3'b010; // CSRRS
        #1;
        check(back_RF  == csr_val, "CSRRS back_RF should return old csr");
        check(back_CSR == 32'h0000_0088, "CSRRS set bits failed");

        csr_val = 32'h0000_00ff;
        r1data  = 32'h0000_000f;
        funct3  = 3'b011; // CSRRC
        #1;
        check(back_CSR == 32'h0000_00f0, "CSRRC clear bits failed");

        csr_val = 32'h0000_0000;
        imm_    = 5'd8;
        funct3  = 3'b110; // CSRRSI
        #1;
        check(back_CSR == 32'h0000_0008, "CSRRSI set immediate bits failed");

        // 4) emulate RT-Thread essential timer interrupt enable sequence:
        //    mstatus.MIE = 1, mie.MTIE = 1
        csr_write(12'h300, 32'h0000_0008);
        csr_write(12'h304, 32'h0000_0080);

        // trap should assert when timer pulse arrives
        timer_IT = 1'b1;
        #1;
        check(timer_trap == 1'b1, "timer_trap should assert when MIE&MTIE&timer_IT are true");

        // 5) exception capture: mepc/mcause should latch on trap entry
        exception_pc    = 32'h8000_0100;
        exception_cause = 32'h8000_0007;
        exception_valid = 1'b1;
        @(negedge clk);
        exception_valid = 1'b0;

        csr_read_check(12'h341, 32'h8000_0100, "mepc on timer trap");
        csr_read_check(12'h342, 32'h8000_0007, "mcause on timer trap");

        // 6) mret should restore global interrupt enable from MPIE
        // prepare mstatus.MPIE=1 while MIE=0
        csr_write(12'h300, 32'h0000_0080);
        mret_valid = 1'b1;
        @(negedge clk);
        mret_valid = 1'b0;
        csr_read_check(12'h300, 32'h0000_0088, "mstatus after mret restore");

        $display("[TB] PASS: RT-Thread CSR smoke test finished.");
        $finish;
    end

endmodule
