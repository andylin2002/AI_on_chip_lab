#include "hardware_cpu.h"

#include <stdio.h>
#include <immintrin.h>
#pragma GCC target("avx2")


static inline uint8_t requant_relu(int32_t sum, uint32_t scale) {
    if (sum < 0) sum = 0;
    sum = sum >> scale;
    sum += 128;
    if (sum < 0) sum = 0;
    else if (sum > 255) sum = 255;
    return (uint8_t)sum;
}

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

    uint8_t* conv_output;
    posix_memalign((void**)&conv_output, 32, output_C * conv_output_H * conv_output_W * sizeof(uint8_t));

    // Step 1: Convolution
    for (uint32_t oc = 0; oc < output_C; ++oc) {
        uint32_t oc_base = oc * conv_output_H * conv_output_W;

        for (uint32_t oh = 0; oh < conv_output_H; ++oh) {
            uint32_t oh_base = oh * conv_output_W;

            for (uint32_t ow = 0; ow < conv_output_W; ++ow) {
                int32_t sum = bias[oc];

                for (uint32_t ic = 0; ic < input_C; ++ic) {
                    uint32_t act_base = ic * input_H * input_W;
                    uint32_t filt_base = oc * filter_C * filter_H * filter_W + ic * filter_H * filter_W;

                    for (uint32_t fh = 0; fh < filter_H; ++fh) {
                        for (uint32_t fw = 0; fw < filter_W; ++fw) {
                            int32_t ih = oh + fh - padding;
                            int32_t iw = ow + fw - padding;
                            if (ih < 0 || ih >= input_H || iw < 0 || iw >= input_W) continue;

                            uint8_t act_val = activation[act_base + ih * input_W + iw] + 128;
                            int8_t filt_val = filter[filt_base + fh * filter_W + fw];
                            sum += act_val * filt_val;
                        }
                    }
                }
                conv_output[oc_base + oh_base + ow] = requant_relu(sum, scale);
            }
        }
    }

    // Step 2: MaxPooling (loop unrolled)
    for (uint32_t oc = 0; oc < output_C; ++oc) {
        uint32_t oc_base = oc * conv_output_H * conv_output_W;

        for (uint32_t ph = 0; ph < pooled_H; ++ph) {
            uint32_t ph_base = ph * 2;
            for (uint32_t pw = 0; pw < pooled_W; ++pw) {
                uint32_t pw_base = pw * 2;

                uint8_t max_val = 0;
                for (uint32_t kh = 0; kh < 2; ++kh) {
                    for (uint32_t kw = 0; kw < 2; ++kw) {
                        uint32_t ch = ph_base + kh;
                        uint32_t cw = pw_base + kw;
                        if (ch < conv_output_H && cw < conv_output_W) {
                            uint8_t val = conv_output[oc_base + ch * conv_output_W + cw];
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
        uint32_t conv_base = oc * output_H * output_W;

        for (uint32_t oh = 0; oh < output_H; ++oh) {
            uint32_t oh_base = oh * output_W;

            for (uint32_t ow = 0; ow < output_W; ++ow) {
                int32_t sum = bias[oc];

                for (uint32_t ic = 0; ic < input_C; ++ic) {
                    uint32_t act_base = ic * input_H * input_W;
                    uint32_t filt_base = oc * filter_C * filter_H * filter_W + ic * filter_H * filter_W;

                    for (uint32_t fh = 0; fh < filter_H; ++fh) {
                        for (uint32_t fw = 0; fw < filter_W; ++fw) {
                            int32_t ih = oh + fh - padding;
                            int32_t iw = ow + fw - padding;
                            if (ih < 0 || ih >= input_H || iw < 0 || iw >= input_W) continue;

                            uint8_t act_val = activation[act_base + ih * input_W + iw] + 128;
                            int8_t filt_val = filter[filt_base + fh * filter_W + fw];
                            sum += act_val * filt_val;
                        }
                    }
                }
                output[conv_base + oh_base + ow] = requant_relu(sum, scale);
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
        uint32_t filt_base = out * input_size;

        uint32_t in = 0;
        for (; in <= input_size - 8; in += 8) {  // Unroll x8
            uint8_t act_val0 = activation[in + 0] + 128;
            int8_t filt_val0 = filter[filt_base + in + 0];
            uint8_t act_val1 = activation[in + 1] + 128;
            int8_t filt_val1 = filter[filt_base + in + 1];
            uint8_t act_val2 = activation[in + 2] + 128;
            int8_t filt_val2 = filter[filt_base + in + 2];
            uint8_t act_val3 = activation[in + 3] + 128;
            int8_t filt_val3 = filter[filt_base + in + 3];
            uint8_t act_val4 = activation[in + 4] + 128;
            int8_t filt_val4 = filter[filt_base + in + 4];
            uint8_t act_val5 = activation[in + 5] + 128;
            int8_t filt_val5 = filter[filt_base + in + 5];
            uint8_t act_val6 = activation[in + 6] + 128;
            int8_t filt_val6 = filter[filt_base + in + 6];
            uint8_t act_val7 = activation[in + 7] + 128;
            int8_t filt_val7 = filter[filt_base + in + 7];
            sum += act_val0 * filt_val0;
            sum += act_val1 * filt_val1;
            sum += act_val2 * filt_val2;
            sum += act_val3 * filt_val3;
            sum += act_val4 * filt_val4;
            sum += act_val5 * filt_val5;
            sum += act_val6 * filt_val6;
            sum += act_val7 * filt_val7;
        }
        for (; in < input_size; in++) {
            uint8_t act_val = activation[in] + 128;
            int8_t filt_val = filter[filt_base + in];
            sum += act_val * filt_val;
        }

        output[out] = requant_relu(sum, scale);
    }
};

void linear(uint32_t input_size, uint32_t output_size, uint8_t* activation,
            uint8_t* output, int8_t* filter, int32_t* bias, uint32_t scale) {
    /*! <<<========= Implement here =========>>>*/
    
    for (uint32_t out = 0; out < output_size; out++) {
        int32_t sum = bias[out];
        uint32_t filt_base = out * input_size;

        uint32_t in = 0;
        for (; in <= input_size - 8; in += 8) {  // Unroll x8
            uint8_t act_val0 = activation[in + 0] + 128;
            int8_t filt_val0 = filter[filt_base + in + 0];
            uint8_t act_val1 = activation[in + 1] + 128;
            int8_t filt_val1 = filter[filt_base + in + 1];
            uint8_t act_val2 = activation[in + 2] + 128;
            int8_t filt_val2 = filter[filt_base + in + 2];
            uint8_t act_val3 = activation[in + 3] + 128;
            int8_t filt_val3 = filter[filt_base + in + 3];
            uint8_t act_val4 = activation[in + 4] + 128;
            int8_t filt_val4 = filter[filt_base + in + 4];
            uint8_t act_val5 = activation[in + 5] + 128;
            int8_t filt_val5 = filter[filt_base + in + 5];
            uint8_t act_val6 = activation[in + 6] + 128;
            int8_t filt_val6 = filter[filt_base + in + 6];
            uint8_t act_val7 = activation[in + 7] + 128;
            int8_t filt_val7 = filter[filt_base + in + 7];
            sum += act_val0 * filt_val0;
            sum += act_val1 * filt_val1;
            sum += act_val2 * filt_val2;
            sum += act_val3 * filt_val3;
            sum += act_val4 * filt_val4;
            sum += act_val5 * filt_val5;
            sum += act_val6 * filt_val6;
            sum += act_val7 * filt_val7;
        }
        for (; in < input_size; in++) {
            uint8_t act_val = activation[in] + 128;
            int8_t filt_val = filter[filt_base + in];
            sum += act_val * filt_val;
        }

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