/* verilator lint_off MULTITOP */
module GON_Bus #(
    parameter NUMS_MASTER = `NUMS_PE_COL,
    parameter ID_SIZE = `XID_BITS
) (
    input clk,
    input rst,

    input [ID_SIZE - 1:0] tag,
    input [NUMS_MASTER - 1:0] master_valid,
    input [NUMS_MASTER * `DATA_BITS - 1:0] master_data,
    output logic [NUMS_MASTER - 1:0] master_ready,

    output logic slave_valid,
    input slave_ready,
    output logic [`DATA_BITS - 1:0] slave_data,

    // Config
    input set_id,
    input [ID_SIZE - 1:0] ID_scan_in,
    output logic [ID_SIZE - 1 :0] ID_scan_out
);

    logic [NUMS_MASTER-1:0] valid_internal;
    logic [NUMS_MASTER-1:0] ready_internal;

    //ID設置
    logic [ID_SIZE-1:0] id_val [0:NUMS_MASTER];  
    assign id_val[NUMS_MASTER] = ID_scan_in;

    genvar i;
    generate
        for (i = 0; i < NUMS_MASTER; i++) begin : GEN_MC
            GON_MulticastController #(
                .ID_SIZE(ID_SIZE)
            ) mc (
                .clk(clk),
                .rst(rst),
                .set_id(set_id),
                .id_in(id_val[i+1]),
                .id(id_val[i]),
                .tag(tag),
                .valid_in(master_valid[i]),
                .valid_out(valid_internal[i]),
                .ready_in(slave_ready),
                .ready_out(ready_internal[i])
            );
        end
    endgenerate

assign master_ready = ready_internal;
//assign slave_valid = 1; // 這個跑得動可以用來debug
assign slave_valid = |valid_internal;
assign ID_scan_out = id_val[0];

always_comb begin
    slave_data = '0;
    for (int i = 0; i < NUMS_MASTER; i++) begin
        if (valid_internal[i]) begin
            slave_data = master_data[i * `DATA_BITS +: `DATA_BITS];
        end
    end
end


endmodule
