`include "src/PPU/post_quant.sv"
`include "src/PPU/Comparator_Qint8.sv"
`include "src/PPU/ReLU_Qint8.sv"
`include "define.svh"

module PPU (
    input clk,
    input rst,
    input [`DATA_BITS-1:0] data_in,
    input [5:0] scaling_factor,
    input maxpool_en,
    input maxpool_init,
    input relu_sel,
    input relu_en,
    output logic[7:0] data_out
);

logic [7:0] quant_result; // post quant的結果
logic [7:0] maxpool_value; // 
logic [7:0] selected_input;
logic [7:0] relu_output;

logic [7:0] updated_max;
logic [2:0] maxpool_count;  // 記錄 maxpool 目前累積的筆數
logic [7:0] final_max_value;

// ---------- post_quant ----------
post_quant post_q (
    .clk(clk),
    .rst(rst),
    .data_in(data_in),
    .scaling_factor(scaling_factor),
    .quant_result(quant_result)
);

// ---------- Comparator for maxpooling ----------
Comparator_Qint8 cmp (
    .new_val(quant_result),
    .prev_max(maxpool_value),
    .updated_max(updated_max)
);

// ---------- Maxpool 控制 ----------

always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
        maxpool_count <= 0;
        maxpool_value <= 0;
        final_max_value <= 0;
    end else if (maxpool_en) begin
        if (maxpool_init) begin
            maxpool_count <= 1;
            maxpool_value <= quant_result;
        end else begin
            if (maxpool_count == 3) begin
                // 這一拍是第 4 筆，直接決定最大值
                final_max_value <= (quant_result > maxpool_value) ? quant_result : maxpool_value;
                maxpool_count <= 0;  // Reset for next round
            end else begin
                maxpool_value <= (quant_result > maxpool_value) ? quant_result : maxpool_value;
            end
            maxpool_count <= maxpool_count + 1;
        end
    end
end


// ---------- Mux：選擇 relu 輸入來源 ----------
always_comb begin
    if (relu_sel) // relu_sel == 1
        selected_input = final_max_value;
    else // relu_sel == 0
        selected_input = quant_result;
end

// ---------- ReLU ----------

ReLU_Qint8 relu (
    .data_in(selected_input),
    .data_out(relu_output)
);

// ---------- 最終輸出 ----------

always_ff @(negedge clk or posedge rst) begin
    if (rst)
        data_out <= 8'd0;
    else if (relu_en)
        data_out <= relu_output;
    else
        data_out <= selected_input;
end

endmodule