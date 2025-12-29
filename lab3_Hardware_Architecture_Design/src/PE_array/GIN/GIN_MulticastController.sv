/* verilator lint_off MULTITOP */
module GIN_MulticastController #(
    parameter ID_SIZE = `XID_BITS
    )(
    input clk,
    input rst,

    // config id
    input set_id,
    input [ID_SIZE - 1:0] id_in,
    output logic [ID_SIZE - 1:0] id,

    // tag
    input [ID_SIZE - 1:0] tag,

    input valid_in,
    output logic valid_out,
    input ready_in,
    output logic ready_out
);

    // 儲存 ID 的邏輯
    always_ff @(posedge clk or posedge rst) begin
        if (rst)
            id <= 0;
        else if (set_id)
            id <= id_in;
    end

    always_comb begin : TAG
        if (tag == id) begin
            assign valid_out = valid_in;
            assign ready_out = ready_in;
        end else begin
            assign valid_out = 0;
            assign ready_out = 1;
        end
    end

endmodule
