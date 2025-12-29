#include "hardware_cpu.h"

void conv_maxpooling(uint32_t input_C, uint32_t input_H, uint32_t input_W,
                     uint8_t* activation, uint32_t filter_N, uint32_t filter_C,
                     uint32_t filter_H, uint32_t filter_W, int8_t* filter,
                     int32_t* bias, uint32_t padding, uint8_t* output,
                     uint32_t scale) {

    /*! <<<========= Implement here =========>>>*/
    uint32_t output_C = filter_N;
    uint32_t conv_output_H = input_H - filter_H + 1 + 2 * padding;
    uint32_t conv_output_W = input_W - filter_W + 1 + 2 * padding;
    uint32_t pooled_H = conv_output_H / 2;
    uint32_t pooled_W = conv_output_W / 2;

    // 暫存卷積結果
    uint8_t* conv_output = (uint8_t*)malloc(output_C * conv_output_H * conv_output_W * sizeof(uint8_t));

    // Step 1: Convolution
    for (uint32_t oc = 0; oc < output_C; ++oc) {
        for (uint32_t oh = 0; oh < conv_output_H; ++oh) {
            for (uint32_t ow = 0; ow < conv_output_W; ++ow) {

                int32_t sum = bias[oc];

                for (uint32_t ic = 0; ic < input_C; ++ic) {
                    for (uint32_t fh = 0; fh < filter_H; ++fh) {
                        for (uint32_t fw = 0; fw < filter_W; ++fw) {

                            int32_t ih = oh + fh - padding;
                            int32_t iw = ow + fw - padding;

                            if (ih < 0 || ih >= input_H || iw < 0 || iw >= input_W) continue;

                            uint8_t act_val = activation[ic * input_H * input_W + ih * input_W + iw] + 128;
                            int8_t filt_val = filter[oc * filter_C * filter_H * filter_W +
                                                     ic * filter_H * filter_W +
                                                     fh * filter_W + fw];

                            sum += act_val * filt_val;
                        }
                    }
                }

                conv_output[oc * conv_output_H * conv_output_W + oh * conv_output_W + ow] =
                    requant(relu(sum), scale);
            }
        }
    }

    // Step 2: Max Pooling (2x2, stride 2)
    for (uint32_t oc = 0; oc < output_C; ++oc) {
        for (uint32_t ph = 0; ph < pooled_H; ++ph) {
            for (uint32_t pw = 0; pw < pooled_W; ++pw) {

                uint8_t max_val = 0;

                for (uint32_t kh = 0; kh < 2; ++kh) {
                    for (uint32_t kw = 0; kw < 2; ++kw) {
                        uint32_t ch = ph * 2 + kh;
                        uint32_t cw = pw * 2 + kw;

                        if (ch < conv_output_H && cw < conv_output_W) {
                            uint8_t val = conv_output[oc * conv_output_H * conv_output_W +
                                                      ch * conv_output_W + cw];
                            if (val > max_val) max_val = val;
                        }
                    }
                }

                output[oc * pooled_H * pooled_W + ph * pooled_W + pw] = max_val;
            }
        }
    }

    free(conv_output);

};

void conv(uint32_t input_C, uint32_t input_H, uint32_t input_W,
          uint8_t* activation, uint32_t filter_N, uint32_t filter_C,
          uint32_t filter_H, uint32_t filter_W, int8_t* filter, int32_t* bias,
          uint32_t padding, uint8_t* output, uint32_t scale) {

    /*! <<<========= Implement here =========>>>*/
    uint32_t output_C = filter_N;
    uint32_t output_H = input_H - filter_H + 1 + 2 * padding;
    uint32_t output_W = input_W - filter_W + 1 + 2 * padding;

    for (uint32_t oc = 0; oc < output_C; ++oc) {
        for (uint32_t oh = 0; oh < output_H; ++oh) {
            for (uint32_t ow = 0; ow < output_W; ++ow) {

                int32_t sum = bias[oc];

                for (uint32_t ic = 0; ic < input_C; ++ic) {
                    for (uint32_t fh = 0; fh < filter_H; ++fh) {
                        for (uint32_t fw = 0; fw < filter_W; ++fw) {

                            int32_t ih = oh + fh - padding;
                            int32_t iw = ow + fw - padding;

                            if (ih < 0 || ih >= input_H || iw < 0 || iw >= input_W) continue;

                            uint8_t act_val = activation[ic * input_H * input_W + ih * input_W + iw] + 128;
                            int8_t filt_val = filter[oc * filter_C * filter_H * filter_W +
                                                     ic * filter_H * filter_W +
                                                     fh * filter_W + fw];

                            sum += act_val * filt_val;
                        }
                    }
                }
                output[oc * output_H * output_W + oh * output_W + ow] = requant(relu(sum), scale);
            }
        }
    }
};
                        

void linear_relu(uint32_t input_size, uint32_t output_size, uint8_t* activation,
                 uint8_t* output, int8_t* filter, int32_t* bias,
                 uint32_t scale) {
    /*! <<<========= Implement here =========>>>*/

    for (uint32_t out = 0; out < output_size; out++) {
        int32_t sum = bias[out];
    
        for (uint32_t in = 0; in < input_size; in++) {
            uint8_t act_val = activation[in] + 128;
            int8_t filt_val = filter[out * input_size + in];
            sum += act_val * filt_val;
        }
    
        // 使用巨集處理 ReLU + 量化 + clamp
        output[out] = requant(relu(sum), scale);
    }
};

void linear(uint32_t input_size, uint32_t output_size, uint8_t* activation,
            uint8_t* output, int8_t* filter, int32_t* bias, uint32_t scale) {
    /*! <<<========= Implement here =========>>>*/

    for (uint32_t out = 0; out < output_size; out++) {
        int32_t sum = bias[out];

        for (uint32_t in = 0; in < input_size; in++) {
            uint8_t act_val = activation[in] + 128;
            int8_t filt_val = filter[out * input_size + in];
            sum += act_val * filt_val;
        }

        // 使用巨集進行 quantization（shift + offset + clamp）
        output[out] = requant(sum, scale);
    }
};

void quantize(float* input_in_DRAM, uint8_t* output_in_DRAM, uint32_t size,
              uint32_t scale) {
    float fp_scale = 1;
    for (uint32_t i = 0; i < scale; i++) {
        fp_scale *= 2;
    }
    for (uint32_t i = 0; i < size; i++) {
        float t = input_in_DRAM[i] * fp_scale;
        int32_t temp = (int32_t)t + 128;
        // clamp to 0 ~ 255
        if (temp < 0) {
            output_in_DRAM[i] = 0;
        } else if (temp > 255)
            output_in_DRAM[i] = 255;
        else
            output_in_DRAM[i] = (uint8_t)temp;
    }
};

void dequantize(uint8_t* input_in_DRAM, float* output_in_DRAM, uint32_t size,
                uint32_t scale) {
    float fp_scale = 1;
    for (uint32_t i = 0; i < scale; i++) {
        fp_scale *= 2;
    }
    for (uint32_t i = 0; i < size; i++) {
        float temp = *(input_in_DRAM + i) - 128;
        *(output_in_DRAM + i) = temp / fp_scale;
    }
};
