/* verilator lint_off MULTITOP */
`include "src/PE_array/GIN/GIN_Bus.sv"
`include "src/PE_array/GIN/GIN_MulticastController.sv"

module GIN #(
    parameter string NAME = "GIN",
    parameter NUMS_PE_ROW = 6,        // 6
    parameter NUMS_PE_COL = 8,        // 8
    parameter XID_BITS    = 5,        // 5
    parameter YID_BITS    = 3,        // 3
    parameter DATA_BITS   = 32        // 32
) (
    input clk,
    input rst,

    // Slave SRAM <-> GIN
    input GIN_valid,
    output logic GIN_ready,
    input [DATA_BITS - 1:0] GIN_data,

    /* Controller <-> GIN */
    input [XID_BITS - 1:0] tag_X,
    input [YID_BITS - 1:0] tag_Y,

    /* config */
    input set_XID,
    input [XID_BITS - 1:0] XID_scan_in,
    input set_YID,
    input [YID_BITS - 1:0] YID_scan_in,

    // Master GIN <-> PE
    input [NUMS_PE_ROW * NUMS_PE_COL - 1:0] PE_ready,
    output logic [NUMS_PE_ROW * NUMS_PE_COL - 1:0] PE_valid, // 如果比較tag是對的，就會拉高
    output logic [DATA_BITS - 1:0] PE_data
);

logic [NUMS_PE_ROW-1:0] bus_valid;
logic [NUMS_PE_ROW-1:0] bus_ready;

//BGN===================================GENERATE Y-BUS===================================//

logic [YID_BITS-1:0] yid_out;

GIN_Bus #(
  .NUMS_SLAVE(NUMS_PE_ROW),
  .ID_SIZE(YID_BITS),
  .DATA_BITS(DATA_BITS)
) gin_bus_y (
  .clk(clk),
  .rst(rst),

  .tag(tag_Y),
  .master_valid(GIN_valid),
  .master_data(),
  .master_ready(GIN_ready),                                              // output

  .slave_ready(bus_ready), // 從x_bus來
  .slave_valid(bus_valid),                                               // output
  .slave_data(),                                        // output

  .set_id(set_YID),
  .ID_scan_in(YID_scan_in),
  .ID_scan_out(yid_out)                                      // output
);


//END===================================GENERATE Y-BUS===================================//


//BGN===================================GENERATE X_BUS===================================//

logic [XID_BITS-1:0] xid_out [0:NUMS_PE_ROW]; //一條一個看output
assign xid_out[NUMS_PE_ROW] = XID_scan_in; // 最後一條GIN_BUS吃XID_scan_in

genvar i;
generate
  for (i = 0; i < NUMS_PE_ROW; i = i + 1) begin : GIN_BUS_ROW

    logic [NUMS_PE_COL-1:0] slave_valid_bus_x;

    GIN_Bus #(
      .NUMS_SLAVE(NUMS_PE_COL),
      .ID_SIZE(XID_BITS),
      .DATA_BITS(DATA_BITS)
    ) gin_bus_x (
      .clk(clk),
      .rst(rst),

      .tag(tag_X),
      .master_valid(bus_valid[i]),
      .master_data(),
      .master_ready(bus_ready[i]),                                              // output

      .slave_ready(PE_ready[i*NUMS_PE_COL +: NUMS_PE_COL]),
      .slave_valid(slave_valid_bus_x),                                // output
      .slave_data(),                                        // output // PE[i][j]會去接的data

      .set_id(set_XID),
      .ID_scan_in(xid_out[i+1]),
      .ID_scan_out(xid_out[i])                                      // output
    );

  assign PE_valid[i*NUMS_PE_COL +: NUMS_PE_COL] = slave_valid_bus_x;

  end
endgenerate

//END===================================GENERATE X_BUS===================================//

/*
assign PE_data = GIN_data;

always_ff @(posedge clk) begin
  $display("[XID debug] current MC ID values:");
  for (int i = 0; i < NUMS_PE_ROW; i++) begin
    $display("  mc[%0d] id = %0d", i, xid_out[i]);
  end
end
*/


// Optional: connect multicast_valid as a gating signal if needed
// Here we assume GIN_Bus handles only X-direction and always valid when tag matches
// PE_valid and PE_data already driven by GIN_Bus above

endmodule



