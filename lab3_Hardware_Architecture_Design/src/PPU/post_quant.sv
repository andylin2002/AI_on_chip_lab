`include "define.svh"

module post_quant(
    input  logic clk,
    input  logic rst,
    input  logic signed [`DATA_BITS-1:0] data_in,
    input  logic [5:0] scaling_factor,
    output logic [7:0] quant_result
);

logic signed [31:0] offset_result;

always_comb begin
    offset_result = (data_in >>> scaling_factor);
    //$display("offset_result = %0x", offset_result);
    if (offset_result < 0 && data_in < 0) begin
        quant_result = 8'sd0;
    end
    else if (offset_result < 0 && data_in > 0) begin
        quant_result = 8'sd255;
    end
    else if (offset_result > 32'sd128) begin
        quant_result = 8'sd255;
    end
    else
        quant_result = offset_result[7:0] ^ 8'd128;
end


endmodule