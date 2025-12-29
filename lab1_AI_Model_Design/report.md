# Lab 1 Homework Template

### 1. Model Architecture (15%)

Briefly explain how you built your model and why.

　　模型前半段包含五個卷積區塊，每個區塊由 Conv（卷積層）+ Batch Normalization（批標準化）+ ReLU（激活函數）組成，並在其中幾層加入 Maxpooling（池化層）降低特徵圖的大小，減少類神經網路的參數量。

　　模型後半段使用三個 Fully connected layer（全連接層）壓縮特徵並輸出最後的分類結果，並且為了使學習效果更好使用 Dropout 降低 Overfitting 問題。

　　原本沒有使用Batch Normalization 層發覺 overfitting 現象非常嚴重，結果如下：
![woBN](woBN.png)

　　以下是加入 Batch Normalization 層後的訓練結果，可以發現模型的訓練變得更加穩定，結果如下：
![wBN](output.png)

### 2. Loss/Epoch and Accuract/Epoch Plotting (15%)

Plot the training/validation loss curve of your best model and determine whether overfitting is occurring.

- Loss/Epoch plot of training and validation
- Accuracy/Epoch plot of training and validation

![training/validation loss curve](output.png)

　　從圖中可以發現經過 50 個 epoch，Training loss 逐漸與 Validation loss 拉開距離，也就是說模型在訓練後期找到的參數雖人能夠逼近 Training data，但這些參數並沒有對 Validation data 有更優秀的判斷能力，所以該模型依舊存在 overfitting 的問題。

### 3. Accuracy Tuning (20%)

- Explain what data preprocessing techniques you used if existed to imporve your accuracy.

　　為了讓模型能夠適應更多的輸入資料防止 Overfitting 太嚴重，我在data augmentation 中加入了圖片旋轉以及顏色抖動，透過比較證實能夠減緩 Training loss 與 Test loss 之間的差距，但需要花費更多時間進行訓練。

- List your hyperparameters and explain why they are set this way to imporve your accuracy.

```optimizer = optim.AdamW(model.parameters(), lr=0.001, weight_decay=1e-4)```

　　學習率設成 $10^{-3}$ 通常適用於大多數深度學習的任務，並藉由 weight_decay 限制權重的大小。

```scheduler = CosineAnnealingLR(optimizer, T_max=epochs)```

　　這個 scheduler 會根據餘弦函數的曲線，在每個訓練週期（epoch）結束時調整 optimizer 的學習率。T_max=epochs 表示餘弦函數的一個週期長度為 epochs 個訓練週期，CosineAnnealingLR 有助於模型更好地收斂到全局最小值，避免陷入局部最小值，並使訓練過程更加穩定。

- (**Bonus: +10% of this report**) Perform a comprehensive comparison of different hyperparameters through an ablation study to assess their individual impact on model performance and understand how each hyperparameter contributes to the overall results. 

* learning rate

  * learning rate = 0.01 （調整成原本的 10 倍）
![learning rate = 0.01](output(lr=0.01).png)

　　學習率過大會導致模型參數收斂過程有震盪的現象，且因為每次更改的參數量過大導致無法在同樣的 epoch 數內找到適合的函數。經過量化後的準確率是 0.2253，由於量化後的誤差被放大導致結果非常不理想。

  * learning rate = 0.0001（停整成原本的 0.1 倍）
![learning rate = 0.0001](output(lr=0.0001).png)

　　學習率過小會導致收斂速度過慢，且因為每次更改的幅度較小很容易卡在區域最小值而無法順利收斂到更好的解。經過量化後的準確率是 0.8690，與量化前的準確率相似。

  * T_max 變成原本的 0.5 倍
![T_max = epochs // 2](output(Tmax2).png)
由於週期改成 25 個 epoch，所以可以從圖上看到原本在 epoch = 25 的時候準確率逐漸趨緩，但進入新的週期學習率又變回最大值，而有了繼續提升的趨勢。經過量化後的準確率是 0.8359，與量化前的準確率相似。

| Hyperparameter | Loss function | Optimizer | Scheduler | Weight decay or Momentum | Epoch |
| -------------- | ------------- | --------- | --------- | ------------------------ | ----- |
|learning_rate = 0.01|nn.CrossEntropyLoss()|optim.AdamW|CosineAnnealingLR|weight_decay=1e-4|50|
|learning_rate = 0.0001|nn.CrossEntropyLoss()|optim.AdamW|CosineAnnealingLR|weight_decay=1e-4|50|
|T_max = epochs // 2|nn.CrossEntropyLoss()|optim.AdamW|CosineAnnealingLR|weight_decay=1e-4|50|

The table is for reference only. Students can list the techniques they have used on their own.

### 4. Explain how the Power-of-Two Observer in your QConfig is implemented. (25%)

1. Explain how to caluclate ***scale*** and ***zero-point***.

* scale

　　scale 的選取會透過 Observer 在 tq.prepare() 階段觀察預訓練後的參數極大值和極小值，並用以下公式算出初始 scale：
$$
scale = \frac{2 \times max(|max_{val}|, |min_{val}|)}{127 - (-127)}
$$

　　若是 scale <= 0 則會將 scale 設成 1.0，避免負數或除以零的產生。需要注意的是公式中的 max_val 和 min_val 並非是真實參數中的最大值與最小值，而是採取參數資料分佈當中的 95% 和 5% 當作極值，避免量化過程中因為參數當中的少數極值影響整體結果，以下是程式碼實作：

```
p_5, p_95 = np.percentile([min_val, max_val], [5, 95])
min_val = max(min_val, p_5)
max_val = min(max_val, p_95)
```

* zero-point 
<br>
　　zero-point 這個整數值表示在量化後的整數範圍內，原始浮點數零點所對應的位置，而因為我採用的是對稱式量化，對於 int8 形式的資料量化要讓 zero_point 映射到 0、並讓 uint8 形式的資料映射到 128，因此我的程式碼設計如下：
```
if (self.dtype == torch.quint8):
    zero_point = 128
elif (self.dtype == torch.qint8):
    zero_point = 0
```

2. Explain how ```scale_approximate()``` function in ```class PowerOfTwoObserver()``` is implemented.

接著為了使量化能夠在硬體簡化實現，需要找到 scale 近似於 2 的冪次方的值。
做法是將 scale 先取 log、取整數**上界**、並限制範圍後放到 2 的次方項求出答案，以上操作由以下程式碼完成：
```
if scale == 0 or not math.isfinite(scale):
    return 2.0 ** (-max_shift_amount)
exponent = np.ceil(math.log2(scale))
exponent = max(min(exponent, max_shift_amount), -max_shift_amount)
return 2.0 ** exponent
```

3. When writing ```scale_approximate()```, is there a possibility of overflow? If so, how can it be handled?

原先在實作 scale_approximate() 時用的是 round() 函式去近似 2 的冪次方，但後來找到會造成 overflow 的反例：\
min_val = -47, max_val = 82, scale = 0.645
若透過 round() 函式會得到 exponenet = -1，也就是說近似後的 scale 會等於 0.5，但 max_val / scale 會得到 164，導致 overflow，原因在於四捨五入往下取容易造成之後縮放比例的結果無法控制在 -127 至 127 內，所以改用 ceil() 函式後就不會有 overflow 的問題了。

### 5. Comparison of Quantization Schemes (25%)

Given a **linear layer (128 → 10)** with an input shape of 1×128 and an output shape of 1×10, along with the energy costs for different data types, we will use the provided table to estimate the total energy consumption for executing such a fully connected layer during inference under the following two scenarios:

1. Full precision (FP32)
2. 8-bit integer, power-of-2, static, uniform symmetric quantization
    - activation: UINT8
    - weight: INT8


| Operation                        | Energy consumption (pJ)    |
| -------------------------------- |:--------------------------:|
| FP32 Multiply                    | 3.7                        |
| FP32 Add                         | 0.9                        |
| INT32 Add                        | 0.1                        |
| INT8 / UINT8 Multiply            | 0.2                        |
| INT8 / UINT8 Add                 | 0.03                       |
| Bit Shift                        | 0.01                       |


#### Hint

- The energy consumption of INT32 addition should also be considered. Each INT32 addition consumes 0.1 pJ of energy, as depicted in the figure of the lab hanout.
- Since we are using **static quantization** in this lab, the power-of-two scaling factors for input, weight, and output can fused into **ONE** integer before the inference.
- The summation is computed under **INT32** rather than INT16.

You can ignore the energy consumption of type casting, memory movement, and other operations not listed in the table.

You can refer to the following formula previously-mentioned in the lab handout:

$$
\tag{6}
\bar y_i = \left( \text{ReLU}(\bar b_i + \sum_j (\bar x_j - 128) \cdot \bar w_{ji}) \gg \overbrace{(c_x + c_w - c_y)}^{\text{pre-computed offline}} \right) + 128
$$

Write down your **calculation process** and **answer** in detail. Answers without the process will only get partial credit.

#### Your Answer

|                         | Before quantization (FP32) | After quantization |
| ----------------------- | :----:|:---------:|
| Energy consumption (pJ) |5888(pJ)|     422.7(PJ)      |

#### My Process

* Full precision (FP32)

$$
\overbrace{10}^{\text Output\ Number} \times (\overbrace{128 \times 3.7}^{\text Multiply} + \overbrace{127 \times 0.9}^{\text Add} + \overbrace{1 \times 0.9}^{\text Bias}) = 5888
$$

* 8-bit integer, power-of-2, static, uniform symmetric quantization

$$
\overbrace{10}^{\text Output\ Number} \times (\overbrace{128 \times 0.2}^{\text Multiply} + \overbrace{128 \times 0.03}^{-128} + \overbrace{127 \times 0.1}^{\text Add} + \overbrace{1 \times 0.1}^{\text Bias} + \overbrace{1 \times 0.03}^{+128}) = 422.7
$$