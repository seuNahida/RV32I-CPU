`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/04/09 20:27:42
// Design Name: 
// Module Name: word_ex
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


module word_ex #(
    parameter DATAWIDTH = 32
)(
    input logic[2:0] funct,
    input logic [DATAWIDTH - 1 : 0] out_temp,
    input logic [1:0] offset,
    output logic [DATAWIDTH - 1 : 0] out
);
    logic [7:0]  byte_sel;
    logic [15:0] half_sel;

    always_comb begin
        case(offset)
            2'b00: byte_sel = out_temp[7:0];
            2'b01: byte_sel = out_temp[15:8];
            2'b10: byte_sel = out_temp[23:16];
            2'b11: byte_sel = out_temp[31:24];
        endcase

        case(offset[1])
            1'b0: half_sel = out_temp[15:0];
            1'b1: half_sel = out_temp[31:16];
        endcase

        case(funct)
            3'b000: out = {{24{byte_sel[7]}}, byte_sel};
            3'b001: out = {{16{half_sel[15]}}, half_sel};
            3'b010: out = out_temp;
            3'b100: out = {24'b0, byte_sel};
            3'b101: out = {16'b0, half_sel};
            default: out = out_temp;
        endcase
    end

endmodule
