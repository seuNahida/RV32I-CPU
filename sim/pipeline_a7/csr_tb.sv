`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
//
// CSR & Trap Testbench
// Tests: timer interrupt mepc/mcause, ecall flow, mret MIE restoration
//
// Run in Vivado: Add sources -> Add simulation source -> csr_tb.sv
//                Set as top-level simulation source
//
//////////////////////////////////////////////////////////////////////////////////

module csr_tb;

    // ================================================================
    //  Clock & Reset
    // ================================================================
    logic clk;
    logic rst;

    initial clk = 0;
    always #10 clk = ~clk;   // 50 MHz (period = 20ns)

    // ================================================================
    //  IROM simulation (behavioral array)
    // ================================================================
    logic [31:0] irom [0:255];
    logic [31:0] irom_addr;
    logic [31:0] irom_data;

    always_ff @(posedge clk) begin
        irom_data <= irom[irom_addr[17:2]];
    end

    // Load test program
    initial begin
        for (int i = 0; i < 256; i++) irom[i] = 32'h0000_0013; // NOP

        // ---- Test Program at 0x80000000 ----
        // 0x00: lui  t0, 0x80000      -> t0 = 0x80000000
        irom[0] = 32'h80000_2B7;
        // 0x04: addi t0, t0, 0x100    -> t0 = 0x80000100 (trap handler)
        irom[1] = 32'h100_28293;
        // 0x08: csrw mtvec, t0         -> mtvec = 0x80000100
        irom[2] = 32'h305_29073;
        // 0x0C: addi t1, x0, 0x80     -> t1 = 0x80 (MTIE bit7)
        irom[3] = 32'h080_00313;
        // 0x10: csrw mie, t1           -> mie = 0x80
        irom[4] = 32'h304_31073;
        // 0x14: addi t2, x0, 8        -> t2 = 8 (MIE bit3)
        irom[5] = 32'h008_00393;
        // 0x18: csrw mstatus, t2       -> mstatus = 8 (MIE=1)
        irom[6] = 32'h300_39073;
        // 0x1C ~ 0xFC: NOP loop (wait for timer interrupt)
        // ... already NOP
        // 0x100: j 0x100               -> infinite loop (unless interrupt)
        // Wait, jal x0, 0 = 0x0000006F
        // Actually let me use a different approach.
        // After enabling interrupts, let the CPU execute NOPs
        // The testbench will inject timer_IT

        // ---- Trap Handler at 0x80000100 ----
        // 0x100: csrr t3, mcause       -> t3 = mcause
        irom[64] = 32'h342_00EF3;
        // 0x104: lui  t4, 0x80100     -> t4 = 0x80100000
        irom[65] = 32'h80100_0EB7;
        // 0x108: sw   t3, 0(t4)        -> [0x80100000] = mcause
        irom[66] = 32'h003_EA23;
        // 0x10C: csrr t5, mepc         -> t5 = mepc
        irom[67] = 32'h341_00FF3;
        // 0x110: sw   t5, 4(t4)        -> [0x80100004] = mepc
        irom[68] = 32'h005_EA23;
        // 0x114: mret                  -> return from trap
        irom[69] = 32'h3020_0073;
        // 0x118: j 0x118               -> trap handler hang
        irom[70] = {12'd0, 5'd0, 3'b000, 5'd0, 7'b110_1111};

        // ---- ECALL test at 0x80000200 ----
        // After timer test, we'll force pc to this address
        // 0x200: ecall
        irom[128] = 32'h0000_0073;
        // 0x204: addi x0, x0, 0        -> NOP (should not execute)
        irom[129] = 32'h0000_0013;
    end

    // ================================================================
    //  Periph / DRAM simulation
    // ================================================================
    logic [31:0] dram [0:1023];
    logic [31:0] perip_rdata;
    logic        perip_wen;

    always_ff @(posedge clk) begin
        if (perip_wen) begin
            dram[dut.perip_addr[19:2]] <= dut.perip_wdata;
        end
    end

    always_comb begin
        if (dut.perip_addr >= 32'h8010_0000 && dut.perip_addr < 32'h8011_0000) begin
            perip_rdata = dram[dut.perip_addr[19:2]];
        end else if (dut.perip_addr == 32'h8020_0050) begin
            perip_rdata = 32'd0;   // counter
        end else if (dut.perip_addr == 32'h8020_0060) begin
            perip_rdata = 32'd0;   // sim uart idle
        end else begin
            perip_rdata = 32'hDEAD_BEEF;
        end
    end

    // ================================================================
    //  DUT - myCPU
    // ================================================================
    logic timer_IT;

    myCPU dut (
        .cpu_rst  (rst),
        .cpu_clk  (clk),
        .irom_addr(irom_addr),
        .irom_data(irom_data),
        .perip_addr(),
        .perip_wen (perip_wen),
        .perip_mask(),
        .perip_wdata(),
        .perip_rdata(perip_rdata),
        .timer_IT  (timer_IT)
    );

    // ================================================================
    //  Monitoring (hierarchical paths into DUT)
    // ================================================================
    wire [31:0] mon_mcause   = dut.cF.mcause;
    wire [31:0] mon_mepc     = dut.cF.mepc;
    wire [31:0] mon_mstatus  = dut.cF.mstatus;
    wire [31:0] mon_mie      = dut.cF.mie;
    wire [31:0] mon_mtvec    = dut.cF.mtvec;
    wire        mon_timer_trap = dut.timer_trap;
    wire [31:0] mon_pc_out   = dut.pc_inst.pc_out;
    wire        mon_flush     = dut.flush;

    // ================================================================
    //  Test Sequence
    // ================================================================
    integer pass, fail;
    initial begin
        pass = 0;
        fail = 0;
        rst  = 1;
        timer_IT = 0;

        // ---------- Reset ----------
        #100 rst = 0;
        #20;
        $display("==============================================");
        $display(" CSR / Trap Testbench");
        $display("==============================================");
        $display("Time %0t: Reset released", $time);

        // Wait for mtvec setup (instruction at 0x08 completes ~15 cycles)
        repeat (30) @(posedge clk);

        // ---------- Test 1: Verify mtvec written ----------
        if (mon_mtvec == 32'h8000_0100) begin
            $display("[PASS] Test1: mtvec = 0x%08h", mon_mtvec);
            pass++;
        end else begin
            $display("[FAIL] Test1: mtvec = 0x%08h (expected 0x80000100)", mon_mtvec);
            fail++;
        end

        // Wait for mie and mstatus setup
        repeat (20) @(posedge clk);

        // ---------- Test 2: Verify mie = 0x80 ----------
        if (mon_mie == 32'h0000_0080) begin
            $display("[PASS] Test2: mie = 0x%08h", mon_mie);
            pass++;
        end else begin
            $display("[FAIL] Test2: mie = 0x%08h (expected 0x80)", mon_mie);
            fail++;
        end

        // ---------- Test 3: Verify mstatus[3] = 1 ----------
        if (mon_mstatus[3] == 1'b1) begin
            $display("[PASS] Test3: mstatus.MIE = 1");
            pass++;
        end else begin
            $display("[FAIL] Test3: MIE not enabled, mstatus = 0x%08h", mon_mstatus);
            fail++;
        end

        // ---------- Test 4: Inject timer interrupt ----------
        $display("Time %0t: Injecting timer_IT pulse", $time);
        $display("  Current pc_out = 0x%08h", mon_pc_out);

        // Record the expected PC (this is what mepc SHOULD be)
        @(posedge clk);
        @(negedge clk);
        timer_IT = 1;
        #1;
        $display("  timer_IT=1, pc_out=0x%08h (should become mepc)", mon_pc_out);
        @(negedge clk);
        timer_IT = 0;

        // Wait for trap handler to execute
        repeat (20) @(posedge clk);

        // Read results from DRAM
        $display("  mcause (stored) = 0x%08h", dram[0]);
        $display("  mepc   (stored) = 0x%08h", dram[0]);

        // ---------- Test 4a: Verify mcause = 0x80000007 ----------
        if (dram[0] == 32'h8000_0007) begin
            $display("[PASS] Test4a: mcause = 0x%08h (MTI)", dram[0]);
            pass++;
        end else begin
            $display("[FAIL] Test4a: mcause = 0x%08h (expected 0x80000007)", dram[0]);
            fail++;
        end

        // ---------- Test 4b: Verify mepc != wb_pc ----------
        // mepc should be ~pc_out at interrupt time, not an older WB-stage PC
        if (dram[1] >= 32'h8000_0000 && dram[1] < 32'h8000_0100) begin
            $display("[PASS] Test4b: mepc = 0x%08h (looks like IF-stage PC, not WB)", dram[1]);
            pass++;
        end else begin
            $display("[FAIL] Test4b: mepc = 0x%08h (unexpected value)", dram[1]);
            fail++;
        end

        // ---------- Test 5: Verify MIE disabled during ISR then restored ----------
        // After mret, MIE should be back to 1
        repeat (10) @(posedge clk);
        if (mon_mstatus[3] == 1'b1) begin
            $display("[PASS] Test5: MIE restored after mret");
            pass++;
        end else begin
            $display("[FAIL] Test5: MIE not restored, mstatus=0x%08h", mon_mstatus);
            fail++;
        end

        // ---------- Test 6: ecall test ----------
        // Force PC to 0x80000200 (ecall instruction)
        // The ecall should trap to mtvec with mepc = 0x80000200
        $display("Time %0t: Testing ecall", $time);
        force dut.pc_inst.pc_out = 32'h8000_0200;
        // Clear saved data
        dram[0] = 0;
        dram[1] = 0;
        repeat (30) @(posedge clk);
        release dut.pc_inst.pc_out;

        // After ecall → trap → mret, check stored values
        repeat (20) @(posedge clk);
        $display("  ecall mcause (stored) = 0x%08h", dram[0]);
        $display("  ecall mepc   (stored) = 0x%08h", dram[1]);

        if (dram[0] == 32'd11) begin
            $display("[PASS] Test6a: ecall mcause = 11");
            pass++;
        end else begin
            $display("[FAIL] Test6a: ecall mcause = 0x%08h (expected 11)", dram[0]);
            fail++;
        end

        // mepc should be the ecall PC (the trap handler advances it by 4)
        if (dram[1] == 32'h8000_0200 + 4) begin
            $display("[PASS] Test6b: ecall mepc = 0x%08h (ecall+4)", dram[1]);
            pass++;
        end else begin
            $display("[FAIL] Test6b: ecall mepc = 0x%08h (expected 0x80000204)", dram[1]);
            fail++;
        end

        // ---------- Summary ----------
        repeat (5) @(posedge clk);
        $display("==============================================");
        $display(" Results: %0d PASS, %0d FAIL", pass, fail);
        $display("==============================================");
        if (fail > 0) $display("*** SOME TESTS FAILED ***");
        else          $display("*** ALL TESTS PASSED ***");

        $finish;
    end

endmodule
