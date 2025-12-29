/* verilator lint_off MULTITOP */
`include "src/PE_array/GON/GON_Bus.sv"
`include "src/PE_array/GON/GON_MulticastController.sv"

module GON #(
    parameter NUMS_PE_ROW = 6,        // 6
    parameter NUMS_PE_COL = 8,        // 8
    parameter XID_BITS    = 5,        // 5
    parameter YID_BITS    = 3,        // 3
    parameter DATA_BITS   = 32        // 32
) (
    input clk,
    input rst,

    /* Master GON <-> GLB */
    output logic GON_valid,
    input GON_ready,
    output logic [DATA_BITS-1:0] GON_data,

    /* Controller <-> GON */
    input [XID_BITS-1:0] tag_X,
    input [YID_BITS-1:0] tag_Y,
    /* config */
    input set_XID,
    input [XID_BITS - 1:0] XID_scan_in,

    input set_YID,
    input [YID_BITS - 1:0] YID_scan_in,

    // Master PE <-> GON
    input [NUMS_PE_ROW * NUMS_PE_COL - 1:0] PE_valid,
    output logic [NUMS_PE_ROW * NUMS_PE_COL - 1:0] PE_ready,
    input [DATA_BITS * NUMS_PE_ROW * NUMS_PE_COL - 1:0] PE_data

);

logic [NUMS_PE_ROW-1:0] bus_valid;
logic [NUMS_PE_ROW-1:0] bus_ready;
logic [DATA_BITS * NUMS_PE_ROW - 1:0] bus_data;

//BGN===================================GENERATE Y-BUS===================================//

logic [YID_BITS-1:0] yid_out;

GON_Bus #(
    .NUMS_MASTER(NUMS_PE_ROW), 
    .ID_SIZE(YID_BITS)     
) gon_bus_y (
    .clk(clk),
    .rst(rst),

    .tag(tag_Y),
    .master_valid(bus_valid),
    .master_data(bus_data),
    .master_ready(bus_ready),                                 // output

    .slave_valid(GON_valid),                                  // output
    .slave_ready(GON_ready),
    .slave_data(GON_data),                                            // output

    .set_id(set_YID),
    .ID_scan_in(YID_scan_in),
    .ID_scan_out(yid_out)                                     // output
);

//END===================================GENERATE Y-BUS===================================//


//BGN===================================GENERATE X_BUS===================================//

logic [XID_BITS-1:0] xid_out [0:NUMS_PE_ROW]; //一條一個看output
assign xid_out[NUMS_PE_ROW] = XID_scan_in; // 最後一條GON_BUS吃XID_scan_in

genvar i;
generate
  for (i = 0; i < NUMS_PE_ROW; i = i + 1) begin : GON_BUS_ROW

    logic [NUMS_PE_COL-1:0] master_ready_bus_x; // GLB準備好了要告訴PE （從BUS_Y來的）

    GON_Bus #(
      .NUMS_MASTER(NUMS_PE_COL),
      .ID_SIZE(XID_BITS)
    ) gon_bus_x (
      .clk(clk),
      .rst(rst),

      .tag(tag_X),
      .master_valid(PE_valid[i*NUMS_PE_COL +: NUMS_PE_COL]),
      .master_data(PE_data[i*(DATA_BITS * NUMS_PE_COL) +: DATA_BITS * NUMS_PE_COL]),
      .master_ready(master_ready_bus_x),                                // output  

      .slave_valid(bus_valid[i]),                                       // output
      .slave_ready(bus_ready[i]),
      .slave_data(bus_data[i*DATA_BITS +: DATA_BITS]),                                            // output

      .set_id(set_XID),
      .ID_scan_in(xid_out[i+1]),
      .ID_scan_out(xid_out[i])                                          // output
    );

    assign PE_ready[i*NUMS_PE_COL +: NUMS_PE_COL] = master_ready_bus_x;

  end
endgenerate

//END===================================GENERATE X_BUS===================================//



endmodule
