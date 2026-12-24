`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/04/07 20:31:38
// Design Name: 
// Module Name: single_cpu
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module myCPU #(
    parameter DATAWIDTH = 32
)(
    input  logic         cpu_rst,
    input  logic         cpu_clk,

    output logic [31:0]  irom_addr,
    input  logic [31:0]  irom_data,
    
    output logic [31:0]  perip_addr,
    output logic         perip_wen,
	output logic [ 1:0]  perip_mask,
    output logic [31:0]  perip_wdata,
    input  logic [31:0]  perip_rdata,

    input logic timer_IT
    );

    logic flush;
    logic load_use_stall;
    logic global_stall;
    assign global_stall = 1'b0; // AEU not instantiated, default to no stall
    (* MAX_FANOUT = "16" *)logic flush_use;
    (* MAX_FANOUT = "16" *)logic load_use_stall_use;
    assign flush_use = flush;
    assign load_use_stall_use = load_use_stall;

    // ===== Branch Prediction Signals =====
    logic bht_predict_taken;       // BHT raw prediction (IF2)
    logic id_predict_taken;        // prediction valid for branch in ID
    logic id_predict_redirect;     // ID stage redirect PC
    logic [31:0] id_predict_target; // predicted branch target (PC+imm)
    logic id_ex_predict_taken;     // propagated to EX1
    logic ex1_ex2_predict_taken;   // propagated to EX2
    logic mispredict;              // EX2: actual != predicted
    logic bht_update_en;           // EX2: update BHT

    logic [DATAWIDTH-1:0] if_id_pc, if_id_instr;

    logic [31:0] if1_if2_pc;

    logic [DATAWIDTH-1:0] id_ex_pc;
    logic [DATAWIDTH-1:0] id_ex_r1data, id_ex_r2data, id_ex_imm;
    logic [4:0] id_ex_rd;
    logic [6:0] id_ex_opcode;
    logic [2:0] id_ex_funct3, id_ex_Branch;
    logic [3:0] id_ex_aluCtrl;
    logic [1:0] id_ex_RegWriteSrc;
    logic id_ex_RegWrite, id_ex_MemWrite, id_ex_ALUSrc, id_ex_Jump;
    logic [4:0] id_ex_r1addr, id_ex_r2addr;

    logic [DATAWIDTH-1:0] ex_mem_pc;
    logic [DATAWIDTH-1:0] ex_mem_alu_result, ex_mem_r2data, ex_mem_imm;
    logic [4:0] ex_mem_rd;
    logic [2:0] ex_mem_funct3;
    logic [1:0] ex_mem_RegWriteSrc;
    logic ex_mem_RegWrite, ex_mem_MemWrite;

    logic [DATAWIDTH-1:0] mem_wb_pc;
    logic [DATAWIDTH-1:0] mem_wb_alu_result, mem_wb_imm;
    logic [4:0] mem_wb_rd;
    logic [1:0] mem_wb_RegWriteSrc;
    logic mem_wb_RegWrite;
    logic [DATAWIDTH-1:0] torf_result;
    logic [2:0] mem_wb_funct3;
    logic [1:0] mem_wb_offset;

    logic [DATAWIDTH-1:0] wb_dmdata;
    logic [DATAWIDTH-1:0] wb_alu_result, wb_imm, wb_pc;
    logic [4:0] wb_rd;
    logic [1:0] wb_RegWriteSrc;
    logic wb_RegWrite;

    logic flush_delay, flush_pre;
    logic predict_flush_delay; // 2nd cycle flush for branch prediction redirect
    always_ff @( posedge cpu_clk ) begin
        if(cpu_rst) begin
            flush_delay <= 1'b0;
            predict_flush_delay <= 1'b0;
        end else begin
            flush_delay <= flush_pre;
            predict_flush_delay <= id_predict_redirect;
        end
    end
    assign flush = flush_pre || flush_delay;


    logic [31:0] pc_out, next_pc;//IF1
    pc pc_inst(
        .npc(next_pc), 
        .pc_out(pc_out), 
        .clk(cpu_clk), 
        .rst(cpu_rst), 
        .ena(flush | id_predict_redirect | (!load_use_stall && !global_stall))
        );
    assign irom_addr = pc_out;
    always_ff @( posedge cpu_clk ) begin
        if(cpu_rst) begin
            if1_if2_pc <= 32'h80000000;
        end else if(!load_use_stall) begin
            if1_if2_pc <= pc_out;
        end  
    end

    // ===== BHT Instance (read in IF2, update in EX2) =====
    BHT bht_inst(
        .clk(cpu_clk),
        .rst(cpu_rst),
        .rd_pc(if1_if2_pc),
        .predict_taken(bht_predict_taken),
        .update_en(bht_update_en),
        .update_pc(ex1_ex2_pc),
        .actual_taken(branch_flag)
    );

    logic [31:0] temp_instr;//IF2
    logic use_temp;
    logic if_id_bht_predict; // BHT prediction latched from IF2 to ID
    always_ff @( posedge cpu_clk ) begin
        if(cpu_rst) begin 
            if_id_pc <= 32'h80000000;
            if_id_instr <= 32'h00000013;
            use_temp <= 1'b0;
            temp_instr <= 32'h00000013;
            if_id_bht_predict <= 1'b0;
        end else if (flush || id_predict_redirect) begin
            if_id_pc <= 32'h80000000;
            if_id_instr <= 32'h00000013;
            use_temp <= 1'b0;
            temp_instr <= 32'h00000013;
            if_id_bht_predict <= 1'b0;
        end
        else if(!load_use_stall && !use_temp && !global_stall) begin
            if_id_pc <= if1_if2_pc;
            if_id_instr <= irom_data;
            if_id_bht_predict <= bht_predict_taken;
        end else if((load_use_stall || global_stall) && !use_temp) begin
            temp_instr <= irom_data;
            use_temp <= 1'b1;
        end else if(!load_use_stall && use_temp && !global_stall) begin
            if_id_instr <= temp_instr;
            use_temp <= 1'b0;
            if_id_pc <= if1_if2_pc;
            // keep if_id_bht_predict from when it was first latched
        end
    end

    logic [2:0] Branch;//ID
    logic MemWrite, ALUSrc, Regwrite, Jump;
    logic [1:0] RegWriteSrc;
    logic [2:0] ALUOP;
    logic [DATAWIDTH-1:0] r1data, r2data;
    logic [DATAWIDTH-1:0] imm;
    logic [3:0] alucontrolflag;
    logic id_is_branch; // ID stage: is this a B-type or JAL?
    control col(.opcode(if_id_instr[6:0]), 
                .branch_type(if_id_instr[14:12]), 
                .Branch(Branch), 
                .RegWriteSrc(RegWriteSrc), 
                .MemWrite(MemWrite), 
                .ALUOP(ALUOP), 
                .ALUSrc(ALUSrc), 
                .RegWrite(Regwrite),
                .Jump(Jump));
    imm_gen immgen(
        .instr(if_id_instr[31:0]),
        .imm(imm));
    ALU_controller alucontrol(
        .funct({if_id_instr[30],if_id_instr[14:12]}), 
        .ALUOP(ALUOP), 
        .ALUControl(alucontrolflag));
    reg_file reg_file_inst(
        .clk(cpu_clk), 
        .rst(cpu_rst), 
        .wr_reg_en(wb_RegWrite), 
        .wr_reg_addr(wb_rd),//test 
        .wr_wdata(torf_result), 
        .rs_reg1_addr(if_id_instr[19:15]), 
        .rs_reg2_addr(if_id_instr[24:20]), 
        .rs_reg1_rdata(r1data), 
        .rs_reg2_rdata(r2data));

    // ===== Branch Prediction in ID stage =====
    // B-type: opcode=1100011
    assign id_is_branch = (if_id_instr[6:0] == 7'b1100011);
    assign id_predict_target = if_id_pc + imm;
    // Use LATCHED BHT prediction (if_id_bht_predict), not raw bht_predict_taken
    assign id_predict_taken = if_id_bht_predict & id_is_branch;
    assign id_predict_redirect = id_predict_taken & !load_use_stall & !flush & !global_stall & !predict_flush_delay;

    always_comb begin
        if (predict_flush_delay)
            load_use_stall = 1'b0; // don't stall for a squashed wrong-path instruction
        else if(id_ex_RegWriteSrc==2'b01 && (id_ex_rd != 5'b0) && ((id_ex_rd == if_id_instr[19:15]) || (id_ex_rd == if_id_instr[24:20])))
            load_use_stall = 1'b1;
        else if(id_ex_RegWrite && (id_ex_RegWriteSrc != 2'b01) && (id_ex_rd != 5'b0) && ((id_ex_rd == if_id_instr[19:15]) || (id_ex_rd == if_id_instr[24:20])))
            load_use_stall = 1'b1;
        else if (ex1_ex2_RegWriteSrc == 2'b01 && ex1_ex2_rd != 5'b0 && (ex1_ex2_rd == if_id_instr[19:15] || ex1_ex2_rd == if_id_instr[24:20]))
            load_use_stall = 1'b1;
        else if (ex_mem_RegWriteSrc == 2'b01 && ex_mem_rd != 5'b0 && (ex_mem_rd == if_id_instr[19:15] || ex_mem_rd == if_id_instr[24:20]))
            load_use_stall = 1'b1;
        else load_use_stall = 1'b0;
    end

    always_ff @( posedge cpu_clk ) begin
            if(cpu_rst) begin
                id_ex_RegWrite <= 1'b0;
                id_ex_MemWrite <= 1'b0;
                id_ex_Branch <= 3'b011;
                id_ex_Jump <= 1'b0;
                id_ex_predict_taken <= 1'b0;
                id_ex_RegWriteSrc <= 2'b00;
                id_ex_rd <= 5'b0;
            end else if(flush_use || load_use_stall_use || predict_flush_delay) begin
                    id_ex_RegWrite <= 1'b0;
                    id_ex_MemWrite <= 1'b0;
                    id_ex_Branch <= 3'b011;
                    id_ex_Jump <= 1'b0;
                    id_ex_RegWriteSrc <= 2'b00; 
                    id_ex_rd <= 5'b0;
                    id_ex_predict_taken <= 1'b0;
                end else if(!global_stall) begin 
                    id_ex_r1addr <= if_id_instr[19:15];
                    id_ex_r2addr <= if_id_instr[24:20];
                    id_ex_pc <= if_id_pc;
                    id_ex_r1data <= r1data;
                    id_ex_r2data <= r2data;
                    id_ex_rd <= if_id_instr[11:7];
                    id_ex_RegWrite <= Regwrite;
                    id_ex_MemWrite <= MemWrite;
                    id_ex_Jump <= Jump;
                    id_ex_imm <= imm;
                    id_ex_funct3 <= if_id_instr[14:12];
                    id_ex_Branch <= Branch;
                    id_ex_ALUSrc <= ALUSrc;
                    id_ex_aluCtrl <= alucontrolflag;
                    id_ex_RegWriteSrc <= RegWriteSrc;
                    id_ex_opcode <= if_id_instr[6:0];
                    id_ex_predict_taken <= id_predict_taken;
                end
        end

    logic ex1_ex2_RegWrite, ex1_ex2_MemWrite;
    logic [2:0] ex1_ex2_Branch;
    logic ex1_ex2_Jump;
    logic [1:0] ex1_ex2_RegWriteSrc; 
    logic [4:0] ex1_ex2_rd;
    logic [DATAWIDTH-1:0] ex1_ex2_alur1;
    logic [DATAWIDTH-1:0] ex1_ex2_aluinputb;
    logic [3:0] ex1_ex2_aluCtrl;
    logic [DATAWIDTH-1:0] ex1_ex2_pc;
    logic [DATAWIDTH-1:0] ex1_ex2_imm;
    logic [2:0] ex1_ex2_funct3;
    logic [DATAWIDTH-1:0] ex1_ex2_r2data;

    logic [DATAWIDTH-1:0] aluinputb;//EX
    logic [DATAWIDTH-1:0] alur1;
    (* MAX_FANOUT = "16" *) logic [1:0] r1_fg;
    (* MAX_FANOUT = "16" *) logic [1:0] r2_fg;
    logic [DATAWIDTH-1:0] bypass1, bypass2;
    forwardingUnit forward(
        .id_ex_r1addr(id_ex_r1addr),
        .id_ex_r2addr(id_ex_r2addr),
        .ex_mem_RegWrite(ex_mem_RegWrite),
        .ex_mem_rd(ex_mem_rd),
        .mem_wb_RegWrite(mem_wb_RegWrite),
        .mem_wb_rd(mem_wb_rd),
        .wb_RegWrite(wb_RegWrite), .wb_rd(wb_rd),
        .r1_forward_flag(r1_fg),
        .r2_forward_flag(r2_fg)
    );
    always_comb begin
        case(r1_fg)
            2'b10: bypass1 = ex_mem_csrFlag ? ex_mem_toRF :
                            (ex_mem_RegWriteSrc == 2'b10) ? (ex_mem_pc + 4) : (ex_mem_alu_result);
            2'b01: bypass1 = mem_wb_csrFlag ? mem_wb_toRF :
                            (mem_wb_RegWriteSrc == 2'b10) ? (mem_wb_pc + 4) : (mem_wb_alu_result);
            2'b11: bypass1 = torf_result;
            default: bypass1 = id_ex_r1data;
        endcase 
    end
    always_comb begin
        case(r2_fg)
            2'b10: bypass2 = ex_mem_csrFlag ? ex_mem_toRF :
                            (ex_mem_RegWriteSrc == 2'b10) ? (ex_mem_pc + 4) : (ex_mem_alu_result);
            2'b01: bypass2 = mem_wb_csrFlag ? mem_wb_toRF :
                            (mem_wb_RegWriteSrc == 2'b10) ? (mem_wb_pc + 4) : (mem_wb_alu_result);
            2'b11: bypass2 = torf_result;
            default: bypass2 = id_ex_r2data;
        endcase 
    end
    mux mux1(
        .A(bypass2), 
        .B(id_ex_imm), 
        .control(id_ex_ALUSrc), 
        .Result(aluinputb));
    mux mux2(
        .A(bypass1), .B(id_ex_pc), 
        .control(id_ex_opcode==7'h17), .Result(alur1));
    always_ff @( posedge cpu_clk ) begin
        if(cpu_rst || flush_use) begin
            ex1_ex2_RegWrite <= 1'b0;
            ex1_ex2_MemWrite <= 1'b0;
            ex1_ex2_Branch <= 3'b011;
            ex1_ex2_Jump <= 1'b0;
            ex1_ex2_RegWriteSrc <= 2'b00; 
            ex1_ex2_rd <= 5'b0;
            ex1_ex2_predict_taken <= 1'b0;
        end else if(!global_stall) begin
            ex1_ex2_alur1 <= alur1;
            ex1_ex2_aluinputb <= aluinputb;
            ex1_ex2_aluCtrl <= id_ex_aluCtrl;
            ex1_ex2_Branch <= id_ex_Branch;
            ex1_ex2_pc <= id_ex_pc;
            ex1_ex2_imm <= id_ex_imm;
            ex1_ex2_Jump <= id_ex_Jump;
            ex1_ex2_funct3 <= id_ex_funct3;
            ex1_ex2_MemWrite <= id_ex_MemWrite;
            ex1_ex2_r2data <= bypass2;
            ex1_ex2_rd <= id_ex_rd;
            ex1_ex2_RegWrite <= id_ex_RegWrite;
            ex1_ex2_RegWriteSrc <= id_ex_RegWriteSrc;
            ex1_ex2_predict_taken <= id_ex_predict_taken;
        end
    end

    logic [DATAWIDTH-1:0] aluresult;
    logic N, V, Z, C;
    logic branch_flag;
    ALU ALU(.a(ex1_ex2_alur1), .b(ex1_ex2_aluinputb), 
        .Control(ex1_ex2_aluCtrl), .result(aluresult), .N(N), .V(V), .Z(Z), .C(C));
    branch_control bc(
        .branch(ex1_ex2_Branch), 
        .A(ex1_ex2_alur1), .B(ex1_ex2_aluinputb), 
        .branch_flag(branch_flag));

    // ===== Branch Prediction Verification (EX2) =====
    // Misprediction: predicted taken but not taken, OR not predicted but actually taken
    assign mispredict = (ex1_ex2_predict_taken & ~branch_flag) | (~ex1_ex2_predict_taken & branch_flag);
    // Update BHT for all B-type branches (Branch != 3'b011 means it's a branch instr)
    assign bht_update_en = (ex1_ex2_Branch != 3'b011) & (ex1_ex2_Branch != 3'b010); // exclude JAL (010) and NOP (011)

    logic [DATAWIDTH-1:0] npc1, npc2, npc3;
    // npc1: sequential (PC+4) — also used for "predicted taken but actually not taken" recovery
    adder adder1(.A(pc_out), .B(4), .Result(npc1));
    adder adder2(.A(ex1_ex2_pc), .B(ex1_ex2_imm), .Result(npc2));
    assign npc3 = {aluresult[DATAWIDTH-1:1], 1'b0};

    // Recovery PC for mispredictions:
    // - Predicted taken, actually not taken → recover to ex1_ex2_pc + 4
    // - Predicted not taken, actually taken → recover to branch target (npc2)
    logic [DATAWIDTH-1:0] npc_recover;
    assign npc_recover = ex1_ex2_predict_taken ? (ex1_ex2_pc + 4) : npc2;

    pc_control pc_c(
        .npc_b(npc_recover), .npc_n(id_predict_redirect ? id_predict_target : npc1), .npc_j(npc3), 
        .pcflag({mispredict, ex1_ex2_Jump}), .npc(next_pc),
        .csr_flush(wb_csrflush || timer_trap), .csr_pc(timer_trap ? mtvec : (wb_is_mret ? mepc : mtvec)));
    // flush_pre: mispredict replaces the old branch_flag for B-type flush
    assign flush_pre = mispredict || ex1_ex2_Jump || wb_csrflush || timer_trap;
    always_ff @( posedge cpu_clk ) begin
        if(cpu_rst || wb_csrflush || timer_trap || global_stall) begin
            ex_mem_RegWrite <= 1'b0;
            ex_mem_MemWrite <= 1'b0;
        end else begin
            ex_mem_alu_result <= aluresult;
            ex_mem_funct3 <= ex1_ex2_funct3;
            ex_mem_MemWrite <= ex1_ex2_MemWrite;
            ex_mem_pc <= ex1_ex2_pc;
            ex_mem_r2data <= ex1_ex2_r2data;
            ex_mem_rd <= ex1_ex2_rd;
            ex_mem_RegWrite <= ex1_ex2_RegWrite;
            ex_mem_RegWriteSrc <= ex1_ex2_RegWriteSrc;
            ex_mem_imm <= ex1_ex2_imm;
        end
    end

    logic [1:0] we;//MEM
    logic [DATAWIDTH-1:0] din;
    logic is_load_instr;
    store_ex storeEx(
        .funct(ex_mem_funct3), 
        .out_temp(ex_mem_r2data), 
        .out(din), 
        .we(we));
    assign perip_wen = ex_mem_MemWrite & ~timer_trap & ~wb_csrflush; // Bug3 fix: gate store during flush
    //logic is_mem_op_in_ex_mem;
    //logic [31:0] valid_peripaddr;
    //assign is_mem_op_in_ex_mem = ex_mem_MemWrite || (ex_mem_RegWriteSrc == 2'b01);
    assign perip_addr = /*is_mem_op_in_ex_mem ? */ex_mem_alu_result /*: mem_wb_alu_result*/;
    assign perip_wdata = din;
    assign perip_mask = we;
    always_ff @( posedge cpu_clk ) begin
        if(cpu_rst || wb_csrflush || timer_trap) begin
            mem_wb_RegWrite <= 1'b0;
        end else  begin
            mem_wb_alu_result <= ex_mem_alu_result;
            mem_wb_imm <= ex_mem_imm;
            mem_wb_pc <= ex_mem_pc;
            mem_wb_rd <= ex_mem_rd;
            mem_wb_RegWrite <= ex_mem_RegWrite;
            mem_wb_RegWriteSrc <= ex_mem_RegWriteSrc;
            mem_wb_funct3 <= ex_mem_funct3;
            mem_wb_offset <= perip_addr[1:0];
        end
    end

    logic [DATAWIDTH-1:0] pcval;//WB
    logic [DATAWIDTH-1:0] dmdata;
    word_ex wordEx(
        .funct(mem_wb_funct3), 
        .out_temp(perip_rdata),
        .offset(mem_wb_offset), 
        .out(dmdata));
    
    always_ff @( posedge cpu_clk ) begin//WB_final
        if(cpu_rst || wb_csrflush || timer_trap) begin 
            wb_dmdata <= 32'b0;
            wb_RegWrite <= 1'b0;
        end
        else begin 
            wb_dmdata <= dmdata;
            wb_alu_result <= mem_wb_alu_result;
            wb_imm <= mem_wb_imm;
            wb_rd <= mem_wb_rd;
            wb_RegWriteSrc <= mem_wb_RegWriteSrc;
            wb_RegWrite <= mem_wb_RegWrite;
            wb_pc <= mem_wb_pc;
        end
    end

    assign pcval = wb_pc + 4;
    logic [DATAWIDTH-1:0] torf_result_alu;
    toRF RFback(
        .RegWriteSrc(wb_RegWriteSrc), 
        .npc_n(pcval), 
        .alu_result(wb_alu_result),
        .dm_result(wb_dmdata), 
        .imm(wb_imm), 
        .result(torf_result_alu));




    logic [DATAWIDTH-1:0] mtvec, mepc;

    logic id_ex_csrFlag_, id_ex_csrflush_, id_ex_CSRwe_;
    logic [DATAWIDTH-1:0] id_ex_csrval_old_;
    logic id_ex_csrFlag, id_ex_csrflush, id_ex_CSRwe;
    logic [11:0] id_ex_CSRaddr;
    logic [DATAWIDTH-1:0] id_ex_csrval_old;
    logic [DATAWIDTH-1:0] id_ex_exception_cause;
    logic id_ex_is_mret;
    logic [DATAWIDTH-1:0] id_ex_exception_cause_;
    logic id_ex_is_mret_;
    logic timer_trap;
    //ID
    csr_file cF(
        .clk(cpu_clk),
        .rst(cpu_rst),
        .csr_raddr(if_id_instr[31:20]),
        .csr_waddr(wb_CSRaddr),
        .csr_rdata(id_ex_csrval_old_),
        .csr_wdata(wb_toCSR),
        .csr_we(wb_CSRwe),
        .mtvec_out(mtvec),
        .mepc_out(mepc),
        .exception_valid((wb_csrflush & !wb_is_mret) || timer_trap),
        .exception_pc(wb_pc),
        .exception_cause(timer_trap ? 32'h8000_0007 : wb_exception_cause),
        .mret_valid(wb_csrflush & wb_is_mret),
        .timer_IT(timer_IT),
        .timer_trap(timer_trap)
    );
    CCTL CCTL(
        .instr(if_id_instr),
        .csr_flush(id_ex_csrflush_),
        .csr_flag(id_ex_csrFlag_),
        .csr_we(id_ex_CSRwe_),
        .exception_cause(id_ex_exception_cause_),
        .is_mret(id_ex_is_mret_)
    );
    always_ff @(posedge cpu_clk) begin
        if(cpu_rst || flush_use || load_use_stall_use || predict_flush_delay) begin
            id_ex_csrFlag <= 1'b0;
            id_ex_csrflush <= 1'b0;
            id_ex_CSRwe <= 1'b0;
            id_ex_is_mret <= 1'b0;
        end else if(!global_stall) begin
            id_ex_csrFlag <= id_ex_csrFlag_;
            id_ex_csrflush <= id_ex_csrflush_;
            id_ex_CSRwe <= id_ex_CSRwe_;
            id_ex_csrval_old <= id_ex_csrval_old_;
            id_ex_CSRaddr <= if_id_instr[31:20];
            id_ex_exception_cause <= id_ex_exception_cause_;
            id_ex_is_mret <= id_ex_is_mret_;
        end
    end
    //EX1
    logic [DATAWIDTH-1:0] ex1_ex2_toCSR_next, ex1_ex2_toRF_next;
    logic [DATAWIDTH-1:0] ex1_ex2_toCSR, ex1_ex2_toRF;
    logic ex1_ex2_csrFlag, ex1_ex2_csrflush, ex1_ex2_CSRwe, ex1_ex2_is_mret;
    logic [11:0] ex1_ex2_CSRaddr;
    logic [DATAWIDTH-1:0] ex1_ex2_exception_cause;
    CSR_ALU csr_alu(
        .r1data(id_ex_r1data),
        .csr_val(id_ex_csrval_old),
        .imm_(id_ex_r1addr),
        .funct3(id_ex_funct3),
        .back_CSR(ex1_ex2_toCSR_next),
        .back_RF(ex1_ex2_toRF_next)
    );
    always_ff @(posedge cpu_clk) begin
        if(cpu_rst || flush_use) begin
            ex1_ex2_csrFlag <= 1'b0;
            ex1_ex2_csrflush <= 1'b0;
            ex1_ex2_CSRwe <= 1'b0;
            ex1_ex2_is_mret <= 1'b0;
        end else if(!global_stall) begin
            ex1_ex2_toCSR <= ex1_ex2_toCSR_next;
            ex1_ex2_toRF <= ex1_ex2_toRF_next;
            ex1_ex2_csrFlag <= id_ex_csrFlag;
            ex1_ex2_csrflush <= id_ex_csrflush;
            ex1_ex2_CSRwe <= id_ex_CSRwe;
            ex1_ex2_CSRaddr <= id_ex_CSRaddr;
            ex1_ex2_exception_cause <= id_ex_exception_cause;
            ex1_ex2_is_mret <= id_ex_is_mret;
        end
    end

    logic [DATAWIDTH-1:0] ex_mem_toCSR, ex_mem_toRF;
    logic ex_mem_csrFlag, ex_mem_csrflush, ex_mem_CSRwe, ex_mem_is_mret;
    logic [11:0] ex_mem_CSRaddr;
    logic [DATAWIDTH-1:0] ex_mem_exception_cause;
    always_ff @(posedge cpu_clk ) begin//EX2
        if(cpu_rst || wb_csrflush || timer_trap || global_stall) begin
            ex_mem_csrFlag <= 1'b0;
            ex_mem_csrflush <= 1'b0;
            ex_mem_CSRwe <= 1'b0;
            ex_mem_is_mret <= 1'b0;
        end else begin
            ex_mem_toCSR <= ex1_ex2_toCSR;
            ex_mem_toRF <= ex1_ex2_toRF;
            ex_mem_csrFlag <= ex1_ex2_csrFlag;
            ex_mem_csrflush <= ex1_ex2_csrflush;
            ex_mem_CSRwe <= ex1_ex2_CSRwe;
            ex_mem_CSRaddr <= ex1_ex2_CSRaddr;
            ex_mem_exception_cause <= ex1_ex2_exception_cause;
            ex_mem_is_mret <= ex1_ex2_is_mret;
        end
    end
    //MEM
    logic [DATAWIDTH-1:0] mem_wb_toCSR, mem_wb_toRF;
    logic mem_wb_csrflush, mem_wb_CSRwe, mem_wb_csrFlag;
    logic [11:0] mem_wb_CSRaddr;
    logic [DATAWIDTH-1:0] mem_wb_exception_cause;
    logic mem_wb_is_mret;
    always_ff @(posedge cpu_clk) begin
        if(cpu_rst || wb_csrflush || timer_trap) begin
            mem_wb_csrFlag <= 1'b0;
            mem_wb_csrflush <= 1'b0;
            mem_wb_CSRwe <= 1'b0;
            mem_wb_is_mret <= 1'b0;
        end else begin
            mem_wb_toCSR <= ex_mem_toCSR;
            mem_wb_toRF <= ex_mem_toRF;
            mem_wb_csrFlag <= ex_mem_csrFlag;
            mem_wb_csrflush <= ex_mem_csrflush;
            mem_wb_CSRwe <= ex_mem_CSRwe;
            mem_wb_CSRaddr <= ex_mem_CSRaddr;
            mem_wb_exception_cause <= ex_mem_exception_cause;
            mem_wb_is_mret <= ex_mem_is_mret;
        end
    end
    //WB
    logic [DATAWIDTH-1:0] wb_toCSR;
    logic [DATAWIDTH-1:0] wb_toRF;
    logic wb_csrFlag, wb_csrflush, wb_CSRwe;
    logic [11:0] wb_CSRaddr;
    logic [DATAWIDTH-1:0] wb_exception_cause;
    logic wb_is_mret;
    always_ff @(posedge cpu_clk ) begin
        if(cpu_rst || wb_csrflush || timer_trap) begin 
            wb_toCSR <= 32'b0;
            wb_toRF <= 32'b0;
            wb_csrFlag <= 1'b0;
            wb_csrflush <= 1'b0;
            wb_CSRwe <= 1'b0;
            wb_is_mret <= 1'b0;
        end else begin 
            wb_toCSR <= mem_wb_toCSR;
            wb_toRF <= mem_wb_toRF;
            wb_csrFlag <= mem_wb_csrFlag;
            wb_csrflush <= mem_wb_csrflush;
            wb_CSRwe <= mem_wb_CSRwe;
            wb_CSRaddr <= mem_wb_CSRaddr;
            wb_exception_cause <= mem_wb_exception_cause;
            wb_is_mret <= mem_wb_is_mret;
        end
    end
    //WB_final
    assign torf_result = wb_csrFlag ? wb_toRF : torf_result_alu;

    // ===== Performance Counters (for CPI measurement) =====
    // wb_pc changes when a real instruction commits (not a bubble)
    logic [63:0] perf_cycle_count;
    logic [63:0] perf_instr_count;
    logic wb_valid_commit; // true when WB_final has a real instruction
    // A valid commit: RegWrite=1 OR MemWrite was done OR it's a branch/CSR
    // Simplest accurate metric: wb_pc changed AND wb_pc is not the reset value
    logic [31:0] perf_last_pc;
    assign wb_valid_commit = (wb_pc != perf_last_pc) && (wb_pc != 32'h80000000 || perf_last_pc == 32'hFFFFFFFF);

    always_ff @(posedge cpu_clk) begin
        if (cpu_rst) begin
            perf_cycle_count <= '0;
            perf_instr_count <= '0;
            perf_last_pc <= 32'hFFFFFFFF;
        end else begin
            perf_cycle_count <= perf_cycle_count + 1;
            if (wb_valid_commit) begin
                perf_instr_count <= perf_instr_count + 1;
                perf_last_pc <= wb_pc;
            end
        end
    end

endmodule
