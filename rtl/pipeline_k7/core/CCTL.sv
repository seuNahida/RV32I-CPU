`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/04/23 19:54:51
// Design Name: 
// Module Name: CCTL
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


module CCTL #(
    parameter DATAWIDTH = 32
)(
    input logic [DATAWIDTH-1:0] instr,
    output logic [DATAWIDTH-1:0] exception_cause,
    output logic is_mret,
    output logic csr_flag,
    output logic csr_flush,
    output logic csr_we
    );
    always_comb begin
        csr_flag = 1'b0;
        csr_flush = 1'b0;
        csr_we = 1'b0;
        exception_cause = '0; 
        is_mret = 1'b0;
        if(instr[6:0] != 7'b1110011) begin 
            csr_flag = 1'b0;
            csr_flush = 1'b0;
            csr_we = 1'b0;
        end else begin 
            csr_flag = 1'b1;
            case(instr[14:12])
                3'b000: begin
                    case(instr[31:20])
                        12'h000: begin
                            csr_flush = 1'b1;
                            exception_cause = 5'd11;
                        end
                        12'h001: begin
                            csr_flush = 1'b1;
                            exception_cause = 5'd3;
                        end
                        12'h302: begin
                            csr_flush = 1'b1;
                            is_mret = 1'b1;
                        end
                        default: ;
                    endcase
                end
                default: begin
                    csr_flush = 1'b0;
                    csr_we = 1'b1;
                end
            endcase 
        end

    end

endmodule
