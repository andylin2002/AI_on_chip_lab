module ReLU_Qint8(
    input  logic [7:0] data_in,   // 從 post_quant 或 maxpool 輸入的 uint8 資料
    output logic [7:0] data_out   // ReLU 後的結果
);

always_comb begin
        if (data_in < 128) begin
            data_out = 8'd128;
        end
        else begin
            data_out = data_in;
        end
    end

endmodule