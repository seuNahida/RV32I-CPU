`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/04/23 20:38:07
// Design Name: 
// Module Name: CSR_ALU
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


module CSR_ALU #(
    parameter DATAWIDTH = 32
)(
    input logic [DATAWIDTH-1:0] r1data,
    input logic [DATAWIDTH-1:0] csr_val,
    input logic [4:0] imm_,
    input logic [2:0] funct3,
    output logic [DATAWIDTH-1:0] back_RF,
    output logic [DATAWIDTH-1:0] back_CSR
);
    logic [DATAWIDTH-1:0] imm;
    assign imm = {27'b0, imm_};
    always_comb begin
        case(funct3)
            3'b000: begin
                back_RF = '0;
                back_CSR = '0;
            end
            3'b001: begin
                back_RF = csr_val;
                back_CSR = r1data;
            end
            3'b010: begin
                back_RF = csr_val;
                back_CSR = csr_val | r1data;
            end
            3'b011: begin
                back_RF = csr_val;
                back_CSR = (~r1data) & csr_val;
            end
            3'b101: begin
                back_RF = csr_val;
                back_CSR = imm;
            end
            3'b110: begin
                back_RF = csr_val;
                back_CSR = imm | csr_val;
            end
            3'b111: begin
                back_RF = csr_val;
                back_CSR = (~imm) & csr_val;
            end
            default: begin
                back_RF = '0;
                back_CSR = csr_val;
            end
        endcase
    end
endmodule
