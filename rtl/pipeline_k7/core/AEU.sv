module AEU #(
    parameter DATAWIDTH = 32
)(
    input logic clk,
    input logic rst,

    input logic ex,
    input logic [6:0] opcode,
    input logic [2:0] funct3,
    input logic [6:0] funct7,
    input logic [DATAWIDTH-1:0] r1data,
    input logic [DATAWIDTH-1:0] r2data,

    output logic global_stall,
    output logic [DATAWIDTH-1:0] result,
    output logic done
);
    typedef enum logic [1:0] {IDLE, BUSY} aeu_state;
    logic [1:0] state, next_state;
    logic ip_start, ip_end;
    logic [DATAWIDTH-1:0] ip_result;
    assign result = ip_result;

    always_ff @( posedge clk ) begin
        if(rst) begin
            state <= IDLE;
        end else begin
            state <= next_state;
        end
    end

    always_comb begin
        next_state = state;
        global_stall = 1'b0;
        ip_start = 1'b0;
        done = 1'b0;
        case(state)
            IDLE: begin
                if(ex) begin
                    global_stall = 1'b1;
                    next_state = BUSY;
                    ip_start = 1'b1;
                end
            end
            BUSY: begin
                if(ip_end) begin
                    next_state = IDLE;
                    done = 1'b1;
                    global_stall = 1'b0;
                end else global_stall = 1'b1;
            end
        endcase
    end

    always_comb begin
        addsub_start = 1'b0;
        fpuctl = 8'b00000000;
        if(ip_start) begin
            case(opcode)
                7'b1000011:begin
                    case(funct7)
                        7'b0000000:begin
                            addsub_start = 1'b1;
                            fpuctl = 8'b00000000;
                        end
                        7'b0000001:begin
                            addsub_start = 1'b1;
                            fpuctl = 8'b00000001;
                        end
                    endcase
                end
            endcase
        end
    end

    logic [2:0] m_axis_result_tuser;

    FPU float_adder(
        .aclk(clk),                                        // input wire aclk
        .aresetn(!rst),                                  // input wire aresetn
        .s_axis_a_tvalid(addsub_start),                  // input wire s_axis_a_tvalid
        .s_axis_a_tdata(r1data),                    // input wire [31 : 0] s_axis_a_tdata
        .s_axis_b_tvalid(addsub_start),                  // input wire s_axis_b_tvalid
        .s_axis_b_tdata(r2data),                    // input wire [31 : 0] s_axis_b_tdata
        .s_axis_operation_tvalid(addsub_start),  // input wire s_axis_operation_tvalid
        .s_axis_operation_tdata(fpuctl),    // input wire [7 : 0] s_axis_operation_tdata
        .m_axis_result_tvalid(ip_end),        // output wire m_axis_result_tvalid
        .m_axis_result_tdata(ip_result),          // output wire [31 : 0] m_axis_result_tdata
        .m_axis_result_tuser(m_axis_result_tuser)          // output wire [2 : 0] m_axis_result_tuser
        );

endmodule