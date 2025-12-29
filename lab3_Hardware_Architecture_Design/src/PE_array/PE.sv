`include "define.svh"
module PE (
    input clk,
    input rst,
    input PE_en,
    input [`CONFIG_SIZE-1:0] i_config,
    input [`DATA_BITS-1:0] ifmap,
    input [`DATA_BITS-1:0] filter,
    input [`DATA_BITS-1:0] ipsum,
    input ifmap_valid,
    input filter_valid,
    input ipsum_valid,
    input opsum_ready,
    output logic [`DATA_BITS-1:0] opsum,
    output logic ifmap_ready,
    output logic filter_ready,
    output logic ipsum_ready,
    output logic opsum_valid
);

logic filter_done, ifmap_done, ipsum_done, mac_done, all_done;



//i_config的內容解析
//################################################################################
logic mode;
logic [1:0] p_minus1;
logic [1:0] q_minus1;
logic [2:0] p_len;
logic [4:0] ofmap_col;
logic [2:0] q_len;
//################################################################################

// 定義 SPAD
//################################################################################
logic [7:0] ifmap_spad [0:11];     // S x q
logic [7:0] filter_spad [0:47];    // p x q x S
logic [31:0] psum_spad [0:3];      // p 筆，最終 opsum

logic [2:0] p_idx = 3'd0, q_idx = 3'd0;
logic [4:0] conv_count = 5'd0;
logic [1:0] s_idx = 2'd0;
logic [5:0] filter_load_count = 6'd0;
logic [3:0] ifmap_load_count = 4'd0;
logic [3:0] ipsum_load_count = 4'd0;
logic [3:0] mac_count = 4'd0;
logic [2:0] output_count = 3'd0;

logic [7:0] ifm, fil;
logic [31:0] mac_result;

//################################################################################

//專門解決state轉換
//################################################################################
parameter Load_filter = 3'd0;
parameter Load_ifmap = 3'd1;
parameter Load_ipsum = 3'd2;
parameter Calculate = 3'd3;
parameter Wait = 3'd4;
parameter Idle = 3'd5;

logic [2:0] state, next_state;

always @(*) begin
    next_state = state;
    case (state)
        Idle:
            if (PE_en)
                next_state = Load_filter;
            
        Load_filter:
            if (filter_done)
                next_state = Load_ifmap;

        Load_ifmap:
            if (ifmap_done)
                next_state = Load_ipsum;

        Load_ipsum:
            if (ipsum_done)
                next_state = Calculate;

        Calculate:
            if (mac_done)
                next_state = Wait;

        Wait:
            if (all_done) begin
                if (conv_count == ofmap_col + 1) next_state = Idle;
                else next_state = Load_ifmap; 
            end

        default: next_state = state;
    endcase
end


always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
        state <= Idle;
    end
    else
        state <= next_state;
end
//################################################################################

//形容各個state要幹什麼
//################################################################################
integer i;
integer j;
integer k;

always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
       state <= Idle; 
    end
    else begin
        case (state)
            Idle: begin
                
            end

            Load_filter: begin
                //$display("Load_filter");

                if (filter_valid && filter_ready && !filter_done) begin
                    // 根據q_idx, s_idx, p_idx的位置賦值給filter spad
                    for (q_idx = 0; q_idx < q_len; q_idx = q_idx + 1) begin
                        filter_spad[p_idx * (q_len * `FILT_S) + s_idx * q_len + q_idx] <= filter[q_idx * 8 +: 8];
                        //$display("index = %0d", p_idx * (q_len * `FILT_S) + s_idx * q_len + q_idx);
                        //$display("p_idx = %0d, s_idx = %0d, q_idx = %0d", p_idx, s_idx, q_idx);
                        //$display("value we want = %0d", filter[q_idx * 8 +: 8]);
                    end

                    // 更新idx
                    if (s_idx == `FILT_S - 1) begin
                        s_idx <= 0;
                        if (p_idx == p_len - 1) begin
                            p_idx <= 0;
                        // 到這裡的話表示完成filter資料載入，且s_idx, p_idx歸零
                        end else begin
                            p_idx <= p_idx + 1;
                        end
                    end else begin
                        s_idx <= s_idx + 1;
                    end

                    if (filter_load_count == `FILT_S * p_len - 1) begin // 預測下一拍是否滿足條件
                        filter_done <= 1'b1;
                    end else begin
                        filter_done <= 1'b0;
                    end
                    filter_load_count <= filter_load_count + 1;
                    
                end else begin
                    filter_done <= 1'b0;
                end

            end

            Load_ifmap: begin
                //$display("Load_ifmap");
                
                if (ifmap_valid && ifmap_ready && !ifmap_done) begin
                    if (conv_count == 0) begin //如果是第一次（要load三個），走這個if
                        for (q_idx = 0; q_idx < q_len; q_idx = q_idx + 1) begin
                            //$display("index = %0d", (s_idx * {1'b0, q_len}) + q_idx);
                            ifmap_spad[s_idx * {1'b0, q_len} + q_idx] <= ifmap[q_idx * 8 +: 8];
                        end

                        // 更新idx
                        if (s_idx == `FILT_S - 1) begin
                            s_idx <= 0;
                        end else begin
                            s_idx <= s_idx + 1;
                        end

                        if (ifmap_load_count == `FILT_S - 1) begin // 預測下一拍是否滿足條件
                            ifmap_done <= 1'b1;
                        end else begin
                            ifmap_done <= 1'b0;
                        end
                    end
                    else begin // 如果conv > 0代表需要做Sliding Window
                        for (int i = 0; i < q_len; i++) begin
                            for (int j = 0; j < `FILT_S; j++) begin
                                ifmap_spad[i + (j - 1) * q_len] <= ifmap_spad[i + j * q_len];        // 0~3 <= 4~7
                            end
                        end

                        for (int i = 0; i < q_len; i++) begin
                            ifmap_spad[(`FILT_S - 1) * q_len + i] <= ifmap[i*8 +: 8];
                        end

                        if (ifmap_load_count == 0) begin // load一行即可
                            ifmap_done <= 1'b1;
                        end else begin
                            ifmap_done <= 1'b0;
                        end            
                    end
                    ifmap_load_count <= ifmap_load_count + 1;

                end else begin
                    ifmap_done <= 1'b0;
                end

            end

            Load_ipsum: begin
                //$display("Load_ipsum");
                
                if (ipsum_valid && ipsum_ready && !ipsum_done) begin
                    psum_spad[p_idx[1:0]] <= ipsum[31:0];

                    // 更新idx
                    if (p_idx == p_len - 1) begin
                        p_idx <= 0;
                    // 到這裡的話表示完成ipsum資料載入，且p_idx歸零
                    end else begin
                        p_idx <= p_idx + 1;
                    end

                    if (ipsum_load_count == p_len - 1) begin // 預測下一拍是否滿足條件
                        ipsum_done <= 1'b1;
                    end else begin
                        ipsum_done <= 1'b0;
                    end
                    ipsum_load_count <= ipsum_load_count + 1; 

                end else begin
                    ipsum_done <= 1'b0;
                end
                
            end

            Calculate: begin
                //$display("Calculate");

                if(!mac_done) begin
                    mac_result = 0;
                    for (i = 0; i < `FILT_S; i = i + 1) begin
                        for (j = 0; j < q_len; j = j + 1) begin
                            ifm = ifmap_spad[i * q_len + j] ^ 8'd128;
                            //$display("ifm = %0d", $signed(ifm));
                            fil = filter_spad[p_idx * (`FILT_S * q_len) + i * q_len + j];
                            //$display("fil = %0d", $signed(fil));
                            //$display("ifm * fil = %0d", $signed({{24{ifm[7]}}, ifm} * {{24{fil[7]}}, fil}));
                            mac_result = mac_result + ({{24{ifm[7]}}, ifm} * {{24{fil[7]}}, fil});
                        end
                    end

                    psum_spad[p_idx[1:0]] <= mac_result + psum_spad[p_idx[1:0]];
                    //$display("ans = ", $signed(psum_spad[p_idx[1:0]]));

                    // 更新idx
                    if (p_idx == p_len - 1) begin
                        p_idx <= 0;
                    // 到這裡的話表示完成psum資料載入，且p_idx歸零
                    end else begin
                        p_idx <= p_idx + 1;
                    end

                    if (mac_count == p_len - 1) begin // 預測下一拍是否滿足條件
                        mac_done <= 1'b1;
                    end else begin
                        mac_done <= 1'b0;
                    end
                    mac_count <= mac_count + 1;
                end else begin
                    mac_done <= 0;
                end
            end

            Wait: begin

                // 如果還沒送出去，就先拉高 opsum_valid 並維持
                if (!opsum_valid) begin
                    opsum_valid <= 1'b1;
                    opsum <= psum_spad[p_idx[1:0]];  // 只設定一次，直到 handshake 成功
                end

                // 等 handshake 成功後再更新 index 和 output_count
                if (opsum_valid && opsum_ready) begin
                    if (p_idx == p_len - 1)
                        p_idx <= 0;
                    else
                        p_idx <= p_idx + 1;

                    if (output_count == p_len - 1) begin
                        all_done <= 1'b1;
                        if (conv_count == ofmap_col) conv_count <= 'd0; 
                        else conv_count <= conv_count + 1;
                    end else begin
                        all_done <= 1'b0;
                    end

                    output_count <= output_count + 1;
                    opsum_valid <= 1'b0;  // 等 handshake 完才準備下一筆
                end
            end


            default: begin

            end

        endcase
        
    end
end
//################################################################################

always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
        
    end

    else begin
        ifmap_ready  <= 0;
        filter_ready <= 0;
        ipsum_ready  <= 0;
        filter_done <= 0;
        ifmap_done <= 0;
        ipsum_done <= 0;
        all_done <= 0;

        if (state == Load_filter) begin
            filter_ready <= 1'd1;
        end

        if (state == Load_ifmap) begin
            if (conv_count == ofmap_col + 1)
                opsum_valid <= 1'b1;
            else
                opsum_valid <= 1'b0; //讓opsum順利傳出再關掉，且如果要執行下一輪代表會有新的輸出

            ifmap_ready <= 1'b1;
            output_count <= 3'd0;

        end

        if (state == Load_ipsum) begin
            ipsum_ready <= 1'b1;
        end


        if (state == Calculate) begin
            
        end

        if (state == Wait) begin
            //p_idx <= 0;
            //s_idx <= 0;

            filter_load_count <= 6'd0;
            ifmap_load_count <= 4'd0;
            ipsum_load_count <= 4'd0;
            mac_count <= 4'd0;

            filter_done <= 0;
            ifmap_done <= 0;
            ipsum_done <= 0;
            mac_done <= 0;
        end
    end


    

end

always_ff @( posedge clk or posedge rst ) begin
    if (rst) begin
        p_minus1 <= 2'b0;
        q_minus1 <= 2'b0;
        ofmap_col <= 5'b0;
        p_len <= 3'b0;
        q_len <= 3'b0;
    end
    else begin
        if (PE_en) begin
            mode <= i_config[9];
            p_len <= {1'b0, i_config[8:7]} + 1;
            ofmap_col <= i_config[6:2];
            q_len <= {1'b0, i_config[1:0]} + 1;
        end
    end
end

endmodule