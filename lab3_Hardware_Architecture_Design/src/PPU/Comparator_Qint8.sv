module Comparator_Qint8(
    input  logic [7:0] new_val,         // 新進來的值
    input  logic [7:0] prev_max,        // 暫存最大值
    output logic [7:0] updated_max      // max(new_val, prev_max)
);

    always_comb begin
        if (new_val > prev_max)
            updated_max = new_val;
        else
            updated_max = prev_max;
    end

endmodule
