import sys
from pathlib import Path

import torch
import torch.nn as nn
import onnx
from onnx import shape_inference

project_root = Path(__file__).parents[1]
sys.path.append(str(project_root))

from layer_info import (
    ShapeParam,
    Conv2DShapeParam,
    LinearShapeParam,
    MaxPool2DShapeParam,
)

from lib.models.vgg import VGG
from network_parser import torch2onnx


def parse_pytorch(model: nn.Module, input_shape=(1, 3, 32, 32)) -> list[ShapeParam]:
    layers = []
    #! <<<========= Implement here =========>>>

    # 🛠️ 嘗試獲取 QuantWrapper（兼容新舊版本）
    QuantWrapper = getattr(torch.nn.quantized, 'QuantWrapper', None)
    if QuantWrapper is None:
        QuantWrapper = getattr(torch.ao.nn.quantized, 'QuantWrapper', None)

    def hook_fn(module, inputs, output):
        print(f"Hook triggered for module: {module}")
        print(f"Layer: {module.__class__.__name__}")
        print(f"Input Shape: {inputs[0].shape}")
        print(f"Output Shape: {output.shape}\n")

        # 🟢 解析量化 Conv2D 和普通 Conv2D
        if isinstance(module, (nn.Conv2d, nn.quantized.Conv2d)):
            N, C, H, W = inputs[0].shape
            _, M, E, F = output.shape
            param = Conv2DShapeParam(
                N=N,
                H=H,
                W=W,
                R=module.kernel_size[0],
                S=module.kernel_size[1],
                E=E,
                F=F,
                C=C,
                M=M,
                U=module.stride[0],
                P=module.padding[0],
            )
            layers.append(param)

        # 🟢 解析 MaxPool2D
        elif isinstance(module, nn.MaxPool2d):
            N, C, H, W = inputs[0].shape
            _, _, E, F = output.shape
            param = MaxPool2DShapeParam(
                N=N,
                kernel_size=module.kernel_size,
                stride=module.stride,
            )
            layers.append(param)

        # 🟢 解析量化 Linear 和普通 Linear
        elif isinstance(module, (nn.Linear, nn.quantized.Linear)):
            N = inputs[0].shape[0]
            in_features = module.in_features
            out_features = module.out_features
            param = LinearShapeParam(
                N=N,
                in_features=in_features,
                out_features=out_features
            )
            layers.append(param)

    # 展開 `QuantWrapper` -> 將包裝的 module 解開
    if QuantWrapper is not None and isinstance(model, QuantWrapper):
        print("Detected QuantWrapper → Expanding module...")
        model = model.module

    # 註冊 hook，加入支援量化層
    hooks = []
    for module in model.modules():
        if isinstance(module, (nn.Conv2d, nn.quantized.Conv2d,
                               nn.MaxPool2d, nn.Linear, nn.quantized.Linear)):
            hooks.append(module.register_forward_hook(hook_fn))
            print(f"Hook registered for module: {module}")

    dummy_input = torch.randn(*input_shape)
    
    model.eval()
    with torch.no_grad():
        model(dummy_input)

    for hook in hooks:
        hook.remove()

    return layers


def parse_onnx(model: onnx.ModelProto) -> list[ShapeParam]:
    layers = []
    #! <<<========= Implement here =========>>>

    inferred_model = shape_inference.infer_shapes(model)

    # 建立名稱到形狀的對應
    tensor_shapes = {}
    for value_info in inferred_model.graph.value_info:
        name = value_info.name
        shape = [dim.dim_value for dim in value_info.type.tensor_type.shape.dim]
        tensor_shapes[name] = shape

    for input_info in inferred_model.graph.input:
        name = input_info.name
        shape = [dim.dim_value for dim in input_info.type.tensor_type.shape.dim]
        tensor_shapes[name] = shape

    for output_info in inferred_model.graph.output:
        name = output_info.name
        shape = [dim.dim_value for dim in output_info.type.tensor_type.shape.dim]
        tensor_shapes[name] = shape

    # 解析節點
    for node in inferred_model.graph.node:
        if node.op_type == "Conv":
            input_name = node.input[0]
            output_name = node.output[0]

            input_shape = tensor_shapes.get(input_name, None)
            output_shape = tensor_shapes.get(output_name, None)

            if input_shape and output_shape:
                # 解析參數
                kernel_size = [1, 1]
                strides = [1, 1]
                pads = [0, 0]

                for attr in node.attribute:
                    if attr.name == "kernel_shape":
                        kernel_size = list(attr.ints)
                    elif attr.name == "strides":
                        strides = list(attr.ints)
                    elif attr.name == "pads":
                        pads = list(attr.ints[:2])

                param = Conv2DShapeParam(
                    N=input_shape[0],
                    H=input_shape[2],
                    W=input_shape[3],
                    R=kernel_size[0],
                    S=kernel_size[1],
                    E=output_shape[2],
                    F=output_shape[3],
                    C=input_shape[1],
                    M=output_shape[1],
                    U=strides[0],
                    P=pads[0],
                )
                layers.append(param)

        elif node.op_type == "MaxPool":
            input_name = node.input[0]
            output_name = node.output[0]

            input_shape = tensor_shapes.get(input_name, None)
            output_shape = tensor_shapes.get(output_name, None)

            if input_shape and output_shape:
                kernel_size = [1, 1]
                strides = [1, 1]

                for attr in node.attribute:
                    if attr.name == "kernel_shape":
                        kernel_size = list(attr.ints)
                    elif attr.name == "strides":
                        strides = list(attr.ints)

                param = MaxPool2DShapeParam(
                    N=input_shape[0],
                    kernel_size=kernel_size[0],
                    stride=strides[0],
                )
                layers.append(param)

        elif node.op_type == "Gemm":
            input_name = node.input[0]
            output_name = node.output[0]

            input_shape = tensor_shapes.get(input_name, None)
            output_shape = tensor_shapes.get(output_name, None)

            if input_shape and output_shape:
                param = LinearShapeParam(
                    N=input_shape[0],
                    in_features=input_shape[1],
                    out_features=output_shape[1],
                )
                layers.append(param)

    return layers


def compare_layers(answer, layers):
    if len(answer) != len(layers):
        print(
            f"Layer count mismatch: answer has {len(answer)}, but ONNX has {len(layers)}"
        )

    min_len = min(len(answer), len(layers))

    for i in range(min_len):
        ans_layer = vars(answer[i])
        layer = vars(layers[i])

        diffs = {
            k: (ans_layer[k], layer[k])
            for k in ans_layer
            if k in layer and ans_layer[k] != layer[k]
        }

        if diffs:
            print(f"Difference in layer {i + 1} ({type(answer[i]).__name__}):")
            for k, (ans_val, val) in diffs.items():
                print(f"  {k}: answer = {ans_val}, onnx = {val}")

    if len(answer) > len(layers):
        print(f"Extra layers in answer: {answer[len(layers) :]}")
    elif len(layers) > len(answer):
        print(f"Extra layers in yours: {layers[len(answer) :]}")


def run_tests() -> None:
    """Run tests on the network parser functions."""
    answer = [
        Conv2DShapeParam(N=1, H=32, W=32, R=3, S=3, E=32, F=32, C=3, M=64, U=1, P=1),
        MaxPool2DShapeParam(N=1, kernel_size=2, stride=2),
        Conv2DShapeParam(N=1, H=16, W=16, R=3, S=3, E=16, F=16, C=64, M=192, U=1, P=1),
        MaxPool2DShapeParam(N=1, kernel_size=2, stride=2),
        Conv2DShapeParam(N=1, H=8, W=8, R=3, S=3, E=8, F=8, C=192, M=384, U=1, P=1),
        Conv2DShapeParam(N=1, H=8, W=8, R=3, S=3, E=8, F=8, C=384, M=256, U=1, P=1),
        Conv2DShapeParam(N=1, H=8, W=8, R=3, S=3, E=8, F=8, C=256, M=256, U=1, P=1),
        MaxPool2DShapeParam(N=1, kernel_size=2, stride=2),
        LinearShapeParam(N=1, in_features=4096, out_features=256),
        LinearShapeParam(N=1, in_features=256, out_features=128),
        LinearShapeParam(N=1, in_features=128, out_features=10),
    ]

    # Test with the PyTorch model.
    model = VGG()
    layers_pth = parse_pytorch(model)

    # Define the input shape.
    dummy_input = torch.randn(1, 3, 32, 32)
    # Save the model to ONNX.
    torch2onnx.torch2onnx(model, "parser_onnx.onnx", dummy_input)
    # Load the ONNX model.
    model_onnx = onnx.load("parser_onnx.onnx")
    layers_onnx = parse_onnx(model_onnx)

    # Display results.
    print("PyTorch Network Parser:")
    if layers_pth == answer:
        print("Correct!")
    else:
        print("Wrong!")
        compare_layers(answer, layers_pth)

    print("ONNX Network Parser:")
    if layers_onnx == answer:
        print("Correct!")
    else:
        print("Wrong!")
        compare_layers(answer, layers_onnx)


if __name__ == "__main__":
    run_tests()
