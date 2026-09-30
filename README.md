# VLSI_Division_Inter_IIT_internal_hackathon
# CNN Accelerator Subsystem with AXI4 Interface & CDC

An end-to-end hardware accelerator subsystem for LeNet-5 convolutional neural network inference targeted at FPGA/SoC integration. The design integrates a 6-lane channel-parallel compute engine, a hybrid AXI4-Lite and AXI4-Stream interface, multi-tier Clock Domain Crossing (CDC) logic, and structural power optimizations combining **functional zero-gating with combinational operand isolation**.

---

## 1. Subsystem Architecture Overview



```text
                         AXI CLOCK DOMAIN (axi_aclk)          ACCELERATOR CLOCK DOMAIN (clk)

[AXI Host] ---> AXI4-Lite Slave (0x00..0x0C)
                      |
                      +-- CONTROL (start/mode) ---> [sync_2ff] ---> FSM Trigger & Mode Select
                      +-- STATUS (busy/done) <--- [sync_2ff] <--- Ready / Done Flags
                      +-- RESULT (argmax) <--- [req_ack_cdc] <--- Argmax Classifier Output

[AXI Host] ---> AXI4-Stream In (8-bit)
                      |
                      v
              [async_fifo (16-deep)]
                      |
                      +-------------------------------> image_loader / weight_loader
                                                         |
                                                         v
                                                   Banked Writes
                                                         |
                                                         v
                                          +-----------------------------+
                                          | Banked Weights & Biases     |
                                          | Banked Feature Map Memory   |
                                          +-----------------------------+
                                                         |
                                                         v
                                               [6-Lane Compute Engine]
                                               (Conv1, Pool1, Conv2,
                                                Pool2, FC1, FC2, FC3)
                                                         |
                                                         v
[AXI Host] <--- AXI4-Stream Out (8-bit) <--- [async_fifo (16-deep)] <--- result_streamer (Logits)
```

### Key Technical Characteristics

| **Characteristic** | **Description** |
|---|---|
| **Topology Support** | Full LeNet-5 forward inference: Conv1 (5 × 5, 6 filters) → Pool1 (2 × 2 Max) → Conv2 (5 × 5, 16 filters) → Pool2 (2 × 2 Max) → FC1 (400 → 120) → FC2 (120 → 84) → FC3 (84 → 10) |
| **Arithmetic Precision** | Signed 8-bit weights and activations (Q1.7 format) with a 32-bit accumulator. Layer activations requantize via `>>> 7` arithmetic shift with dynamic ReLU clamping `[0, 127]`. |
| **Compute Architecture** | 6-lane parallel execution unit. Conv1 and FC layers use output-channel-parallel execution; Conv2 uses input-channel-parallel execution and an unrolled balanced adder tree. |
| **Memory Subsystem & Banking** | Per-lane banking across weights and feature maps to eliminate multi-port write and read contention. 2-cycle sequential scheduling (`TOP` then `BOT`) for 2 × 2 pooling fits dual-port RAM access limits. |
| **AXI4-Lite** | Configuration, soft reset, execution triggering, status monitoring, and final classification retrieval. |
| **AXI4-Stream** | Shared 8-bit input stream for image pixels, static weights, and 32-bit bias packets (demultiplexed via `CONTROL[2]`). Dedicated 8-bit output stream for raw 32-bit logit frames. |
| **CDC Isolation** | Multi-tier CDC between `axi_aclk` and `clk`: 2-FF synchronizers, pulse-to-toggle conversion, 4-phase request-acknowledge handshake, and dual-clock asynchronous FIFOs with Gray-coded pointers. |
| **Power Optimization** | Two-tier optimization inside `mac_lane`: functional zero-gating and combinational operand isolation. |

### Power Optimization Mechanism

1. **Functional Zero-Gating:** When `act_in == 0`, accumulation is bypassed and registers hold state, preventing wasted arithmetic cycles.
2. **Combinational Operand Isolation:** When `do_mac = 0` (either `mac_valid = 0` or `act_in == 0`), multiplier inputs are clamped to zero (`act_iso = 0`, `weight_iso = 0`), blocking bus toggles from propagating into the multiplier logic and eliminating unnecessary internal dynamic switching power.

---

## 2. Directory Structure & File Manifest

### RTL Source Files

| **File** | **Description** |
|---|---|
| `lenet5_axi_wrapper.sv` | Top-level IP subsystem integrating AXI, CDC, loaders, and core compute engine |
| `lenet5_top.sv` | Main LeNet-5 synchronous compute engine and layer-sequencing FSM |
| `axi4_lite_slave.sv` | AXI4-Lite control slave with 4-register memory map and independent AW/W handshakes |
| `axi4_stream_in.sv` | AXI4-Stream input adapter wrapping asynchronous FIFO with TREADY backpressure |
| `axi4_stream_out.sv` | AXI4-Stream output adapter wrapping asynchronous FIFO with downstream stall handling |
| `async_fifo.sv` | Parameterized dual-clock FIFO with Gray-coded pointers and cross-domain synchronizers |
| `sync_2ff.sv` | 2-FF synchronizer supporting level signals and pulse-to-toggle-to-pulse capture |
| `req_ack_cdc.sv` | 4-phase request-acknowledge CDC handshake module for multi-bit data stability |
| `image_loader.sv` | Unpacks incoming AXI stream bytes and writes pixels sequentially into image memory |
| `weight_loader.sv` | Demultiplexes byte stream into banked weight arrays and reassembles 32-bit biases |
| `result_streamer.sv` | Serializes 10 × 32-bit class logits to AXI-Stream out and extracts argmax class index |
| `mac_lane.sv` | Signed 8-bit MAC lane with functional zero-gating and combinational operand isolation |
| `mac_array_6lane.sv` | 6-lane broadcast MAC array for Conv1 and FC layers (output-channel parallel) |
| `mac_array_6lane_conv2.sv` | 6-lane input-channel-parallel MAC array with balanced 2-level adder-tree reduction |
| `maxpool2x2.sv` | Combinational 4-input 8-bit signed maximum comparator for 2 × 2 max-pooling |
| `lenet5_golden_model.py` | Bit-exact Python reference model, tensor exporter, and sparsity profiling script |
| `lenet5_constraints.xdc` | Dual-clock XDC constraint file with asynchronous clock groups for synthesis/STA |

### Verification Testbenches

| **Testbench** | **Description** |
|---|---|
| `tb_lenet5_axi_wrapper_stage4.sv` | Full subsystem end-to-end test: AXI-Stream weights/image in, AXI-Lite start, stream logits out |
| `tb_lenet5_axi_wrapper_stage3.sv` | Integration Stage 3: AXI-Stream weight/bias configuration and banked-memory verification |
| `tb_lenet5_axi_wrapper_stage2.sv` | Integration Stage 2: AXI-Stream image loading and execution-trigger testbench |
| `tb_lenet5_axi_wrapper.sv` | Integration Stage 1: AXI4-Lite register write/read, start-pulse derivation, and status polling |
| `tb_lenet5_top.sv` | Full-network standalone compute-engine regression testbench (`image_mem` → `fc3_logits`) |
| `tb_mac_lane.sv` | Single MAC-lane layer-scale bit-exact regression across full Conv1 operations |
| `tb_mac_array_6lane.sv` | 6-lane broadcast MAC-array Conv1 bit-exact regression (784 positions × 6 channels) |
| `tb_mac_array_6lane_conv2.sv` | Conv2 input-channel-parallel MAC-array and adder-tree bit-exact regression |
| `tb_pool1.sv` | Pool1 2 × 2 max-pooling layer bit-exact validation (1,176 outputs checked) |
| `tb_pool2.sv` | Pool2 2 × 2 max-pooling layer bit-exact validation (400 outputs checked) |
| `tb_fc1.sv` | FC1 layer bit-exact regression (120 outputs across 20 passes of 6 lanes) |
| `tb_fc2.sv` | FC2 layer bit-exact regression (84 outputs across 14 passes of 6 lanes) |
| `tb_fc3.sv` | FC3 layer bit-exact regression with partial-pass masking (10 logits checked) |
| `tb_axi4_lite_slave.sv` | AXI4-Lite protocol-compliance test: independent AW/W, SLVERR protection, and registers |
| `tb_axi4_stream_in.sv` | AXI4-Stream input-adapter testbench with backpressure and FIFO fill/drain checks |
| `tb_axi4_stream_out.sv` | AXI4-Stream output-adapter testbench with downstream backpressure and stall injection |
| `tb_async_fifo.sv` | Dual-clock asynchronous FIFO testbench with mismatched clock frequencies and capacity checks |
| `tb_sync_2ff.sv` | 2-FF synchronizer testbench verifying narrow-pulse capture and metastability resolution |
| `tb_req_ack_cdc.sv` | Multi-bit request-acknowledge CDC handshake testbench verifying bus stability |
| `tb_image_loader.sv` | Image-loader unit testbench verifying sequential address generation and TLAST framing |
| `tb_weight_loader_decode.sv` | Weight-loader address-decoder unit testbench checking array/bank/offset mapping |

---

## 3. Register Map (AXI4-Lite)

The control and status interface occupies a 32-bit aligned memory-mapped region.

| **Offset** | **Register Name** | **Access** | **Bit Field** | **Description** |
|---|---|---|---|---|
| `0x00` | **CONTROL** | R/W | `[0]` | `start` — pulse high to initiate an inference cycle |
| `0x00` | **CONTROL** | R/W | `[1]` | `soft_reset` — resets accelerator datapath |
| `0x00` | **CONTROL** | R/W | `[2]` | `weight_load_mode` — selects incoming stream routing (`0` = Image, `1` = Weights/Biases) |
| `0x00` | **CONTROL** | R/W | `[31:3]` | Reserved |
| `0x04` | **STATUS** | R-only | `[0]` | `busy` — high while accelerator core executes an inference |
| `0x04` | **STATUS** | R-only | `[1]` | `done` — set upon completion; holds until cleared by next start |
| `0x04` | **STATUS** | R-only | `[2]` | `ready` — high when system is idle and receptive to commands |
| `0x04` | **STATUS** | R-only | `[3]` | `weight_loaded` — set after all weight/bias packets commit |
| `0x04` | **STATUS** | R-only | `[31:4]` | Reserved |
| `0x08` | **CONFIG** | R/W | `[31:0]` | General configuration register crossed via `req_ack_cdc` |
| `0x0C` | **RESULT** | R-only | `[3:0]` | Argmax predicted class label (`0`–`9`) |
| `0x0C` | **RESULT** | R-only | `[31:4]` | Reserved. Invalid read returns `SLVERR` while computation is active. |

---

## 4. Vivado Simulation & Verification Guide

All simulation suites are verified using **AMD Xilinx Vivado** (Vivado Simulator / `xsim`).

### Step 1: Create a Vivado Project

1. Open Vivado and select **Create Project** → **RTL Project**.
2. Check **Do not specify sources at this time**.
3. Select your target device (e.g., Artix-7 `xc7a35tcpg236-1` or equivalent) and click **Finish**.

### Step 2: Add Design Sources

1. Under the **Flow Navigator**, click **Add Sources** → **Add or create design sources**.
2. Click **Add Files** and select all hardware design files (`.sv`):

```text
lenet5_axi_wrapper.sv
lenet5_top.sv
axi4_lite_slave.sv
axi4_stream_in.sv
axi4_stream_out.sv
async_fifo.sv
sync_2ff.sv
req_ack_cdc.sv
image_loader.sv
weight_loader.sv
result_streamer.sv
mac_lane.sv
mac_array_6lane.sv
mac_array_6lane_conv2.sv
maxpool2x2.sv
```

3. Set `lenet5_axi_wrapper` as the top module for the complete subsystem, or `lenet5_top` if testing the core in isolation.

### Step 3: Add Simulation Testbenches

1. Click **Add Sources** → **Add or create simulation sources**.
2. Add the desired testbench from the manifest (for example, `tb_lenet5_axi_wrapper_stage4.sv` for full subsystem test, `tb_lenet5_top.sv` for standalone compute, or any unit/layer testbench).
3. In the Sources hierarchy, right-click the testbench you wish to run and select **Set as Top**.

### Step 4: Add Memory Initialization & Golden Vector (`.hex`) Files

The testbenches load images, weights, biases, and reference golden outputs via `$readmemh`.

| **Reference File** | **Dimensions** | **Data Type** | **Description** |
|---|---|---|---|
| `input_image.hex` | 32 × 32 (1,024 B) | 8-bit signed | Input image stimulus streamed into the accelerator via AXI4-Stream. |
| `conv1_weights.hex` / `conv1_bias.hex` | 150 B / 6 words | 8-bit / 32-bit | Conv1 layer filter kernels and accumulator biases. |
| `expected_conv1_act.hex` | 6 × 28 × 28 (4,704 B) | 8-bit signed | Bit-exact reference for Conv1 outputs after ReLU clamp and `>>> 7` shift. |
| `expected_pool1_act.hex` | 6 × 14 × 14 (1,176 B) | 8-bit signed | Bit-exact reference for Pool1 2 × 2 max-pooling outputs. |
| `conv2_weights.hex` / `conv2_bias.hex` | 2,400 B / 16 words | 8-bit / 32-bit | Conv2 layer filter kernels and accumulator biases. |
| `expected_conv2_act.hex` | 16 × 10 × 10 (1,600 B) | 8-bit signed | Bit-exact reference for Conv2 adder-tree outputs after ReLU clamp. |
| `expected_pool2_act.hex` | 16 × 5 × 5 (400 B) | 8-bit signed | Bit-exact reference for Pool2 2 × 2 max-pooling outputs. |
| `fc1_weights.hex` / `fc1_bias.hex` | 48,000 B / 120 words | 8-bit / 32-bit | FC1 weights and biases (reused broadcast datapath). |
| `expected_fc1_act.hex` | 120 B (120 × 1) | 8-bit signed | Bit-exact reference for FC1 hidden-layer activations. |
| `fc2_weights.hex` / `fc2_bias.hex` | 10,080 B / 84 words | 8-bit / 32-bit | FC2 weights and biases. |
| `expected_fc2_act.hex` | 84 B (84 × 1) | 8-bit signed | Bit-exact reference for FC2 hidden-layer activations. |
| `fc3_weights.hex` / `fc3_bias.hex` | 840 B / 10 words | 8-bit / 32-bit | FC3 output classification weights and biases. |
| `expected_fc3_logits.hex` | 10 words (40 B) | 32-bit signed | Raw accumulated logits compared bit-exact against RTL output stream and RESULT register. |

1. Click **Add Sources** → **Add or create simulation sources**.
2. Click **Add Files**, change the file browser filter to **All Files (*)**, and select all `.hex` files listed above.

> **Simulation Working Directory Setup**
>
> When running behavioral simulation in Vivado (`xsim`), the simulator executes inside `<project_dir>.sim/sim_1/behav/xsim/`.
>
> Ensure all `*.hex` files are copied into that directory so `$readmemh` statements resolve properly during initialization.
>
> Alternatively, execute this command in the Vivado Tcl Console before launching simulation:
>
> ```tcl
> foreach f [glob -nocomplain {/path/to/hex_files/*.hex}] {
>     file copy -force $f [get_property SIM_RUNTIME_DIR [current_fileset -simset]]
> }
> ```

### Step 5: Run Behavioral Simulation

1. In the Flow Navigator, click **Run Simulation** → **Run Behavioral Simulation**.
2. Once the waveform window opens, click the **Run All** icon (or type `run -all` in the Vivado Tcl Console).
3. Allow the simulation to finish the full inference pass (~77k cycles).
4. Verify the Tcl Console log reports:

```text
*** FULL NETWORK TEST PASSED (100% Bit-Exact Match, all 10 logits) ***
```

> **Note:** Signed logit displays use `$signed(...)` to prevent unsigned hex interpretation in Vivado's console.

---

## 5. Power Optimization & Implementation Results

### 5.1 Zero-Gating & Operand Isolation Details

- **Location in Datapath:** Located directly in `mac_lane.sv` at the multiplier input boundary.

- **Dual-Tier Mechanism:**
  1. **Operand Isolation Multiplexers:** The control flag `do_mac = mac_valid && (act_in != '0)` gates isolation multiplexers. When `do_mac` is deasserted, `act_iso` and `weight_iso` are clamped to zero. Even if weight or activation memory buses toggle due to addressing updates in other lanes, zero transitions enter the multiplier core, keeping internal partial-product logic static.
  2. **Accumulation Issue-Skip:** Sequential accumulation occurs only when `do_mac == 1` or during `acc_clear`. For zero-valued activations, accumulation is skipped, holding `acc_reg` and asserting the `gated` flag for activity tracking.

- **Hardware Overhead:** Two 8-bit 2:1 multiplexers and an 8-input NOR equality-to-zero comparator per MAC lane. In synthesis, this translates to approximately 8–12 additional LUTs per lane, a negligible area overhead compared to the primary weight memory footprint.

### 5.2 Measured Post-ReLU Sparsity Profile

| **Layer** | **Zeros Gated** |
|---|---:|
| Conv1 | 67.5% |
| Conv2 | 45.7% |
| FC1 | 39.2% |
| FC2 | 60.8% |
| FC3 | 53.6% |
| **Network Average Sparsity** | **51.5%** |

### 5.3 Latency and Cycle Counts

- **Inference Execution Cycles:** **77,443 clock cycles** on the accelerator core clock domain (`clk`).

| **Layer / Operation** | **Cycles** | **Breakdown** |
|---|---:|---|
| Conv1 | 21,168 | 784 positions × 27 cycles |
| Pool1 | 2,352 | 1,176 positions × 2 cycles |
| Conv2 | 43,200 | 1,600 positions × 27 cycles |
| Pool2 | 800 | 400 positions × 2 cycles |
| FC1 | 8,040 | 20 passes × 402 cycles |
| FC2 | 1,708 | 14 passes × 122 cycles |
| FC3 | 172 | 2 passes × 86 cycles |
| FSM Overhead | 3 | IDLE, state handshakes, DONE pulse |

### 5.4 Parallel Speedup

- **Parallel Speedup:** Conv1 achieves a measured **6.0× speedup** over single-MAC execution (40,768 cycles vs. 244,608 cycles in standalone testbench mode).

### 5.5 Standalone Compute Module Synthesis

**Target:** AMD Xilinx Artix-7, 100 MHz

Synthesized using Vivado with:

```tcl
create_clock -period 10.000 [get_ports clk]
```

| **Module** | **Slice LUTs** | **Flip-Flops** | **Notes** |
|---|---:|---:|---|
| `mac_lane` | 98 | 33 | Includes operand-isolation muxes and accumulator registers |
| `mac_array_6lane` | 557 | 193 | 6-lane broadcast MAC array |
| `mac_array_6lane_conv2` | 702 | 193 | Includes unrolled 2-level adder tree |
| `maxpool2x2` | 36 | 0 | Purely combinational comparator network |

### 5.6 Timing Result

- **Design synthesized:** `lenet5_top` compute core
- **Target clock:** 100 MHz
- **Timing Slack (WNS):** **+7.169 ns**
- **Reported effective datapath Fmax:** **≈353 MHz**
- **Scope:** Compute engine only; the AXI4 and CDC wrapper is not included in this timing figure.

> The timing result above was obtained from synthesis of `lenet5_top`, not from the complete AXI4 + CDC subsystem.

---
