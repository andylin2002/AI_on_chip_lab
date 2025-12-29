#include <stdio.h>
#include <stdlib.h>

#include "hardware_dla.h"
#include "runtime.h"

/*  //////////      NOTICE      //////////
    all parameter used to set DLA are send in by function argument
*/

void dla_stop() {
    // set disable
    reg_write(DLA_ENABLE_OFFSET, 0);
}

void dla_init() {
#ifdef DLA_INFO
    fprintf(stdout, "DLA runtime info logging enabled.\n");
    dla_reset_runtime_info();
    create_dla_info_to_csv(DLA_INFO_CSV);
#endif
    hal_init();
}

void dla_final() {
#ifdef DLA_INFO
    fprintf(stdout, "Creating dla info file: %s\n", DLA_INFO_CSV);
#endif
    hal_final();
}

void dla_reset_runtime_info() { reset_runtime_info(); }

void create_dla_info_to_csv(const char *filename) {
    fprintf(stdout, "Creating dla info file: %s\n", filename);
    FILE *file = fopen(filename, "w");
    if (!file) {
        fprintf(stderr, "Create DLA info file failed.\n");
        return;
    }
    fprintf(file,
            "Operation,Cycles,Time(ns),Memory read,Memory "
            "write,m,e,p,q,r,t,PAD,U,R,S,C,M,W,H\n");
    fclose(file);
}

void dump_dla_info_to_csv(const char *filename, const char *operation_name,
                          // mapping parameter
                          uint32_t m, uint32_t e, uint32_t p, uint32_t q,
                          uint32_t r, uint32_t t,
                          // shape parameter
                          uint32_t PAD, uint32_t U, uint32_t R, uint32_t S,
                          uint32_t C, uint32_t M, uint32_t W, uint32_t H) {
    FILE *file = fopen(filename, "a");
    struct runtime_info info = get_runtime_info();
    fprintf(file, "%s,", operation_name);        // Operation
    fprintf(file, "%10d,", info.elapsed_cycle);  // Cycles
    fprintf(file, "%10d,", info.elapsed_time);   // Time (ns)
    fprintf(file, "%10d,", info.memory_read);    // Memory read
    fprintf(file, "%10d,", info.memory_write);   // Memory write
    fprintf(file, "%d,%d,%d,%d,%d,%d,", m, e, p, q, r, t);
    fprintf(file, "%d,%d,%d,%d,%d,%d,%d,%d\n", PAD, U, R, S, C, M, W, H);
    fclose(file);
}

int qconv2d_relu_maxpool(
    uint8_t *input_in_DRAM, int8_t *filter_in_DRAM, uint8_t *opsum_in_DRAM,
    int32_t *bias, uint32_t ofmap_len, uint32_t ifmap_len, uint32_t filter_len,
    // mapping parameter
    uint32_t m, uint32_t e, uint32_t p, uint32_t q, uint32_t r, uint32_t t,
    // shape parameter
    uint32_t PAD, uint32_t U, uint32_t R, uint32_t S, uint32_t C, uint32_t M,
    uint32_t W, uint32_t H,
    uint32_t scale) {  // int32_t scale_factor: merge ifmap and weight and ofmap
    // scale bit-shift

#ifdef DLA_INFO
    dla_reset_runtime_info();
#endif
    /*! <<<========= Implement here =========>>>*/

    // call lower setting functions
    uint32_t GLB_size = 65536; // 2^13
    uint32_t GLB_ifmap_size = q * r * (e + R - 1) * W;
    uint32_t GLB_filter_size = p * t * q * r * R * S;


    uint32_t GLB_filter_offset = q * r * (e + R - 1) * W;

    
    uint32_t part_A = GLB_ifmap_size + GLB_filter_offset;
    uint32_t part_B = 4 + e * (W - S + 1);
    uint32_t target;

    m = 1;
    while(m < 16)
    {
        if(2 * m * part_B > GLB_size - part_A)
        {
            break;
        }
        m *= 2;
    }
    
    uint32_t GLB_bias_size = m * 4;
    uint32_t GLB_opsum_size = m * e * (W - S + 1);

    uint32_t GLB_bias_offset = GLB_filter_offset + GLB_filter_size;
    uint32_t GLB_opsum_offset = GLB_bias_offset + GLB_bias_size;

    // 1. 設定映射與形狀參數
    set_mapping_param(m, e, p, q, r, t);
    set_shape_param1(PAD, U, R, S, C, M);
    set_shape_param2(W, H, PAD);

    // 2. 設定資料位址（位於 DRAM）
    set_ifmap_addr(input_in_DRAM);
    set_filter_addr(filter_in_DRAM);
    set_bias_addr(bias);
    set_opsum_addr(opsum_in_DRAM);

    set_glb_filter_addr(GLB_filter_offset);
    set_glb_bias_addr(GLB_bias_offset);
    set_glb_ofmap_addr(GLB_opsum_offset);

    // 3. 設定輸入輸出資料長度
    set_input_activation_len(ifmap_len);
    set_output_activation_len(ofmap_len);

    // 4. 啟動 DLA，這裡 maxpool 設為 true
    set_enable(scale, true, true, 0);  // maxpool = true, relu = true, op = conv
    
    /*! <<<========= Implement here =========>>>*/

    wait_for_interrupt();
    dla_stop();
#ifdef DLA_INFO
    dump_dla_info_to_csv(DLA_INFO_CSV, "qconv2d_relu_maxpool", m, e, p, q, r, t,
                         PAD, U, R, S, C, M, W, H);
#endif
    return 0;
};

int qconv2d_relu(uint8_t *input_in_DRAM, int8_t *filter_in_DRAM,
                 uint8_t *opsum_in_DRAM, int32_t *bias, uint32_t ofmap_len,
                 uint32_t ifmap_len, uint32_t filter_len,
                 // mapping parameter
                 uint32_t m, uint32_t e, uint32_t p, uint32_t q, uint32_t r,
                 uint32_t t,
                 // shape parameter
                 uint32_t PAD, uint32_t U, uint32_t R, uint32_t S, uint32_t C,
                 uint32_t M, uint32_t W, uint32_t H,
                 uint32_t scale) {  // int32_t scale_factor: merge ifmap and
                                    // ofmap scale bit-shift
#ifdef DLA_INFO
    dla_reset_runtime_info();
#endif
    /*! <<<========= Implement here =========>>>*/

    // call lower setting functions
    uint32_t GLB_size = 65536; // 2^13
    uint32_t GLB_ifmap_size = q * r * (e + R - 1) * W;
    uint32_t GLB_filter_size = p * t * q * r * R * S;


    uint32_t GLB_filter_offset = q * r * (e + R - 1) * W;

    
    uint32_t part_A = GLB_ifmap_size + GLB_filter_offset;
    uint32_t part_B = 4 + e * (W - S + 1);
    uint32_t target;

    m = 1;
    while(m < 16)
    {
        if(2 * m * part_B > GLB_size - part_A)
        {
            break;
        }
        m *= 2;
    }
    
    uint32_t GLB_bias_size = m * 4;
    uint32_t GLB_opsum_size = m * e * (W - S + 1);

    uint32_t GLB_bias_offset = GLB_filter_offset + GLB_filter_size;
    uint32_t GLB_opsum_offset = GLB_bias_offset + GLB_bias_size;

    // 1. 設定映射與形狀參數
    set_mapping_param(m, e, p, q, r, t);
    set_shape_param1(PAD, U, R, S, C, M);
    set_shape_param2(W, H, PAD);  // 注意：PAD 這裡重複設定是因為 reg interface 設計如此

    // 2. 設定資料來源位址（位於 DRAM）
    set_ifmap_addr(input_in_DRAM);
    set_filter_addr(filter_in_DRAM);
    set_bias_addr(bias);
    set_opsum_addr(opsum_in_DRAM);

    set_glb_filter_addr(GLB_filter_offset);
    set_glb_bias_addr(GLB_bias_offset);
    set_glb_ofmap_addr(GLB_opsum_offset);

    // 3. 設定 input/output 資料長度
    set_input_activation_len(ifmap_len);
    set_output_activation_len(ofmap_len);

    // 4. 啟動 DLA（啟用 ReLU，關閉 maxpool，op type 為 conv）
    set_enable(scale, false, true, 0);

    /*! <<<========= Implement here =========>>>*/

    wait_for_interrupt();
    dla_stop();
#ifdef DLA_INFO
    dump_dla_info_to_csv(DLA_INFO_CSV, "qconv2d_relu", m, e, p, q, r, t, PAD, U,
                         R, S, C, M, W, H);
#endif
    return 0;
};
