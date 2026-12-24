`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/04/23 16:17:30
// Design Name: 
// Module Name: csr_file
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


module csr_file #(
    parameter DATAWIDTH = 32
)(
    input logic clk,
    input logic rst,

    input logic [11:0] csr_raddr,
    input logic [11:0] csr_waddr,
    input logic [DATAWIDTH-1:0] csr_wdata,
    input logic csr_we,
    output logic [DATAWIDTH-1:0] csr_rdata,

    input logic exception_valid,
    input logic [DATAWIDTH-1:0] exception_pc,
    input logic [DATAWIDTH-1:0] exception_cause,

    input logic mret_valid,

    output logic [DATAWIDTH-1:0] mtvec_out,
    output logic [DATAWIDTH-1:0] mepc_out,

    input logic timer_IT,
    output logic timer_trap

    /*output logic global_int_en,

    input logic software_int_ext,
    input logic external_int_ext*/ 
    );

    reg [DATAWIDTH-1:0] mstatus, mtvec, mscratch, mepc, mcause, mie, mip;
    assign mtvec_out = mtvec;
    assign mepc_out = mepc;

    // Bug1 fix: timer_trap checks latched mip[7] instead of transient timer_IT
    always_comb begin
        timer_trap = mip[7] & mstatus[3] & mie[7];
        if(csr_we && csr_waddr == csr_raddr) csr_rdata = csr_wdata;
        else begin case(csr_raddr)
                12'h300: csr_rdata = mstatus;
                12'h305: csr_rdata = mtvec;
                12'h340: csr_rdata = mscratch;
                12'h341: csr_rdata = mepc;
                12'h342: csr_rdata = mcause;
                12'h304: csr_rdata = mie;
                12'h344: csr_rdata = mip;
                default: csr_rdata = '0;
            endcase
        end
    end

    always_ff @( posedge clk ) begin
        if(rst) begin
            mstatus <= '0;
            mtvec <= '0;
            mscratch <= '0;
            mepc <= '0;
            mcause <= '0;
            mie <= '0;
            mip <= '0;
        end else begin
            // --- mip[7] independent latching (Bug1 fix) ---
            // Priority: exception-taken clears > timer_IT sets > software write
            if (exception_valid && exception_cause == 32'h8000_0007)
                mip[7] <= 1'b0;         // clear when timer exception is taken
            else if (timer_IT)
                mip[7] <= 1'b1;         // latch on timer_IT pulse (sticky)
            else if (csr_we && csr_waddr == 12'h344)
                mip[7] <= csr_wdata[7]; // software can clear/set via CSR write

            // --- other CSR updates ---
            if (exception_valid) begin
                mepc <= exception_pc;
                mcause <= exception_cause;
                mstatus[7] <= mstatus[3];
                mstatus[3] <= 1'b0;
            end else if (mret_valid) begin
                mstatus[3] <= mstatus[7];
            end else if (csr_we) begin
                case(csr_waddr)
                    12'h300: mstatus <= csr_wdata;
                    12'h305: mtvec <= csr_wdata;
                    12'h340: mscratch <= csr_wdata;
                    12'h341: mepc <= csr_wdata;
                    12'h342: mcause <= csr_wdata;
                    12'h304: mie <= csr_wdata;
                    12'h344: begin
                        mip[6:0]  <= csr_wdata[6:0];
                        mip[31:8] <= csr_wdata[31:8];
                        // mip[7] handled above
                    end
                endcase
            end
        end
    end
endmodule
