"""Bit-exact LeNet-5 reference model used by the RTL testbenches."""

import numpy as np
import json

WEIGHT_BITS = 8
ACT_BITS = 8
ACC_BITS = 32

WEIGHT_FRAC_BITS = 7
ACT_FRAC_BITS = 7

WEIGHT_SCALE = 2 ** WEIGHT_FRAC_BITS
ACT_SCALE = 2 ** ACT_FRAC_BITS

WEIGHT_MIN, WEIGHT_MAX = -(2 ** (WEIGHT_BITS - 1)), (2 ** (WEIGHT_BITS - 1)) - 1
ACT_MIN, ACT_MAX = -(2 ** (ACT_BITS - 1)), (2 ** (ACT_BITS - 1)) - 1

def quantize(x, scale, qmin, qmax):
    q = np.round(x * scale).astype(np.int64)
    return np.clip(q, qmin, qmax)

def dequantize(q, scale):
    return q.astype(np.float64) / scale

def to_twos_complement_hex(arr, bits):
    mask = (1 << bits) - 1
    hex_digits = (bits + 3) // 4
    flat = arr.flatten().astype(np.int64)
    unsigned = flat & mask
    return [f"{v:0{hex_digits}x}" for v in unsigned]

def write_hex_file(path, hex_lines, comment=None):
    with open(path, "w") as f:
        if comment:
            f.write(f"// {comment}\n")
        for line in hex_lines:
            f.write(line + "\n")

LAYER_SHAPES = {
    "input":  (1, 32, 32),
    "conv1":  {"out_ch": 6,  "kernel": 5, "in_ch": 1,  "out_hw": 28},
    "pool1":  {"out_hw": 14},
    "conv2":  {"out_ch": 16, "kernel": 5, "in_ch": 6,  "out_hw": 10},
    "pool2":  {"out_hw": 5},
    "fc1":    {"in": 400, "out": 120},
    "fc2":    {"in": 120, "out": 84},
    "fc3":    {"in": 84,  "out": 10},
}

def generate_placeholder_weights(seed=42):
    rng = np.random.default_rng(seed)
    weights = {
        "conv1_w": rng.normal(0, 0.3, (6, 1, 5, 5)),
        "conv1_b": rng.normal(0, 0.1, (6,)),
        "conv2_w": rng.normal(0, 0.2, (16, 6, 5, 5)),
        "conv2_b": rng.normal(0, 0.1, (16,)),
        "fc1_w":   rng.normal(0, 0.1, (120, 400)),
        "fc1_b":   rng.normal(0, 0.1, (120,)),
        "fc2_w":   rng.normal(0, 0.1, (84, 120)),
        "fc2_b":   rng.normal(0, 0.1, (84,)),
        "fc3_w":   rng.normal(0, 0.1, (10, 84)),
        "fc3_b":   rng.normal(0, 0.1, (10,)),
    }
    return weights

def generate_placeholder_input(seed=7):
    rng = np.random.default_rng(seed)

    img = np.zeros((32, 32))
    img[8:24, 8:24] = rng.uniform(0, 1, (16, 16))
    return img

def conv2d_fixedpoint(x_q, w_q, b_q, sparsity_tracker=None, layer_name=""):
    out_ch, in_ch, K, _ = w_q.shape
    _, H, W = x_q.shape
    out_H, out_W = H - K + 1, W - K + 1
    out = np.zeros((out_ch, out_H, out_W), dtype=np.int64)

    zero_ops = 0
    total_ops = 0

    for oc in range(out_ch):
        for oh in range(out_H):
            for ow in range(out_W):
                acc = np.int64(0)
                for ic in range(in_ch):
                    for kh in range(K):
                        for kw in range(K):
                            a = x_q[ic, oh + kh, ow + kw]
                            w = w_q[oc, ic, kh, kw]
                            total_ops += 1
                            if a == 0:
                                zero_ops += 1
                                continue
                            acc += a * w
                out[oc, oh, ow] = acc + b_q[oc]

    if sparsity_tracker is not None:
        sparsity_tracker[layer_name] = {
            "zero_ops": zero_ops,
            "total_ops": total_ops,
            "sparsity_pct": 100.0 * zero_ops / total_ops if total_ops else 0.0,
        }
    return out

def relu_and_requantize(acc, acc_frac_bits, act_frac_bits, act_bits):
    relu_out = np.maximum(acc, 0)
    shift = acc_frac_bits - act_frac_bits
    requant = relu_out >> shift if shift > 0 else relu_out << (-shift)
    qmin, qmax = -(2 ** (act_bits - 1)), (2 ** (act_bits - 1)) - 1
    return np.clip(requant, qmin, qmax).astype(np.int64)

def maxpool2x2(x):
    ch, H, W = x.shape
    out = x.reshape(ch, H // 2, 2, W // 2, 2).max(axis=(2, 4))
    return out

def fc_fixedpoint(x_q, w_q, b_q, sparsity_tracker=None, layer_name=""):
    out_dim, in_dim = w_q.shape
    out = np.zeros((out_dim,), dtype=np.int64)

    zero_ops = 0
    total_ops = 0

    for o in range(out_dim):
        acc = np.int64(0)
        for i in range(in_dim):
            a = x_q[i]
            w = w_q[o, i]
            total_ops += 1
            if a == 0:
                zero_ops += 1
                continue
            acc += a * w
        out[o] = acc + b_q[o]

    if sparsity_tracker is not None:
        sparsity_tracker[layer_name] = {
            "zero_ops": zero_ops,
            "total_ops": total_ops,
            "sparsity_pct": 100.0 * zero_ops / total_ops if total_ops else 0.0,
        }
    return out

def run_lenet5_inference(image, weights, dump_path=None, hex_dir=None):
    sparsity = {}
    dump = {}

    x_q = quantize(image[None, :, :], ACT_SCALE, ACT_MIN, ACT_MAX)
    w1_q = quantize(weights["conv1_w"], WEIGHT_SCALE, WEIGHT_MIN, WEIGHT_MAX)
    b1_q = quantize(weights["conv1_b"], WEIGHT_SCALE * ACT_SCALE, -(2**30), (2**30)-1)
    w2_q = quantize(weights["conv2_w"], WEIGHT_SCALE, WEIGHT_MIN, WEIGHT_MAX)
    b2_q = quantize(weights["conv2_b"], WEIGHT_SCALE * ACT_SCALE, -(2**30), (2**30)-1)
    w_fc1_q = quantize(weights["fc1_w"], WEIGHT_SCALE, WEIGHT_MIN, WEIGHT_MAX)
    b_fc1_q = quantize(weights["fc1_b"], WEIGHT_SCALE * ACT_SCALE, -(2**30), (2**30)-1)
    w_fc2_q = quantize(weights["fc2_w"], WEIGHT_SCALE, WEIGHT_MIN, WEIGHT_MAX)
    b_fc2_q = quantize(weights["fc2_b"], WEIGHT_SCALE * ACT_SCALE, -(2**30), (2**30)-1)
    w_fc3_q = quantize(weights["fc3_w"], WEIGHT_SCALE, WEIGHT_MIN, WEIGHT_MAX)
    b_fc3_q = quantize(weights["fc3_b"], WEIGHT_SCALE * ACT_SCALE, -(2**30), (2**30)-1)

    dump["input_q"] = x_q

    conv1_acc = conv2d_fixedpoint(x_q, w1_q, b1_q, sparsity, "conv1")
    conv1_act = relu_and_requantize(conv1_acc, 2 * WEIGHT_FRAC_BITS, ACT_FRAC_BITS, ACT_BITS)
    pool1_act = maxpool2x2(conv1_act)
    dump["conv1_acc"], dump["conv1_act"], dump["pool1_act"] = conv1_acc, conv1_act, pool1_act

    conv2_acc = conv2d_fixedpoint(pool1_act, w2_q, b2_q, sparsity, "conv2")
    conv2_act = relu_and_requantize(conv2_acc, 2 * WEIGHT_FRAC_BITS, ACT_FRAC_BITS, ACT_BITS)
    pool2_act = maxpool2x2(conv2_act)
    dump["conv2_acc"], dump["conv2_act"], dump["pool2_act"] = conv2_acc, conv2_act, pool2_act

    flat = pool2_act.flatten()
    fc1_acc = fc_fixedpoint(flat, w_fc1_q, b_fc1_q, sparsity, "fc1")
    fc1_act = relu_and_requantize(fc1_acc, 2 * WEIGHT_FRAC_BITS, ACT_FRAC_BITS, ACT_BITS)

    fc2_acc = fc_fixedpoint(fc1_act, w_fc2_q, b_fc2_q, sparsity, "fc2")
    fc2_act = relu_and_requantize(fc2_acc, 2 * WEIGHT_FRAC_BITS, ACT_FRAC_BITS, ACT_BITS)

    fc3_acc = fc_fixedpoint(fc2_act, w_fc3_q, b_fc3_q, sparsity, "fc3")
    dump["fc1_act"], dump["fc2_act"], dump["fc3_logits"] = fc1_act, fc2_act, fc3_acc

    predicted_class = int(np.argmax(fc3_acc))

    if dump_path:
        np.savez(dump_path, **dump)

    if hex_dir:
        import os
        os.makedirs(hex_dir, exist_ok=True)

        write_hex_file(f"{hex_dir}/conv1_weights.hex", to_twos_complement_hex(w1_q, WEIGHT_BITS),
                        "conv1 weights, 8-bit signed, shape (6,1,5,5) flattened row-major")
        write_hex_file(f"{hex_dir}/conv1_bias.hex", to_twos_complement_hex(b1_q, ACC_BITS),
                        "conv1 bias, 32-bit signed, shape (6,)")
        write_hex_file(f"{hex_dir}/conv2_weights.hex", to_twos_complement_hex(w2_q, WEIGHT_BITS),
                        "conv2 weights, 8-bit signed, shape (16,6,5,5) flattened row-major")
        write_hex_file(f"{hex_dir}/conv2_bias.hex", to_twos_complement_hex(b2_q, ACC_BITS),
                        "conv2 bias, 32-bit signed, shape (16,)")
        write_hex_file(f"{hex_dir}/fc1_weights.hex", to_twos_complement_hex(w_fc1_q, WEIGHT_BITS),
                        "fc1 weights, 8-bit signed, shape (120,400) flattened row-major")
        write_hex_file(f"{hex_dir}/fc1_bias.hex", to_twos_complement_hex(b_fc1_q, ACC_BITS),
                        "fc1 bias, 32-bit signed, shape (120,)")
        write_hex_file(f"{hex_dir}/fc2_weights.hex", to_twos_complement_hex(w_fc2_q, WEIGHT_BITS),
                        "fc2 weights, 8-bit signed, shape (84,120) flattened row-major")
        write_hex_file(f"{hex_dir}/fc2_bias.hex", to_twos_complement_hex(b_fc2_q, ACC_BITS),
                        "fc2 bias, 32-bit signed, shape (84,)")
        write_hex_file(f"{hex_dir}/fc3_weights.hex", to_twos_complement_hex(w_fc3_q, WEIGHT_BITS),
                        "fc3 weights, 8-bit signed, shape (10,84) flattened row-major")
        write_hex_file(f"{hex_dir}/fc3_bias.hex", to_twos_complement_hex(b_fc3_q, ACC_BITS),
                        "fc3 bias, 32-bit signed, shape (10,)")

        write_hex_file(f"{hex_dir}/input_image.hex", to_twos_complement_hex(x_q, ACT_BITS),
                        "input image, 8-bit signed, shape (1,32,32) flattened row-major")

        write_hex_file(f"{hex_dir}/expected_conv1_act.hex", to_twos_complement_hex(conv1_act, ACT_BITS))
        write_hex_file(f"{hex_dir}/expected_pool1_act.hex", to_twos_complement_hex(pool1_act, ACT_BITS))
        write_hex_file(f"{hex_dir}/expected_conv2_act.hex", to_twos_complement_hex(conv2_act, ACT_BITS))
        write_hex_file(f"{hex_dir}/expected_pool2_act.hex", to_twos_complement_hex(pool2_act, ACT_BITS))
        write_hex_file(f"{hex_dir}/expected_fc1_act.hex", to_twos_complement_hex(fc1_act, ACT_BITS))
        write_hex_file(f"{hex_dir}/expected_fc2_act.hex", to_twos_complement_hex(fc2_act, ACT_BITS))
        write_hex_file(f"{hex_dir}/expected_fc3_logits.hex", to_twos_complement_hex(fc3_acc, ACC_BITS),
                        "final logits, 32-bit signed, shape (10,) -- compare bit-exact against RTL output")

        print(f"\nHex stimulus/reference files written to: {hex_dir}/")
        print("Load these in your Vivado testbench via $readmemh() to drive")
        print("stimulus and check bit-exact match against RTL simulation output.")

    return {
        "logits": fc3_acc,
        "predicted_class": predicted_class,
        "sparsity": sparsity,
    }

if __name__ == "__main__":
    weights = generate_placeholder_weights()
    image = generate_placeholder_input()

    result = run_lenet5_inference(
        image, weights,
        dump_path="/home/claude/rtl_reference_dump.npz",
        hex_dir="/home/claude/rtl_hex_reference",
    )

    print("=" * 60)
    print("LENET-5 GOLDEN MODEL — RESULTS")
    print("=" * 60)
    print(f"Predicted class: {result['predicted_class']}")
    print(f"Logits: {result['logits']}")

    print("\n" + "=" * 60)
    print("MEASURED SPARSITY (replaces the 30-50% ESTIMATE)")
    print("=" * 60)
    total_zero, total_ops = 0, 0
    for layer, stats in result["sparsity"].items():
        print(f"  {layer:8s}: {stats['sparsity_pct']:5.1f}% zero "
              f"({stats['zero_ops']:>8,} / {stats['total_ops']:>8,} ops)")
        total_zero += stats["zero_ops"]
        total_ops += stats["total_ops"]

    overall = 100.0 * total_zero / total_ops
    print(f"\n  {'OVERALL':8s}: {overall:5.1f}% zero  "
          f"-> estimated cycle savings if fully exploited: ~{overall:.0f}%")
    print("\n(Note: with PLACEHOLDER random weights/input, sparsity here is")
    print(" driven by ReLU on random data, not real trained-network behavior.")
    print(" Re-run with real weights once available for the number that")
    print(" actually belongs in the report.)")

    print(f"\nFull intermediate tensor dump saved to: rtl_reference_dump.npz")
    print("(use this to compare cycle-by-cycle against RTL testbench output)")
