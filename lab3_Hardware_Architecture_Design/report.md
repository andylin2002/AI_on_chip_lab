# Lab 3 Report

## Lab Design Description (40%)
Scores will be assigned based on the level of detail and the logical soundness of your description.
Each section should ideally include a block diagram to explain the module.

### Explain how you implement PE
> Explain how you handle the computation of the zero point of dequantization.

\
　　量化時是將原本的值拆分成scale與zero point兩個部分，輸入值（x）的量化方式是將其除以scale、加上128後選擇0~255範圍內的值；權重（w）的量化方式是將其除以scale並選擇-128~127範圍內的值；偏移量（b）的量化方式是將其除以輸入值與權重各自的scale，再選擇$[-2^{31}, 2^{31}]$範圍內的值．；最後，輸出（y）的量化方式是將其除以scale後加上128後選擇0~255範圍內的值。\
　　為了讓PE收到量化後的輸入值、權重以及偏移量後可以直接計算，因此我們將各自的scale都提出、直接用量化的值進行計算後得到量化後的輸出值，不過需要注意的是輸入值與輸出值的量化方式牽扯到減去128的操作，因此需要對此做計算上的調整。由於對於硬體來說減法需要加法器、建立進位路徑，不但增加邏輯資源，也帶來延遲，所以相較之下，如果zero point是128，我們可以使用XOR 128的方式取代加減法，效果等同於加減 128，僅需簡單的逐位異或邏輯，延遲極低、面積小、耗能少，不僅提升效能，也讓硬體設計更簡潔高效。

### Explain how you implement PE array
> Including network (GIN/GON/LN) and multicast controller (MC)

\
　　PE array由3條GIN、1條GON和$6 \times 8$個PE組成，其中每個GIN的結構都是由1條Y-BUS和6條X-BUS組成，Y-BUS上有6個MC、每一條X-BUS上有8個MC，LN在實作上是以訊號輸入的方式來決定哪些線路關閉哪些開啟。\
　　在傳送資料之前會有部署ID的階段，同時透過scan chain的方式依序傳遞，直到每個MC拿到屬於自己的ID，不管是Y-BUS還是X-BUS都是使用一條線路透過時序完成傳遞。\
　　GIN模組負責將GLB上的資料依照tag傳遞給需要該資料的PE們，資料首先會先比較Y-tag與Y-ID是否一致，相同的話才會讓資料以valid的形式進入對應的X-BUS，再進行X-tag與X-ID的比較，確定都是一致以後才會將運算資源成功傳給該PE。\
　　GIN_BUS模組負責管理自己底下的MC，並且重要的是需要當自己底下「該拿到資料的PE」都ready後才能觸發條件將整條output ready拉高，避免漏掉部分PE的ready請求。\
　　MC模組負責的任務除了完成ID的傳遞以外，就是需要將tag跟ID做比較，只有當X, Y都一致才能讓BUS與PE之間互通。\
　　在一次的運算中PE array不只計算一個q數量通道時，會需要將不同PE的opsum累加起來當作本次運算的opsum，這時就需要LN完成垂直方向的資料傳遞，所以需要藉由LN_config_in來判斷每個PE（除了第0列）ipsum的來源是要從外界來還是由上面PE算完的opsum作為資料。\
　　GON模組是負責將PE array算出來的輸出送回GLB，根據 tag_X 和 tag_Y 標籤來確定每個 PE 的 opsum 資料應該存放的位置，確保每個 PE 的資料被依序送回GLB。

### Explain how you implement PPU
> Explain how you handle the computation of the zero point of requantization 

\
　　首先，PPU接收到的是32bit的PE量化後運算結果，需要透過post_quant將結果除以2的scale factor次方，先前的lab選擇使用2的冪次方作為量化的標準就是為了在這裡發揮作用，我們可以直接透過bitwise的運算右移scale factor次來達到同樣的效果。\
　　接著，因為後面需要取0~7個bit並xor 128（等同於加128）來作為最後得到的量化結果，所以在取出最後8個bit以及xor前需要先判斷這個值（offset_result）：如果offset_result小於0有兩種狀況，一是shift前小於0，代表這筆資料小於0，輸出必須clamp成0；二是shift前大於0，代表這筆資料是正的且大於255，才有可能在shift後第7個位置出現1，輸出必須clamp成255。\
　　最後，如果offset_result大於128，表示後面取成int8後，xor 128會超過255（變成負的），所以必須讓輸出clamp成255，都判斷完成後才xor 128、將輸出回傳給PPU。

> Explain the order of 3 component(PostQuant, MaxPool, ReLU) and the reason why you design like that.

\
　　為了讓後續的操作都能夠更快速（Maxpool、ReLU），所以post_quant需要優先處理，且不管是否要maxpooling，最後都需要經過ReLU將輸出維持在大於等於零的值，因此順序必須是post_quant, maxpool, relu。\
　　以下是如何設計PPU詳細說明：\
一、post_quant\
　　將輸入值透過縮放因子scaling_factor進行處理，把數據縮小到在8-bit的範圍內，透過對有符號數xor來實現+128，不過在進行操作前有先判斷是否會在平疑或+128後超過[0, 255]區間，確保輸出值合理。\
二、MaxPool\
　　如果需要執行maxpooling運算，則會用5拍的時間完成，前4拍會依序收到資料，並且同時保留最大的資料，在第4拍決定最大值、在第5拍將最大值送出，完成Maxpooling任務。\
三、relu\
　　當relu_sel = 1選擇maxpooling後的結果；當relu_sel = 0選擇quantize後沒有maxpooling的結果，在relu_en拉高時將選擇的結果送到實例化的relu中計算，算出輸出值。

### Result

| Component | Pass (Y/N) |
|:---------:|:----------:|
|    PE     |      Y     |
| PE array  |      Y     |
|    PPU    |      Y     |


## Question (50%)

### Question 1 (20%)

Explain how data reuse is achieved in the design presented in the Eyeriss paper.

\
　　data reuse可以分成Spatial data reuse和Temporal data reuse兩種，以下是這兩種技術分別使用到的地方：
* Spatial data reuse
    * filter\
    透過PE array以及建立在他們之間的NoC，GLB能夠一次將要計算的filter同步多播給不同的PE，使得要用同一個filter與不同channel計算的過程能夠同步計算（一次計算r個channel），filter在空間上達到了資料重用。
    * ifmap\
    一樣是藉由NoC，同一筆ifmap的資料能夠在一次GLB運送到PE array後同步與t個不同的filter做運算（並且在每一個PE中與p個不同的channel做運算），在空間中重用了t次。
* Temporal data reuse
    * filter\
    因為Eyeriss使用row stationary，所以filter載入到PE後是透過ifmap的資料更新來運算，這樣的好處是filter只需要在每次卷積前載入一次即可，資料可以被重用F次。
    * ifmap\
    透過Silding Window的方式，以$3 \times 3$的卷積為例，每一次卷積算完後，ifmap只需要再載入一個column的資料即可進行下一次的卷積計算，每一個column資料被重用了3次。
    * psum\
    最後，為了避免每一個PE算完後得到的partial sum都存回GLB，之後還要把資料拿出來，Eyeriss決定觀察在當次PE array的計算中就能夠先相加的psum，將他們垂直擺放後利用NoC將其串連，把當次能夠相加的psum做相加後再放回GLB。
### Question 2 (10%)

Compute a `16×16` Conv2D operation, given the following configuration
- Kernel size: `3×3`
- Stride: `1`
- Padding: `1`
- Global Buffer (GLB) size: `128 KB`
- Mapping parameters:
    - `p = 4`
    - `q = 4`
    - `r = 1`
    - `t = 2`
    - `e = 8`

Determine the value of the mapping parameter `m`

**Please include the calculation process.**
$$
\begin{align*}
\text{ifmap usage} &= 1 * (q * r) * (e + R - 1) * (F + R - 1) * 1 \text{byte} = 1 * 4 * 10 * 18 = 720 \\
\text{filter usage} &= (p * t) * (q * r) * R * S * 1 \text{byte} = 8 * 4 * 3 * 3 = 288\\
\text{bias usage} &= (p * t) * 4 \text{byte} = 8 * 4 = 32\\
\text{opsum usage} &= 1 * m * e * F * 4\text{byte} = m * 8 * 16 * 4 = 512 * m\\
\text{GLB total size} &\leq \text{ifmap usage} + \text{filter usage} + \text{bias usage} + \text{opsum usage}
\end{align*}
$$
以上的不等式套入真實數字後可以得到：
$$
128 * 1024 \leq 720 + 288 + 32 + 512 * m
$$
目標是要讓m越大越好且m必須是正整數，所以$m = 253$。

### Question3 (10%)
In the testbench, explain how to compute the multicast controller’s ID (`X_ID`, `Y_ID`) and the data tags (`tag_X`, `tag_Y`) based on the mapping parameters and shape parameters.

\
　　以下分成filter, ifmap, ipsum, opsum四個部分說明Tag是如何被計算出來：\
一、filter\
```filter_tag_X = count_filter_row + FILT_ROW * (count_t_W)```\
```filter_tag_Y = count_r + count_t_H```\
* count_filter_row: 表示目前發送的filter資料是在第幾列(0~FILT_ROW - 1)
* count_t_W: 表示一個tile有多寬
* count_r: r是一次processing pass中會計算多少組q個input channal，此參數紀錄目前算到第幾組
* count_t_H: 表示一個tile有多高

\
　　filter_tag_X 結合了 filter 核內的垂直列位置以及在輸出寬度方向上 tile 的垂直偏移量，也就是算出這筆filter資料在一次processing pass中在展開的filter圖中的哪一列；filter_tag_Y 結合了通道分組索引和輸出高度方向的 tile 索引，唯一地標識該 filter 權重在通道分組和輸出高度 tile 空間中的垂直行位置。

二、ifmap\
```ifmap_tag_X = count_ifmap_row```\
```ifmap_tag_Y = count_r```\
* count_ifmap_row: 表示目前計算到第幾列
* count_r: r是一次processing pass中會計算多少組q個input channal，此參數紀錄目前算到第幾組

\
　　ifmap_tag_X 代表目前輸入特徵圖資料在原始 ifmap 中的列位置；ifmap_tag_Y 代表目前輸入特徵圖資料所屬的input channal分組索引

三、ipsum\
```ipsum_tag_X = count_ipsum_row + e * count_t_W```\
```ipsum_tag_Y = count_t_H```\
* count_ipsum_row: 表示目前計算到第幾列
* e: 輸出列數
* count_t_W: 表示一個tile有多寬
* count_t_H: 表示一個tile有多高

\
　　ipsum_tag_X 的計算之所以是 count_ipsum_row + e * count_t_W，是因為ipsum的結果需要在輸出寬度方向上進行拼接。count_ipsum_row 表示目前 ipsum 在一個輸出高度 tile 內的列位置。因為輸出寬度被劃分為多個 tile，每個 tile 的寬度是 count_t_W，而每個寬度 tile 會產生 e 列的 ipsum 結果，所以e * count_t_W 是用來計算目前寬度 tile 的起始列在整個輸出寬度空間中的偏移量，將其與 tile 內的列索引 count_ipsum_row 相加，就能唯一地代表該 ipsum 在最終輸出寬度空間中的列位置；ipsum_tag_Y 表示ipsum 所屬的輸出高度 tile 的索引，因為ipsum需要被累加起來、同高度（count_t_H）會加在一起，所以用count_t_H來表示

四、opsum\
```opsum_tag_X = count_ofmap_row + e * count_t_W```\
```opsum_tag_Y = count_t_H```\
* count_ofmap_row: 表示目前計算到第幾列
* e: 輸出列數
* count_t_W: 表示一個tile有多寬
* count_t_H: 表示一個tile有多高

\
　　opsum_tag_X 的計算方式與 ipsum_tag_X 相同，因為輸出寬度被劃分為多個 tile，每個 tile 寬度為 count_t_W，且每個寬度 tile 貢獻 e 列的輸出，所以 e * count_t_W 計算了目前寬度 tile 在整體輸出寬度空間中的起始列偏移量，再與 count_ofmap_row 加起來後，就能得到該 opsum 資料在最終輸出特徵圖的列位置

\
　　以下分成filter, ifmap, ipsum, opsum四個部分說明ID是如何透過mapping parameter設計的：\

一、ifmap\
　　首先需要先從ifmap開始，r是決定一次的processing pass中會需要計算幾組input channal，如果r=1則表示計算同一組channal，Y_ID全部設成0，r=2表示需要將PE array前三列的Y_ID設成0、後三列的Y_ID設成1以區分不同channal。而X_ID則需要透過t來決定，因為t表示的是要在一次processing pass中計算幾組filter，因此以Y_ID代表同一組channal來說，若是r * t = 4則表示需要將X_ID切半來與filter做運算。

二、filter\
　　討論完ifmap接著是看filter的ID配置，filter的ID會隨著r跟t的不同有不同的擺放方式，t的數量決定了我需要對一個input channal操作t組的filter乘加法運算，因為一次必須要載入FILT_S = 3高度的值，所以如果r = 2且t = 2的話就必須垂直方向將X_ID切成兩塊，變成load 4個不同的filter值來計算，如果r = 1、t = 2的話則會水平方向來做分割計算。

三、ipsum\
　　ipsum與累加有關，而累加的條件是垂直方向必須算的是同一個output channal，以(r, t) = (1, 4), (2, 2), (2, 1), (1, 2)四種狀況來說，當r = 1的時候上三列與下三列會計算不同的output channal，所以需要個別累加，而當r = 2的時候垂直方向的6顆PE皆會計算同一個output channal，所以可以將整條PE累加，所以Y_ID在r = 1時會需要在1, 4列給定值，其餘的設成7（不考慮）；Y_ID在r = 2時會需要在1列給定值，其餘的設成7（不考慮），而X_ID則是0~7依序給，因為是不同的輸入值需要唯一決定。

四、opsum\
　　opsum與ipsum非常相似，當r = 1的時候上三列與下三列會計算不同的output channal，所以Y_ID要在3, 6列給予值來接收輸出值，r = 2時則只需要在第6列設值，X_ID一樣是0~7設值，為了唯一決定輸出值。


### Question 4 (10%)

For the test case where e = 4,
why are the configurations `(r, t)` = `(1, 4)` and `(2, 2)` present, but `(4, 1)` is not?
What do you think is the reason behind this?

\
　　如果是(r, t) = (4, 1)代表我們希望在一個processing unit算4個不同的q通道，且因為要與t = 1個filter計算，所以如果要達到data reuse最大化必須多增加水平方向的LN將整個PE array算出來的opsum加成一個值，但eyeriss的結構只支援垂直方向的累加，所以不考慮(r, t) = (4, 1)的情況。

## Lab Feedback and Suggestions (10%)
　　很扎實！覺得如果在實作前能夠先完全知道彼此模組之間的架構會更快理解，其他覺得都很棒（因為我有寫出來）。