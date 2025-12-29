/* verilator lint_off MULTITOP */
module GIN_Bus #(
    parameter NUMS_SLAVE = `NUMS_PE_COL,        // 8 或 6
    parameter ID_SIZE = `XID_BITS,              // 5 或 3
    parameter DATA_BITS = `DATA_BITS            // 32
) (
    input clk,
    input rst,

   // Master I/O 對GIN_Bus的上游（Source）
    input [ID_SIZE-1:0] tag,                    // tag是跟資料一起傳來的
    input master_valid,                         // Master想傳資料給GIN_Bus
    input [DATA_BITS-1:0] master_data,
    output logic master_ready,                  // GIN_Bus準備好接收Master的資料了

   // Slave I/O 對GIN_Bus的下游（PE）
    input [NUMS_SLAVE-1:0] slave_ready,         // Slave跟GIN_Bus說他準備好可以接收資料
    output logic [NUMS_SLAVE-1:0] slave_valid,  // GIN_Bus準備好要傳資料給Slave了
    output logic [DATA_BITS-1:0] slave_data,

    // Config
    input set_id,
    input [ID_SIZE-1:0] ID_scan_in,
    output logic [ID_SIZE-1:0] ID_scan_out
 );

    // 生成（1條）MulticastController
    logic [NUMS_SLAVE-1:0] valid_internal;

    // 確保該ready的PE都ready，master_ready才拉高
    logic [NUMS_SLAVE-1:0] ready_internal;

    //logic [NUMS_SLAVE-1:0] interest_pe;

    //ID設置
    logic [ID_SIZE-1:0] id_val [0:NUMS_SLAVE];  
    assign id_val[NUMS_SLAVE] = ID_scan_in;

    genvar i;
    generate
        for (i = 0; i < NUMS_SLAVE; i++) begin : GEN_MC
            GIN_MulticastController #(
                .ID_SIZE(ID_SIZE)
            ) mc (
                .clk(clk),
                .rst(rst),
                .set_id(set_id),
                .id_in(id_val[i+1]),
                .id(id_val[i]),
                .tag(tag),
                .valid_in(master_valid),
                .valid_out(valid_internal[i]),
                .ready_in(slave_ready[i]),
                .ready_out(ready_internal[i])
            );


        end
    endgenerate

    assign master_ready = &ready_internal;
    //assign master_ready = 1; // 這個跑得動可以用來debug
    assign slave_valid = valid_internal;
    assign ID_scan_out = id_val[0];


//BGN===================================DEBUG AREA===================================//



//END===================================DEBUG AREA===================================//


endmodule
