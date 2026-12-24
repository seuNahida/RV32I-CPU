`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: BHT
// Description: Branch History Table with 2-bit saturating counters.
//              256 entries indexed by PC[9:2].
//              States: 00=Strongly Not Taken, 01=Weakly Not Taken,
//                      10=Weakly Taken,       11=Strongly Taken
//////////////////////////////////////////////////////////////////////////////////

module BHT #(
    parameter INDEX_WIDTH = 8,   // 2^8 = 256 entries
    parameter COUNTER_WIDTH = 2
)(
    input  logic        clk,
    input  logic        rst,

    // Read port (IF2 stage) — combinational read
    input  logic [31:0] rd_pc,
    output logic        predict_taken,

    // Update port (EX2 stage) — synchronous write
    input  logic        update_en,
    input  logic [31:0] update_pc,
    input  logic        actual_taken
);

    localparam NUM_ENTRIES = 1 << INDEX_WIDTH;

    // 2-bit saturating counters
    reg [COUNTER_WIDTH-1:0] bht_table [0:NUM_ENTRIES-1];

    wire [INDEX_WIDTH-1:0] rd_index     = rd_pc[INDEX_WIDTH+1:2];
    wire [INDEX_WIDTH-1:0] update_index = update_pc[INDEX_WIDTH+1:2];

    // Combinational read: predict taken if counter MSB is 1
    assign predict_taken = bht_table[rd_index][COUNTER_WIDTH-1];

    // Synchronous update: 2-bit saturating counter
    integer i;
    always_ff @(posedge clk) begin
        if (rst) begin
            for (i = 0; i < NUM_ENTRIES; i = i + 1)
                bht_table[i] <= 2'b01;  // weakly not taken
        end else if (update_en) begin
            if (actual_taken) begin
                // Increment (saturate at 2'b11)
                if (bht_table[update_index] != 2'b11)
                    bht_table[update_index] <= bht_table[update_index] + 1;
            end else begin
                // Decrement (saturate at 2'b00)
                if (bht_table[update_index] != 2'b00)
                    bht_table[update_index] <= bht_table[update_index] - 1;
            end
        end
    end

endmodule
