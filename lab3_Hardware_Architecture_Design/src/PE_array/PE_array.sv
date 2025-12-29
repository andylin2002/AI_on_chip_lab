`include "src/PE_array/PE.sv"
`include "src/PE_array/GIN/GIN.sv"
`include "src/PE_array/GON/GON.sv"

module PE_array #(
    parameter NUMS_PE_ROW = `NUMS_PE_ROW,   // 6
    parameter NUMS_PE_COL = `NUMS_PE_COL,   // 8
    parameter XID_BITS = `XID_BITS,         // 5
    parameter YID_BITS = `YID_BITS,         // 3
    parameter DATA_SIZE = `DATA_BITS,       // 32
    parameter CONFIG_SIZE = `CONFIG_SIZE    // 10
)(
    input clk,
    input rst,

    /* Scan Chain */
    input set_XID,
    input [`XID_BITS-1:0] ifmap_XID_scan_in,
    input [`XID_BITS-1:0] filter_XID_scan_in,
    input [`XID_BITS-1:0] ipsum_XID_scan_in,
    input [`XID_BITS-1:0] opsum_XID_scan_in,
    // output [XID_BITS-1:0] XID_scan_out,

    input set_YID,
    input [`YID_BITS-1:0] ifmap_YID_scan_in,
    input [`YID_BITS-1:0] filter_YID_scan_in,
    input [`YID_BITS-1:0] ipsum_YID_scan_in,
    input [`YID_BITS-1:0] opsum_YID_scan_in,
    // output logic [YID_BITS-1:0] YID_scan_out,

    input set_LN,
    input [`NUMS_PE_ROW-2:0] LN_config_in, // [4:0]共五個bit需要設定

    /* Controller */
    input [`NUMS_PE_ROW*`NUMS_PE_COL-1:0] PE_en,
    input [`CONFIG_SIZE-1:0] PE_config,
    input [`XID_BITS-1:0] ifmap_tag_X,
    input [`YID_BITS-1:0] ifmap_tag_Y,
    input [`XID_BITS-1:0] filter_tag_X,
    input [`YID_BITS-1:0] filter_tag_Y,
    input [`XID_BITS-1:0] ipsum_tag_X,
    input [`YID_BITS-1:0] ipsum_tag_Y,
    input [`XID_BITS-1:0] opsum_tag_X,
    input [`YID_BITS-1:0] opsum_tag_Y,

    /* GLB */
    input GLB_ifmap_valid,
    output logic GLB_ifmap_ready,
    input GLB_filter_valid,
    output logic GLB_filter_ready,
    input GLB_ipsum_valid,
    output logic GLB_ipsum_ready,
    input [`DATA_SIZE-1:0] GLB_data_in,

    output logic GLB_opsum_valid,
    input GLB_opsum_ready,
    output logic [`DATA_SIZE-1:0] GLB_data_out

);

logic [`NUMS_PE_ROW-2:0] LN;

//BGN===================================FILTER===================================//

    logic [`NUMS_PE_ROW * `NUMS_PE_COL - 1:0] PE_filter_ready;
    logic [`NUMS_PE_ROW * `NUMS_PE_COL - 1:0] PE_filter_valid;
    logic [DATA_SIZE-1:0] PE_filter_data;

    GIN #(
        .NAME("GIN_filter"),
        .NUMS_PE_ROW(NUMS_PE_ROW),
        .NUMS_PE_COL(NUMS_PE_COL),
        .XID_BITS(XID_BITS),
        .YID_BITS(YID_BITS),
        .DATA_BITS(DATA_SIZE)
    ) GIN_filter (
        .clk(clk),
        .rst(rst),

        .GIN_valid(GLB_filter_valid),
        .GIN_ready(GLB_filter_ready),                           // output
        .GIN_data(),

        .tag_X(filter_tag_X),
        .tag_Y(filter_tag_Y),

        .set_XID(set_XID),
        .XID_scan_in(filter_XID_scan_in),
        .set_YID(set_YID),
        .YID_scan_in(filter_YID_scan_in),

        .PE_ready(PE_filter_ready),
        .PE_valid(PE_filter_valid),                             // output
        .PE_data()                                // output
    );

//END===================================FILTER===================================//

//BGN===================================IFMAP===================================//

    logic [`NUMS_PE_ROW * `NUMS_PE_COL - 1:0] PE_ifmap_ready;
    logic [`NUMS_PE_ROW * `NUMS_PE_COL - 1:0] PE_ifmap_valid;
    logic [DATA_SIZE-1:0] PE_ifmap_data;

    GIN #(
        .NAME("GIN_ifmap"),
        .NUMS_PE_ROW(NUMS_PE_ROW),
        .NUMS_PE_COL(NUMS_PE_COL),
        .XID_BITS(XID_BITS),
        .YID_BITS(YID_BITS),
        .DATA_BITS(DATA_SIZE)
    ) GIN_ifmap (
        .clk(clk),
        .rst(rst),

        .GIN_valid(GLB_ifmap_valid),
        .GIN_ready(GLB_ifmap_ready),                            // output
        .GIN_data(),

        .tag_X(ifmap_tag_X),
        .tag_Y(ifmap_tag_Y),

        .set_XID(set_XID),
        .XID_scan_in(ifmap_XID_scan_in),
        .set_YID(set_YID),
        .YID_scan_in(ifmap_YID_scan_in),

        .PE_ready(PE_ifmap_ready),
        .PE_valid(PE_ifmap_valid),                              // output
        .PE_data()                                 // output
    );

//END===================================IFMAP===================================//

//BGN===================================IPSUM===================================//

    logic [`NUMS_PE_ROW * `NUMS_PE_COL - 1:0] PE_ipsum_ready;
    logic [`NUMS_PE_ROW * `NUMS_PE_COL - 1:0] PE_ipsum_valid;
    logic [DATA_SIZE-1:0] PE_ipsum_data;

    GIN #(
        .NAME("GIN_ipsum"),
        .NUMS_PE_ROW(NUMS_PE_ROW),
        .NUMS_PE_COL(NUMS_PE_COL),
        .XID_BITS(XID_BITS),
        .YID_BITS(YID_BITS),
        .DATA_BITS(DATA_SIZE)
    ) GIN_ipsum (
        .clk(clk),
        .rst(rst),

        .GIN_valid(GLB_ipsum_valid),
        .GIN_ready(GLB_ipsum_ready),                            // output
        .GIN_data(),

        .tag_X(ipsum_tag_X),
        .tag_Y(ipsum_tag_Y),

        .set_XID(set_XID),
        .XID_scan_in(ipsum_XID_scan_in),
        .set_YID(set_YID),
        .YID_scan_in(ipsum_YID_scan_in),

        .PE_ready(PE_ipsum_ready),
        .PE_valid(PE_ipsum_valid),                              // output
        .PE_data()                                 // output
    );

//END===================================IPSUM===================================//

//BGN===================================PE===================================//
    genvar r, c;
    generate
    for (r = 0; r < NUMS_PE_ROW; r = r + 1) begin : PE_ROW
        for (c = 0; c < NUMS_PE_COL; c = c + 1) begin : PE_COL
        localparam idx = r * NUMS_PE_COL + c;
        localparam upper_idx = (r - 1) * NUMS_PE_COL + c;
        localparam lower_idx = (r + 1) * NUMS_PE_COL + c;

        // 預設來自 GIN_ipsum
        logic [DATA_SIZE-1:0] selected_ipsum_data;
        logic selected_ipsum_valid;
        logic selected_opsum_ready;



        if (r == 0) begin
            assign selected_ipsum_data = GLB_data_in;
            assign selected_ipsum_valid = PE_ipsum_valid[idx];
            assign selected_opsum_ready = (LN_config_in[r]) 
                                        ? PE_ipsum_ready[lower_idx] 
                                        : PE_opsum_ready[idx];

        end else if (r > 0 && r < NUMS_PE_ROW - 1) begin
            assign selected_ipsum_data  = (LN_config_in[r - 1]) 
                                        ? PE_opsum_data[upper_idx * DATA_SIZE +: DATA_SIZE] 
                                        : GLB_data_in;
            assign selected_ipsum_valid = (LN_config_in[r - 1]) 
                                        ? PE_opsum_valid[upper_idx] 
                                        : PE_ipsum_valid[idx];
            assign selected_opsum_ready = (LN_config_in[r]) 
                                        ? PE_ipsum_ready[lower_idx] 
                                        : PE_opsum_ready[idx];

        end else begin // r == NUMS_PE_ROW - 1
            assign selected_ipsum_data  = (LN_config_in[r - 1]) 
                                      ? PE_opsum_data[upper_idx * DATA_SIZE +: DATA_SIZE] 
                                      : GLB_data_in;
            assign selected_ipsum_valid = (LN_config_in[r - 1]) 
                                      ? PE_opsum_valid[upper_idx] 
                                      : PE_ipsum_valid[idx];
            assign selected_opsum_ready = PE_opsum_ready[idx];

        end

        PE pe_inst (
            // input
            .clk(clk),
            .rst(rst),
            .PE_en(PE_en[idx]),
            .i_config(PE_config),

            .ifmap(GLB_data_in),
            .ifmap_valid(PE_ifmap_valid[idx]),
            .ifmap_ready(PE_ifmap_ready[idx]),                  // output

            .filter(GLB_data_in),
            .filter_valid(PE_filter_valid[idx]),
            .filter_ready(PE_filter_ready[idx]),                // output

            .ipsum(selected_ipsum_data),
            .ipsum_valid(selected_ipsum_valid),
            .ipsum_ready(PE_ipsum_ready[idx]),                  // output

            .opsum(PE_opsum_data[idx*DATA_SIZE +: DATA_SIZE]),  // output
            .opsum_valid(PE_opsum_valid[idx]),                  // output
            .opsum_ready(selected_opsum_ready)
        );
        end
    end
    endgenerate

//END===================================PE===================================//

//BGN===================================OPSUM===================================//

    logic [`NUMS_PE_ROW * `NUMS_PE_COL - 1:0] PE_opsum_valid;
    logic [`NUMS_PE_ROW * `NUMS_PE_COL - 1:0] PE_opsum_ready;
    logic [`DATA_SIZE * `NUMS_PE_ROW * `NUMS_PE_COL - 1:0] PE_opsum_data;

    GON #(
        .NUMS_PE_ROW(NUMS_PE_ROW),
        .NUMS_PE_COL(NUMS_PE_COL),
        .XID_BITS(XID_BITS),
        .YID_BITS(YID_BITS),
        .DATA_BITS(DATA_SIZE)
    ) GON_opsum (
        .clk(clk),
        .rst(rst),

        // Output to GLB
        .GON_valid(GLB_opsum_valid),                            // output
        .GON_ready(GLB_opsum_ready),
        .GON_data(GLB_data_out),                                // output

        // Tag for selecting PE
        .tag_X(opsum_tag_X),
        .tag_Y(opsum_tag_Y),

        // Config scan
        .set_XID(set_XID),
        .XID_scan_in(opsum_XID_scan_in),
        .set_YID(set_YID),
        .YID_scan_in(opsum_YID_scan_in),

        // Input from all PEs
        .PE_valid(PE_opsum_valid),
        .PE_ready(PE_opsum_ready),                              // output
        .PE_data(PE_opsum_data)
    );

//END===================================OPSUM===================================//

        /*
                   // 以下參考，重寫在上面 
        if (r > 0) begin
            assign selected_ipsum_data  = (set_LN && LN_config_in[r - 1]) 
                                      ? PE_opsum_data[upper_idx * DATA_SIZE +: DATA_SIZE] 
                                      : GLB_data_in;

            assign selected_ipsum_valid = (set_LN && LN_config_in[r - 1]) 
                                      ? PE_opsum_valid[upper_idx] 
                                      : PE_ipsum_valid[idx];
        end else begin // r = 0
            assign selected_ipsum_data = GLB_data_in;
            assign selected_ipsum_valid = PE_ipsum_valid[idx];
        end

        if (r < NUMS_PE_ROW - 1) begin
            assign selected_opsum_ready = (set_LN && LN_config_in[r]) 
                                        ? PE_ipsum_ready[lower_idx] 
                                        : PE_opsum_ready[idx];
        end else begin // r = NUMS_PE_ROW - 1
            assign selected_opsum_ready = PE_opsum_ready[idx];
        end
        */


endmodule