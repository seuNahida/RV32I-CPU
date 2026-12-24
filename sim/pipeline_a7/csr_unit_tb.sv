`timescale 1ns / 1ps
////////////////////////////////////////////////////////////////////////////////
//
// csr_file Unit Testbench  (v3 - debug with direct register access)
//
////////////////////////////////////////////////////////////////////////////////

module csr_unit_tb;

    logic clk, rst;
    logic [11:0] csr_raddr, csr_waddr;
    logic [31:0] csr_wdata;
    logic csr_we;
    logic [31:0] csr_rdata;

    logic exception_valid;
    logic [31:0] exception_pc;
    logic [31:0] exception_cause;
    logic mret_valid;

    logic [31:0] mtvec_out, mepc_out;
    logic timer_IT;
    logic timer_trap;

    csr_file dut (.*);

    always #10 clk = ~clk;

    integer pass, fail;

    task check(input string name, input logic [31:0] actual, input logic [31:0] expected);
        if (actual === expected) begin
            $display("  [PASS] %s: 0x%08h", name, actual); pass++;
        end else begin
            $display("  [FAIL] %s: got 0x%08h, expected 0x%08h", name, actual, expected); fail++;
        end
    endtask

    task check_bit(input string name, input logic actual, input logic expected);
        if (actual === expected) begin
            $display("  [PASS] %s: %b", name, actual); pass++;
        end else begin
            $display("  [FAIL] %s: got %b, expected %b", name, actual, expected); fail++;
        end
    endtask

    // ============================================================
    initial begin
        pass = 0; fail = 0;
        clk = 0; rst = 1;
        csr_raddr = '0; csr_waddr = '0; csr_wdata = '0; csr_we = 0;
        exception_valid = 0; exception_pc = '0; exception_cause = '0;
        mret_valid = 0; timer_IT = 0;

        repeat (5) @(posedge clk);
        rst = 0;
        @(posedge clk);  // one full cycle after reset release
        @(negedge clk);

        $display("==============================================");
        $display(" csr_file Unit Tests  (v3 - direct reg reads)");
        $display("==============================================");

        // ========================================================
        // T1: Read after reset (use direct internal regs)
        // ========================================================
        check("T1a: mtvec=0",    dut.mtvec,   32'd0);
        check("T1b: mie=0",      dut.mie,     32'd0);
        check("T1c: mepc=0",     dut.mepc,    32'd0);
        check("T1d: mcause=0",   dut.mcause,  32'd0);
        check("T1e: mstatus=0",  dut.mstatus, 32'd0);

        // ========================================================
        // T2: Write CSR & readback via internal regs
        // ========================================================
        csr_waddr = 12'h305; csr_wdata = 32'h8000_0100; csr_we = 1;
        @(posedge clk); csr_we = 0;
        @(posedge clk);  // let write settle
        check("T2a: mtvec internal",   dut.mtvec, 32'h8000_0100);
        check("T2b: mtvec_out port",   mtvec_out,  32'h8000_0100);

        csr_waddr = 12'h304; csr_wdata = 32'h0000_0080; csr_we = 1;
        @(posedge clk); csr_we = 0;
        @(posedge clk);
        check("T2c: mie internal",     dut.mie,    32'h0000_0080);

        csr_waddr = 12'h300; csr_wdata = 32'h0000_1888; csr_we = 1;
        @(posedge clk); csr_we = 0;
        @(posedge clk);
        check("T2d: mstatus internal", dut.mstatus, 32'h0000_1888);
        check_bit("T2e: MIE=1",        dut.mstatus[3], 1'b1);
        check_bit("T2f: MPIE=1",       dut.mstatus[7], 1'b1);

        // ========================================================
        // T3: Timer Interrupt Trap
        // ========================================================
        $display("--- T3: Timer Interrupt ---");
        $display("  pre:  mstatus=0x%08h mie=0x%08h", dut.mstatus, dut.mie);

        exception_valid = 1;
        exception_pc    = 32'h8000_0050;
        exception_cause = 32'h8000_0007;
        timer_IT        = 1;
        @(posedge clk);
        timer_IT        = 0;
        exception_valid = 0;
        @(posedge clk);  // let exception settle
        $display("  post: mstatus=0x%08h mepc=0x%08h mcause=0x%08h",
                 dut.mstatus, dut.mepc, dut.mcause);
        check("T3a: mcause=0x80000007",  dut.mcause,   32'h8000_0007);
        check_bit("T3b: MIE=0",          dut.mstatus[3], 1'b0);
        check_bit("T3c: MPIE=1",         dut.mstatus[7], 1'b1);
        check("T3d: mepc saved",         dut.mepc,      32'h8000_0050);
        check_bit("T3e: mip[7]=1",       dut.mip[7],    1'b1);

        // ========================================================
        // T4: ecall Exception  (fresh reset)
        // ========================================================
        $display("--- T4: ecall Exception ---");
        rst = 1; @(posedge clk); rst = 0;
        @(posedge clk); @(posedge clk);

        csr_waddr = 12'h300; csr_wdata = 32'h0000_0008; csr_we = 1;
        @(posedge clk); csr_we = 0;
        @(posedge clk);
        $display("  pre:  mstatus=0x%08h", dut.mstatus);
        check_bit("T4_preA: MIE=1", dut.mstatus[3], 1'b1);
        check_bit("T4_preB: MPIE=0", dut.mstatus[7], 1'b0);

        exception_valid = 1;
        exception_cause = 32'd11;
        exception_pc    = 32'h8000_0200;
        @(posedge clk);
        exception_valid = 0;
        @(posedge clk);
        $display("  post: mstatus=0x%08h", dut.mstatus);
        check("T4a: mcause=11",     dut.mcause,   32'd11);
        check("T4b: mepc saved",    dut.mepc,      32'h8000_0200);
        check_bit("T4c: MIE=0",     dut.mstatus[3], 1'b0);
        check_bit("T4d: MPIE=1",    dut.mstatus[7], 1'b1);

        // ========================================================
        // T5: mret
        // ========================================================
        $display("--- T5: mret ---");
        $display("  pre:  mstatus=0x%08h", dut.mstatus);
        mret_valid = 1;
        @(posedge clk); mret_valid = 0;
        @(posedge clk);
        $display("  post: mstatus=0x%08h", dut.mstatus);
        check_bit("T5a: MIE=1", dut.mstatus[3], 1'b1);

        // ========================================================
        // T6: CSR write ignored during exception
        // ========================================================
        $display("--- T6: csr_we suppressed ---");

        rst = 1; @(posedge clk); rst = 0;
        @(posedge clk); @(posedge clk);

        csr_waddr = 12'h300; csr_wdata = 32'h0000_1888; csr_we = 1;
        @(posedge clk); csr_we = 0;
        @(posedge clk);

        exception_valid = 1;
        exception_cause = 32'd3;
        exception_pc    = 32'hDEAD_0000;
        csr_waddr = 12'h300; csr_wdata = 32'hFFFF_FFFF; csr_we = 1;
        @(posedge clk);
        exception_valid = 0; csr_we = 0;
        @(posedge clk);
        check_bit("T6: mstatus NOT 0xFFFFFFFF", (dut.mstatus != 32'hFFFF_FFFF), 1'b1);

        // ========================================================
        // T7: RAW forwarding (via csr_rdata port)
        // ========================================================
        $display("--- T7: RAW forwarding ---");

        rst = 1; @(posedge clk); rst = 0;
        @(posedge clk); @(posedge clk);

        csr_waddr = 12'h341; csr_wdata = 32'hCAFE_BABE; csr_we = 1;
        csr_raddr = 12'h341;
        @(posedge clk); csr_we = 0;
        check("T7a: RAW forward", csr_rdata, 32'hCAFE_BABE);

        @(posedge clk); @(posedge clk);

        csr_waddr = 12'h341; csr_wdata = 32'hDEAD_BEEF; csr_we = 1;
        csr_raddr = 12'h300;
        @(posedge clk); csr_we = 0;
        check("T7b: no forward", csr_rdata, 32'd0);

        // ========================================================
        $display("==============================================");
        $display(" Results: %0d PASS, %0d FAIL out of %0d",
                 pass, fail, pass+fail);
        $display("==============================================");
        if (fail > 0) $display("*** SOME TESTS FAILED ***");
        else          $display("*** ALL TESTS PASSED ***");
        $finish;
    end

endmodule
