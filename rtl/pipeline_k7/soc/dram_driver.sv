`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 04/22/2025 11:42:01 AM
// Design Name: 
// Module Name: dram_driver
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


module dram_driver(
    input  logic         clk				,

    input  logic [17:0]  perip_addr			,
    input  logic [31:0]  perip_wdata		,
	input  logic [1:0]	 perip_mask			,
    input  logic         dram_wen           ,
    output logic [31:0]  perip_rdata		
);
    logic [15:0] dram_addr;
    logic [ 1:0] offset;
    logic [31:0] dram_data, dram_rdata_raw, dout;

    logic [3:0] mask;

    assign dram_addr = perip_addr[17:2];
    assign offset = perip_addr[1:0];
    //assign perip_rdata = dout;

    assign perip_rdata = dram_rdata_raw;

    /*DRAM Mem_DRAM (
        .clk        (clk),
        .a          (dram_addr),
        .spo        (dram_rdata_raw),
        .we         (dram_wen),
        .d          (dram_data)
    );*/

    DRAM Mem_DRAM (
        .clka(clk),
        .wea(mask),
        .addra(dram_addr),
        .dina(dram_data),
        .douta(dram_rdata_raw)
    );

    // dram_rdata_raw process, lh lb
    /*always_comb begin
        dout = 0;
        case (perip_mask)
            2'b00: // lb/lbu
                case (offset)
                    2'b00:  dout = {24'b0, dram_rdata_raw[7:0]};
                    2'b01:  dout = {24'b0, dram_rdata_raw[15:8]};
                    2'b10:  dout = {24'b0, dram_rdata_raw[23:16]};
                    2'b11:  dout = {24'b0, dram_rdata_raw[31:24]};
                endcase
            2'b01: // lh/lhu
                case (offset[1])
                    1'b0:  dout = {24'b0, dram_rdata_raw[15:0]};
                    1'b1:  dout = {24'b0, dram_rdata_raw[31:16]};
                endcase
            2'b10: dout = dram_rdata_raw;
            default: dout = 0;
        endcase
    end*/

    // dram_data_raw process, sh, sb
    always_comb begin
        mask = 4'b0000;
        case (perip_mask)
            2'b10: begin 
                dram_data = perip_wdata;  // sw
                if(dram_wen) mask = 4'b1111;
            end
            2'b01: begin           // sh
                case (offset[1])
                    1'b0: begin 
                        dram_data = {2{perip_wdata[15:0]}};
                        if(dram_wen) mask = 4'b0011;
                    end
                    1'b1: begin
                        dram_data = {2{perip_wdata[15:0]}};
                        if(dram_wen) mask = 4'b1100;
                    end
                endcase
            end
            2'b00: begin           // sb
                case (offset)
                    2'b00: begin
                        dram_data = {4{perip_wdata[7:0]}};
                        if(dram_wen) mask = 4'b0001;
                    end
                    2'b01: begin 
                        dram_data = {4{perip_wdata[7:0]}};
                        if(dram_wen) mask = 4'b0010;
                    end
                    2'b10: begin
                        dram_data = {4{perip_wdata[7:0]}};
                        if(dram_wen) mask = 4'b0100;
                    end
                    2'b11: begin
                        dram_data = {4{perip_wdata[7:0]}};
                        if(dram_wen) mask = 4'b1000;
                    end
                endcase
            end
            default: begin 
                dram_data = perip_wdata;
                mask = 4'b0000;
            end
        endcase
    end
endmodule
