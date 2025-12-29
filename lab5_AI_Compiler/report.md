# Lab 5 Homework Template

## HW 5.1 Codegen with TVM compiler (40%)
### Complete the python script (30%)
- Explain how you implement `visit_call()` in `codegen.py`

TODO1
```python
arg_notes = tvm_auto_args_NOTES[func_name]
for arg, arg_name in zip(call.args, arg_notes):
    if isinstance(arg, Constant):
        parameters[arg_name] = (arg, True)
    else:
        value = self.visit_expr(arg)[0]
        parameters[arg_name] = (value, False)
```
目標是建立 parameter 字典，透過 zip(call.args, arg_notes) 對 Relay 的 call 節點實際參數與對應的參數名稱進行配對，如果 arg 是常數的話，則新增一個以 arg_name 為 key、arg （常數）為 value 的元素；如果 arg 是變數的話，則新增一個以 arg_name 為 key、visit_expr(arg)[0] （變數代表的值）為 value 的元素。\
TODO2
```python
out = f"{BUF_PREFIX}{self.buf_idx}"
self.buf_idx += 1
out_size = self.get_size(call)
dtype = self.get_dtype_string(call.checked_type)
```
系統需要負責為 composite operator 的輸出建立一個 buffer，透過 get_size(call) 推估輸出的總元素數量，並使用 get_dtype_string(call.checked_type) 推導其資料類別，系統會再依據目前的 buffer index 生成唯一的名稱，組合出對應的 malloc 語法。

### screen shot of Relay Graph using visuTVM (10%)
- Relay Graph before fuse PASS

    > ![Link to *.svg file](images/visu_VGG8_relay_ir.svg)

- Relay Graph after fuse PASS

    > ![Link to *.svg file](images/visu_VGG8_relay_ir_pass.svg)

## HW 5.2 Simulation and Performance Analysis (50%)
### Inference model with CPU-only (25%)
- Screenshot the `test_full` result matrix, including Accuracy (%)

    > ![Link to screenshot image](images/test_full.png)

- Screenshot the massif-visualizer memory graph result, and record the pick memory usage in the report.

    Memory Peak : 217.9KiB

    > ![Link to screenshot image](images/massif_result.png)

### Inference model with DLA (25%)

- Fill the statistic data in to the sheet.

    | Layer | Operation             | Cycles   | Time(ns) | Memory read | Memory write |
    |-------|-----------------------|----------|----------|-------------|--------------|
    |   1   |qconv2d_relu_maxpool   |     409685     |     2048425     |      16768       |       16384       |
    |   2   |qconv2d_relu_maxpool   |     3878716     |     19393580     |       277248      |       12288       |
    |   3   |qconv2d_relu           |     6721669     |     33608345     |      701952       |       24576       |
    |   4   |qconv2d_relu           |     8880251     |     44401255     |      934912       |       16384       |
    |   5   |qconv2d_relu_maxpool   |     5901435     |     29507175     |      623616       |       4096       |

- Bar chart of **Cycles per Layer**
    ```mermaid
    %%{init: {
    "themeVariables": {
        "xyChart": {
        "plotColorPalette": "#1783b5"
        }
    }
    }}%%
    xychart-beta
        title "Cycles per Layer"
        x-axis ["layer 1", "layer 2", "layer 3", "layer 4", "layer 5"]
        y-axis "Cycles"
        bar [409685, 3878716, 6721669, 8880251, 5901435]
    ```

- Bar chart of **Memory read per Layer**
    ```mermaid
    %%{init: {
    "themeVariables": {
        "xyChart": {
        "plotColorPalette": "#17b55e"
        }
    }
    }}%%
    xychart-beta
        title "Memory read per Layer"
        x-axis ["layer 1", "layer 2", "layer 3", "layer 4", "layer 5"]
        y-axis "Memory read (Btyes)"
        bar [16768, 277248, 701952, 16384, 4096]
    ```

- Bar chart of **Memory write per Layer**
    ```mermaid
    %%{init: {
    "themeVariables": {
        "xyChart": {
        "plotColorPalette": "#e4b311"
        }
    }
    }}%%
    xychart-beta
        title "Memory write per Layer"
        x-axis ["layer 1", "layer 2", "layer 3", "layer 4", "layer 5"]
        y-axis "Memory write (Btyes)"
        bar [16384, 12288, 24576, 16384, 4096]
    ```

## Reflection (10%)
(more reflection, more credits)

| Time |layer|lab2(predicted)| lab5(compiled)|
|-------|-----------------------|----------|----------|
|   1   |qconv2d_relu_maxpool   |     544544     |     2048425     |
|   2   |qconv2d_relu_maxpool   |     424793     |     19393580    |
|   3   |qconv2d_relu           |     374323     |     33608345    |
|   4   |qconv2d_relu           |     341132     |     44401255    |
|   5   |qconv2d_relu_maxpool   |     166261     |     29507175    |

從lab2 analytical model預測的數據與lab5實際運作的結論來說，可以明顯發現執行時間比預估的大非常多，可能的原因如下：

### Hierarchical Roofline Model
之前在 Lab 2 中建立的 analytical model 是根據每層的總 FLOPs 除以理論最大 MAC 吞吐率來估算執行時間，這樣的算法假設了所有資料都可以從暫存器或 L1 cache 中取得，沒有考慮到實際的資料存取延遲。在 Lab 5 的實際執行中，許多中間特徵圖（像是 [256, 8, 8] 的張量）過大，沒辦法完全存入 L1 cache 中，所以必須從較慢的 L2 cache 或 DRAM 讀取。加上每層運算過程中包含大量動態記憶體操作（如 malloc 與 free）都會增加延遲。這些因素使得實際的運算密度（OI）遠低於預期，讓效能落在 Roofline 模型中由記憶體頻寬所限制的斜率區域（memory bound），導致預估與實際執行時間之間的巨大差異。

### Load Latency
lab2使用 analytical model 沒有考慮 testbench 是如何將資料從 DRAM 到每個 PE 的，而是只有考慮 PE 計算的時間，但在實際 RTL 中像是ifmap, filter, psum 是需要逐步傳輸的。

### Handshake
在 lab3 的實作中我在資料的處理上使用valid/ready 的握手協定來傳輸，傳送資料前必須同時滿足 valid 為高（表示上游資料準備完成）與 ready 為高（表示下游可接收資料）兩個條件，如果任何一方尚未準備好，則會產生 stall，使得 PE 閒置而無法進行計算，而在 analytical model 中並沒有將這類的延遲考慮進去。