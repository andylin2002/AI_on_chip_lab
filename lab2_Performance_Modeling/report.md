# Lab 2 Homework Template

## Workload Analysis (10%)

### 1. Model Architecture

我使用的是基於VGG模型架構的類神經網路，由五個卷積區塊所組成，其中包含卷積層、批次正規化層、ReLU激活函數及部分的最大池化層，最後接上三層的全連接層。

### 2. Profiling Results

![profiling_result](figure/profiling_result.png)

### 3. Analysis and Comparison

量化後的模型（3.35MB）大小比起量化前的模型大小（13.07MB）有顯著的下降，節省了原本74%左右的空間。從CPU total欄位中發現量化前後的推論時間（6.934 ms / 3.330 ms = 2.08）有超過兩倍以上的速度。另外從CPU Mem欄位也可以得知量化後的CPU記憶體使用量同樣大幅降低，強化了模型在記憶體受限環境下的可用性。


## Analytical Model (15%)

### 1. GLB Usage

The memory requirements for GLB are determined by the number of data elements processed during a single processing pass, which includes the input feature map (8-bit elements per pixel), filter weights (8-bit elements per filter), biases (32-bit elements per filter), and partial sums (32-bit elements per pixel).

#### Ifmap GLB Usage

$$
\text{GLB usage of ifmap} = n \times qr \times (U(e-1) + R) \times W \times 1 ~ \text{byte}
$$

#### Filter GLB Usage

$$
\text{GLB usage of filter} = m \times p \times t \times (R \times S) \times 1\ \text{byte}
$$

#### Bias GLB Usage

$$
\text{GLB usage of bias} = pt \times 4\ \text{byte}
$$

#### Psum & Ofmap GLB Usage

$$
\text{GLB usage of psum} = m \times e \times F \times 4\ \text{byte}
$$

Note: The ofmap and psum will share space in the GLB.

#### Validation

$$
\text{Valid}(\text{HardwareParam}, \text{MappingParam}) = 
\begin{cases}
1,\text{ if } \begin{cases}
p \times q \leq \frac{\text{filter\_spad\_size}}{S} \\
e \in \{x\ |\ x | \text{pe\_array\_w}\ or\ \text{floor}(\frac{\text{pe\_array\_w}}{2}) \} \\
r \times t \leq \frac{\text{pe\_array\_h} \times \text{pe\_array\_w}}{R \times e} \\
m\ \text{mod}\ p = 0
\end{cases}
\\
0,\ \ \text{otherwise}
\end{cases}
$$

### 2. DRAM Access (Data Transfer between DRAM and GLB)

The data used by a single processing pass is only loaded from DRAM into GLB once and written back to DRAM once, so the total number of accesses to DRAM can be calculated by dividing the size of the entire layer by the amount of data processed per pass.

#### Ifmap DRAM Access

$$
\text{DRAM reads for ifmap} =
\overbrace{
    \left\lceil\frac{M}{m}\right\rceil
}^\text{refetch DRAM} \times
\overbrace{
    \left\lceil\frac{E}{e}\right\rceil \times
    \left\lceil\frac{N}{n}\right\rceil \times
    \left\lceil\frac{C}{qr}\right\rceil
}^\text{num of tiles} \times
\overbrace{
    n \times qr \times (U(e-1) + R) \times W \times 1 \text{byte}
}^\text{tile size}
$$

#### Filter DRAM Access

$$
\text{DRAM reads for filter} =
\overbrace{\left\lceil\frac{E}{e}\right\rceil \times \left\lceil\frac{N}{n}\right\rceil}^\text{refetch DRAM}
\times
\overbrace{
\left\lceil\frac{M}{m}\right\rceil \times
\left\lceil\frac{C}{qr}\right\rceil
}^\text{num of tiles} \times
\overbrace{m \times qr \times R \times S \times 1\text{bytes}}^\text{tile size}
$$

#### Bias DRAM Access

$$
\text{DRAM reads for bias} =
\overbrace{
\left\lceil\frac{E}{e}\right\rceil \times
\left\lceil\frac{N}{n}\right\rceil
}^\text{refetch DRAM} \times 
\overbrace{
\left\lceil\frac{M}{m}\right\rceil
}^\text{num of tiles} \times
\overbrace{m \times \text{4bytes}}^\text{tile size}
$$

#### Ofmap DRAM Access

$$
\text{DRAM writes for ofmap} =
\overbrace{\left\lceil\frac{M}{m}\right\rceil \times \left\lceil\frac{E}{e}\right\rceil \times \left\lceil\frac{N}{n}\right\rceil}^\text{num of tiles} \times
\overbrace{m \times e \times F \times 1\text{bytes}}^\text{tile size}

$$

### 3. GLB Access (Data Transfer between GLB and Spads)

#### Ifmap GLB Access

$$
\text{GLB reads for ifmap} =
\overbrace{
    \left\lceil\frac{M}{m}\right\rceil
}^\text{refetch DRAM} \times
\overbrace{
    \left\lceil\frac{E}{e}\right\rceil \times
    \left\lceil\frac{N}{n}\right\rceil \times
    \left\lceil\frac{C}{qr}\right\rceil
}^\text{num of tiles} \times
\overbrace{
    \left\lceil\frac{m}{pt}\right\rceil
}^\text{reuse in GLB} \times
\overbrace{
    n \times qr \times (U(e-1) + R) \times W \times 1 \text{byte}
}^\text{tile size}
$$

#### Filter GLB Access

$$
\text{GLB reads for filter} =
\overbrace{\left\lceil\frac{E}{e}\right\rceil \times \left\lceil\frac{N}{n}\right\rceil}^\text{refetch DRAM} \times
\overbrace{
\left\lceil\frac{M}{m}\right\rceil \times
\left\lceil\frac{C}{qr}\right\rceil
}^\text{num of tiles} \times
\overbrace{
\left\lceil\frac{m}{pt}\right\rceil
}^\text{reuse in GLB} \times
\overbrace{pt \times qr \times R \times S \times 1\text{bytes}}^\text{tile size}
$$

#### Bias GLB Access

$$
\text{GLB reads for bias} =
\overbrace{\left\lceil\frac{E}{e}\right\rceil \times \left\lceil\frac{N}{n}\right\rceil}^\text{refetch DRAM} \times
\overbrace{\left\lceil\frac{M}{m}\right\rceil}^\text{num of tiles} \times
\overbrace{
    \left\lceil\frac{m}{pt}\right\rceil
}^\text{reuse in GLB} \times
\overbrace{pt \times \text{4bytes}}^\text{tile size}
$$

#### Psum GLB Access for Conv2D

$$
\text{GLB reads for psum} =
\overbrace{
\left\lceil\frac{N}{n}\right\rceil \times
\left\lceil\frac{E}{e}\right\rceil \times
\left\lceil\frac{C}{qr}\right\rceil \times
\left\lceil\frac{M}{m}\right\rceil \times
\left\lceil\frac{m}{pt}\right\rceil
}^\text{num of tiles}\times
\overbrace{
    n \times e \times pt \times F \times 4\text{bytes}
}^\text{tile size}
$$

$$
\begin{align*}
\text{GLB writes for psum} &=
\overbrace{
\left\lceil\frac{N}{n}\right\rceil \times
\left\lceil\frac{E}{e}\right\rceil \times
\left\lceil\frac{C}{qr}\right\rceil \times
\left\lceil\frac{M}{m}\right\rceil \times
\left\lceil\frac{m}{pt}\right\rceil
}^\text{num of tiles}\times
\overbrace{
    n \times e \times pt \times F \times 4\text{bytes}
}^\text{tile size}\\
&+\left\lceil\frac{N}{n}\right\rceil \times \left\lceil\frac{E}{e}\right\rceil \times \left\lceil\frac{M}{m}\right\rceil \times n \times e \times m \times F \times 1\text{bytes}
\end{align*}
$$

#### Psum GLB Access for Requant, ReLU, and MaxPool

$$
\text{GLB reads for psum} =
\overbrace{
\left\lceil\frac{N}{n}\right\rceil \times
\left\lceil\frac{E}{e}\right\rceil \times
\left\lceil\frac{C}{qr}\right\rceil \times
\left\lceil\frac{M}{m}\right\rceil \times
\left\lceil\frac{m}{pt}\right\rceil
}^\text{num of tiles}\times
\overbrace{
    n \times e \times pt \times F \times 4\text{bytes}
}^\text{tile size}
$$

$$
\begin{align*}
\text{GLB writes for ofmap} &=
\overbrace{
\left\lceil\frac{N}{n}\right\rceil \times
\left\lceil\frac{E}{e}\right\rceil \times
\left\lceil\frac{C}{qr}\right\rceil \times
\left\lceil\frac{M}{m}\right\rceil \times
\left\lceil\frac{m}{pt}\right\rceil
}^\text{num of tiles}\times
\overbrace{
    n \times e \times pt \times F \times 4\text{bytes}
}^\text{tile size}\\
&+ \frac{\left\lceil\frac{N}{n}\right\rceil \times \left\lceil\frac{E}{e}\right\rceil \times \left\lceil\frac{M}{m}\right\rceil \times n \times e \times m \times F \times 1\text{bytes}}{2^2}
\end{align*}
$$

### 4. MACs

The number of MACs (Multiply-Accumulate operations) required for a Convolutional layer depends only on its shape.

$$
\text{MACs} = N \times M \times E \times F \times C \times R \times S
$$

### 5. Latency

$$
\begin{align*}
\text{latency}
&= \text{number of DRAM accesses} \times \text{DRAM access time per element}\ /\ \text{Bus Bandwidth} \\
&+ \text{number of GLB accesses} \times \text{SRAM access time per element}\ /\ \text{Bus Bandwidth} \\
&+ \text{PE array compute time} \\
&+ \text{ofmap size} \times \text{PPU compute time per element}
\end{align*}
$$

Note that the computation time of the PE array overlaps with the GLB access time, but the exact proportion is difficult to estimate and is hence ignored for now. The compute latency of the Post-Processing Unit (PPU) can be conservatively assumed as

$$
\text{PPU compute time per element} =
\begin{cases}
    5 \text{ cycles, if MaxPool} \\
    1 \text{ cycle, otherwise}
\end{cases}
$$

### 6. Engery and Power Consumption

$$
A_\text{DRAM} = \text{Total DRAM access} \\
A_\text{GLB} = \text{Total GLB access}
$$

$$
\begin{align*}
E &= E_\text{compute} + E_\text{memory} + (P_\text{leakage}  \times T) \\
&= (\text{MACs} \times 2 \text{ μJ}) + (A_\text{DRAM} \times 200 \text{ μJ}) + (A_\text{GLB} \times 10 \text{ μJ}) + (50 \text{ μW} \times \frac{T_\text{cycles}}{200 \text{ MHz}})
\end{align*} 
$$

$$
\begin{align*}
P &= \frac{E_\text{compute} + E_\text{memory}}{T} + P_\text{leakage} \\
&= \frac{200 \text{ MHz}}{T_\text{cycles}} \times [(\text{MACs} \times 2 \text{ μJ}) + (A_\text{DRAM} \times 200 \text{ μJ}) + (A_\text{GLB} \times 10 \text{ μJ})] + 50 \text{ μW}
\end{align*}
$$

## Roofline Model (10%)

### 1. Operational Intensity of Conv2D

Derive the operational intensity of the 2D convolution kernel using the notation from the Eyeriss paper. Then, estimate its complexity with Big-O notation.

$$
I_\text{conv} = \frac{N \times M \times E \times F \times C \times R \times S}{\underbrace{N \times C \times H \times W \times 1\text{bytes}}_{\text{ifmap}}\ + \ \underbrace{M \times C \times R \times S \times 1\text{bytes}}_{\text{filter}}\ + \ \underbrace{N \times M \times E \times F \times 4\text{bytes}}_{\text{ofmap}}} = O(C)
$$
根據提示：H, W與E, F大小相似、R, S遠小於其他項，分子主要項為$N \times M \times E \times F \times C$，分母主要項為$4 \times N \times M \times E \times F$，所以結果為$O(C)$

### 2. Roofline Model of Conv2D

Given a Conv2D kernel with the following size:

| N   | M   | C   | H/W | R/S | E/F | P (padding) | U (stride) |
| --- | --- | --- | --- | --- | --- | ----------- | ---------- |
| 1   | 64  | 3   | 32  | 3   | 32  | 1           | 1          |

On a hardware which provides peak performance **48 MACs/cycle** and **peak bandwidth 4 byte/cycle**, the roofline model are shown below:

![roofline_picture](figure/conv2d_kernel.png)

This Conv2D kernel is **Memory**-bound.

## Design Space Exploration (20%)

### 1. Optimal Mapping Parameters

conv0:

|     | $pe\_array\_h$ | $pe\_array\_w$ | $m$ | $n$ | $e$ | $p$ | $q$ | $r$ | $t$ |  Latency  | Memory Access | Memory Usage |
| --- |:------------:|:------------:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---------:|:-------------:| ------------:|
| #1  |      6       |      8       |  1  |  1  |  3  |  1  |  1  |  1  |  4  |4.06976e+06 |    327168     |     756      |
| #2  |      6       |      4       |  1  |  1  |  2  |  1  |  1  |  1  |  4  |4.29338e+06 |    441344     |     436      |
| #3  |      6       |      6       |  1  |  1  |  4  |  1  |  1  |  1  |  4  |4.26357e+06 |    376640     |     596      |

![](/figure/[3,%206,%209][2,%204,%206,%208].png)

conv1:

|     | $pe\_array\_h$ | $pe\_array\_w$ | $m$ | $n$ | $e$ | $p$ | $q$ | $r$ | $t$ |  Latency  | Memory Access | Memory Usage |
| --- |:------------:|:------------:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---------:|:-------------:| ------------:|
| #1  |      6       |      6       |  1  |  1  |  3  |  1  |  1  |  1  |  4  |6.25052e+07|  2.64806e+06  |     812      |
| #2  |      6       |      6       |  2  |  1  |  3  |  2  |  1  |  1  |  4  |6.42255e+07|   3.6311e+06  |     568     |
| #3  |      6       |      6       |  3  |  1  |  3  |  3  |  1  |  1  |  4  |6.93865e+07|  6.58022e+06  |     324      |

conv2:

|     | $pe\_array\_h$ | $pe\_array\_w$ | $m$ | $n$ | $e$ | $p$ | $q$ | $r$ | $t$ |  Latency  | Memory Access | Memory Usage |
| --- |:------------:|:------------:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---------:|:-------------:| ------------:|
| #1  |      6       |      6       |  1  |  1  |  3  |  1  |  1  |  1  |  4  |9.66532e+07|  4.97203e+06  |     484      |
| #2  |      6       |      6       |  2  |  1  |  3  |  2  |  1  |  1  |  4  |9.92337e+07|  6.44659e+06  |     336      |
| #3  |      6       |      6       |  3  |  1  |  3  |  3  |  1  |  1  |  4  |1.06975e+08|  1.08703e+07  |     188      |

conv3:

|     | $pe\_array\_h$ | $pe\_array\_w$ | $m$ | $n$ | $e$ | $p$ | $q$ | $r$ | $t$ |  Latency  | Memory Access | Memory Usage |
| --- |:------------:|:------------:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---------:|:-------------:| ------------:|
| #1  |      6       |      6       |  4  |  1  |  3  |  4  |  1  |  1  |  4  |1.27092e+08|  5.62483e+06  |     632      |
| #2  |      6       |      6       |  2  |  1  |  3  |  2  |  1  |  1  |  4  |1.32253e+08|  8.57395e+06  |     336      |
| #3  |      6       |      6       |  1  |  1  |  3  |  1  |  1  |  1  |  4  |1.42575e+08|  1.44722e+07  |     188      |

conv4:

|     | $pe\_array\_h$ | $pe\_array\_w$ | $m$ | $n$ | $e$ | $p$ | $q$ | $r$ | $t$ |  Latency  | Memory Access | Memory Usage |
| --- |:------------:|:------------:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---------:|:-------------:| ------------:|
| #1  |      6       |      6       |  4  |  1  |  3  |  4  |  1  |  1  |  4  |8.47889e+07|  3.74323e+06  |     632      |
| #2  |      6       |      6       |  2  |  1  |  3  |  2  |  1  |  1  |  4  |8.82295e+07|  5.70931e+06  |     336      |
| #3  |      6       |      6       |  1  |  1  |  3  |  1  |  1  |  1  |  4  |9.51108e+07|  9.64147e+06  |     188      |


### 2. Algorithm for Design Point Evaluation

Explain how you decide the optimal set of mapping parameters for the VGG-8 model running on Eyeriss DLA. Both Chinese and English are available.

* OI score

$$
\text{OI\_critical} = \frac{\text{peak\_performance}}{\text{peak\_bandwidth}}
$$

$$
\text{OI\_score} = -|\text{Operational\_intensity - OI\_critical}|
$$

為了讓卷積層的OI與roofline的折點越接近越好，需要計算與OI critical的距離，若是離折點正方向過遠表示受到運算資源的限制；若是離折點負方向過遠表示受到記憶體資源的限制。

* Performance

$$
\text{Performance} = \frac{\text{macs}}{\text{latency}}
$$

單位時間內能夠處理越多次的運算代表著模型的吞吐量較高，因為直接影響著整體的推論速度，所以我認為是加速器設計中重要的一項參考值。

* DRAM Efficiency

$$
\text{dram\_efficiency} = -\text{dram\_access}
$$

以上考慮DRAM的訪問次數，外部記憶體的每一次存取都會消耗大量的能量，若是推論時間在可接受的範圍內，那麼再來需要考量如何最小化DRAM的存取，所以dram_access越大，表示需要訪問DRAM的次數越多，效能也就越差。

* GLB Efficiency

$$
\text{glb\_efficiency} = -\text{glb\_access}
$$

和DRAM的想法相似，只不過GLB是在晶片內，因此訪問一次記憶體所造成的時間與功耗成本沒有DRAM來得嚴重。

* Resource Utilization

$$
\text{utilization} = \frac{\text{macs}}{\text{peak\_performance} \times \text{latency}}
$$

考量到PE array會因為特徵圖的0而造成閒置不運算，如何讓PE的使用率最大化是AI加速重要的關鍵之一，因此期待越多PE組成的PE array能夠執行的macs數會越大，而在這裡peak_performance即代表PE array的大小（最大理論效能）。

### 3. Search Space Expansion for Hardware Configuration

![](/figure/[6][8].png)

![](/figure/[3,%206][4,%206,%208].png)

1. 改變PE array大小的理由 \
從上圖能夠發現大部分的卷積層都處於compute bound，我希望找到落在roofline折點的硬體結構，而在實作後了解到PE array只要比6:8高一點就會從compute bound變成memory bound，而卷積層的operational intensity會隨著硬體結構改變，因此我選擇的高度為,3 6，與寬度4, 6, 8，從下圖的roofline可以明顯看到卷積層的線與折點靠近。

2. 以實際數據顯示如何減輕效能瓶頸
$$
\text{OI\_distance} = |\text{Operational\_intensity - OI\_critical}|
$$
修改前後各卷積層與折點的距離：
| name | Before peak performance | Before peak bandwidth | Before OI distance | After peak performance | After peak bandwidth | After OI distance |
| ---- |:------------------:|:-----------------:|:-----------------:|:-----------------:|:-----------------:|:-----------------:|
|conv0 | 48 | 4 | $\|\frac{48}{4} - 16.6957\| = 4.6957$ | 24 | 4 | $\|\frac{24}{4} - 4.00928\| = 1.99072$ |
|conv1 | 48 | 4 | $\|\frac{48}{4} - 13.9425\| = 1.9425$ | 36 | 4 | $\|\frac{36}{4} - 10.6914\| = 1.6914$ |
|conv2 | 48 | 4 | $\|\frac{48}{4} - 11.4342\| = 0.5658$ | 36 | 4 | $\|\frac{36}{4} - 8.54124\| = 0.45876$ |
|conv3 | 48 | 4 | $\|\frac{48}{4} - 13.6533\| = 1.6533$ | 36 | 4 | $\|\frac{36}{4} - 10.0666\| = 1.0666$ |
|conv4 | 48 | 4 | $\|\frac{48}{4} - 13.6837\| = 1.6837$ | 36 | 4 | $\|\frac{36}{4} - 10.0845\| = 1.0845$ |

以上皆是採取Optimal Mapping Parameters的硬體架構，根據數據能夠發現各層卷積層的OI皆向折點靠近，表示減輕了運算資源或是記憶體資源的瓶頸。

## Feedback (Bonus 10%)
希望如果講義或是程式碼有做更改的部分，能夠請助教都發在Discord公告讓學生知道有做修改，因為我習慣提早做作業，但時常是過了一陣子上Discord或是回頭翻講義才發現有地方做修改了，即時通知較能夠幫助我掌握作業進度，謝謝！