# Lab 4 Homework Template

## PASS Screenshot
### DLA (total 30%)
##### Testbench `dla0` 7.5%

![dla0](/image/dla/dla0.png)

##### Testbench `dla1` 7.5%

![dla1](/image/dla/dla1.png)

##### Testbench `dla2` 7.5%

![dla2](/image/dla/dla2.png)

##### Testbench `dla3` 7.5%

![dla3](/image/dla/dla3.png)

### CPU (total 60%)
Each `original version` operation contributes **7.5** points to the overall score.
Each `Improved version` operation is based on **the degree of cycle reduction**, with a full score of 7.5 points.
Please refer to the section below for detailed evaluation criteria.
##### `qconv2d_relu_maxpool_cpu`
**Original**

![qconv2d_relu_maxpool_cpu_original](/image/cpu/qconv2d_relu_maxpool_cpu_original.png)

**Improve**

![qconv2d_relu_maxpool_cpu_improve](/image/cpu/qconv2d_relu_maxpool_cpu_improve.png)

##### `qconv2d_relu_cpu`
**Original**

![qconv2d_relu_cpu_original](/image/cpu/qconv2d_relu_cpu_original.png)

**Improve**

![qconv2d_relu_cpu_improve](/image/cpu/qconv2d_relu_cpu_improve.png)

##### `qlinear_relu_cpu`
**Original**

![qlinear_relu_cpu_original](/image/cpu/qlinear_relu_cpu_original.png)

**Improve**

![qlinear_relu_cpu_improve](/image/cpu/qlinear_relu_cpu_improve.png)

##### `qlinear_cpu`
**Original**

![qlinear_cpu_original](/image/cpu/qlinear_cpu_original.png)

**Improve**

![qlinear_cpu_improve](/image/cpu/qlinear_cpu_improve.png)

## Performance in CPU
Please fill in the number of execution cycles and the results from the Valgrind analysis.
| Function     |            D refs      |        D1 miss      |   Cycle (roughly), depend on server status  |
|------------------|--------------------|---------------------|-----------|
|`CONV_original`         |    2,787,219,324     |       22,258     |     1084442593     |
|`CONV_improve`          |    2,617,578,422     |      22,273      |      1030487295    |
|`CONV_MAX_original`     |    2,787,961,368     |      23,308      |     1115912217     |
|`CONV_MAX_improve`      |    2,618,310,280     |      23,332      |     998486133     |
|`LINEAR_original`       |    16,827,993     |      18,469      |     17184322     |
|`LINEAR_improve`        |    13,028,521     |      18,487      |     5551538     |
|`LINEAR_RELU_original`  |    16,828,515     |      18,469      |     17375971     |
|`LINEAR_RELU_improve`   |    13,031,216     |      18,483      |     5544383     |

**Scoring Criteria for every improved operation:**

| Cycles reduced ratio  | score | Note                  |
| -------------------------------- | ----- | --------------------- |
| <20%                             | 2.5%   | Basic implement score |
| 20%                              | 3.5%   |                   |
| 30%                              | 5%   |                   |
| 40%                              | 6.5%   |                   |
| 50%                              | 7.5%   |                   |

Cycle Reduction Ratio, defined as:
$$
\frac{\text{Cycle}_{\text{original}} - \text{Cycle}_{\text{improved}}}{\text{Cycle}_{\text{original}}}
$$

:::info
**❗Additional information:**
Since the number of D refs and D1 misses does not vary with the server's state, these values will be used as a reference during grading. The cycle count, however, will be evaluated with a more lenient standard.
:::


## How to improve performance in CPU 10%
:::info
Explain your method.
:::
\
　　我在linear、linear_relu函式中使用了 Loop Unrolling 技術，經過展開後，改為每次迴圈處理八筆資料，透過減少迴圈的迭代次數，顯著降低了迴圈控制指令的開銷，並增加了指令級並行性的潛力，使得cpu在每個時鐘週期內可以並行執行更多獨立的乘法和加法運算，達到提升線性層的計算throughput。\
　　另外在每個函式中也使用到Loop-Invariant Code Motion避免重複計算offset位置，並且在conv_maxpooling函式中使用posix_memalign(32, ...)確保中間卷積結果對齊。


## Feedback bonus 10%
　　學到很多關於device driver的知識，了解到CPU是如何跟周邊的設備做溝通的，以及上層應用程式是如何順利地控制和使用硬體資源。也接觸到許多效能測量工具（如：Valgrind, Cachegrind），透過這些工具得以依照硬體加速器的運行情況評估整體系統效能，受益良多。
