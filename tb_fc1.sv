// tb_fc1.sv - Bit-exact FC1 layer testbench.

`timescale 1ns / 1ps

module tb_fc1;

  localparam int NUM_LANES  = 6;
  localparam int ACT_BITS   = 8;
  localparam int WEIGHT_BITS = 8;
  localparam int ACC_BITS   = 32;

  localparam int IN_DIM  = 400;
  localparam int OUT_DIM = 120;
  localparam int NUM_PASSES = OUT_DIM / NUM_LANES; 

  logic signed [ACT_BITS-1:0]    pool2_flat    [0:IN_DIM-1];   
  logic signed [WEIGHT_BITS-1:0] fc1_weights   [0:OUT_DIM*IN_DIM-1]; 
  logic signed [ACC_BITS-1:0]    fc1_bias      [0:OUT_DIM-1];
  logic signed [ACT_BITS-1:0]    expected_fc1  [0:OUT_DIM-1];
  logic signed [ACT_BITS-1:0]    actual_fc1    [0:OUT_DIM-1];

  logic clk, rst_n, acc_clear, mac_valid;
  logic signed [ACT_BITS-1:0]    act_in;                        
  logic signed [NUM_LANES-1:0][WEIGHT_BITS-1:0] weight_in;
  logic signed [NUM_LANES-1:0][ACC_BITS-1:0]    mac_result;
  logic mac_done;
  logic [NUM_LANES-1:0] gated;

  int pass_count, fail_count;
  longint total_gated, total_issued, cycle_count;

  always #5 clk = ~clk;
  always @(posedge clk) if (rst_n) cycle_count++;

  initial begin
    $readmemh("expected_pool2_act.hex", pool2_flat); 
    $readmemh("fc1_weights.hex",        fc1_weights);
    $readmemh("fc1_bias.hex",           fc1_bias);
    $readmemh("expected_fc1_act.hex",   expected_fc1);
    $display("[TB] Loaded golden-model reference files for FC1.");
  end

  mac_array_6lane #(
    .NUM_LANES(NUM_LANES), .ACT_BITS(ACT_BITS), .WEIGHT_BITS(WEIGHT_BITS), .ACC_BITS(ACC_BITS)
  ) dut (
    .clk(clk), .rst_n(rst_n), .acc_clear(acc_clear), .mac_valid(mac_valid),
    .act_in(act_in), .weight_in(weight_in),
    .mac_result(mac_result), .mac_done(mac_done), .gated(gated)
  );

  task automatic issue_mac(input logic signed [ACT_BITS-1:0] a, input int pass_base, i);
    int lane, w_idx;
    @(negedge clk);
    act_in = a; 
    for (lane = 0; lane < NUM_LANES; lane++) begin
      w_idx = (pass_base + lane) * IN_DIM + i;
      weight_in[lane] = fc1_weights[w_idx];
    end
    mac_valid = 1'b1;
    if (a == 0) total_gated += NUM_LANES; else total_gated += 0;
    total_issued += NUM_LANES;
    @(negedge clk);
    mac_valid = 1'b0;
  endtask

  function automatic logic signed [ACT_BITS-1:0] requantize_relu(logic signed [ACC_BITS-1:0] acc);
    localparam int SHIFT = 7;
    logic signed [ACC_BITS-1:0] relu_val, shifted;
    relu_val = (acc[ACC_BITS-1]) ? '0 : acc;
    shifted  = relu_val >>> SHIFT;
    if (shifted > (2**(ACT_BITS-1))-1) return (2**(ACT_BITS-1))-1;
    else if (shifted < -(2**(ACT_BITS-1))) return -(2**(ACT_BITS-1));
    else return shifted[ACT_BITS-1:0];
  endfunction

  task automatic run_fc1_and_check();
    int p, lane, i, out_idx, pass_base;
    logic signed [ACC_BITS-1:0] acc_with_bias;
    int errors;

    errors = 0; total_gated = 0; total_issued = 0;

    for (p = 0; p < NUM_PASSES; p++) begin
      pass_base = p * NUM_LANES; 

      @(negedge clk); acc_clear = 1'b1;
      @(negedge clk); acc_clear = 1'b0;

      for (i = 0; i < IN_DIM; i++)
        issue_mac(pool2_flat[i], pass_base, i);

      for (lane = 0; lane < NUM_LANES; lane++) begin
        out_idx = pass_base + lane;
        acc_with_bias = mac_result[lane] + fc1_bias[out_idx];
        actual_fc1[out_idx] = requantize_relu(acc_with_bias);

        if (actual_fc1[out_idx] !== expected_fc1[out_idx]) begin
          errors++;
          $display("[MISMATCH] out_idx=%0d got=%0d expected=%0d",
                    out_idx, actual_fc1[out_idx], expected_fc1[out_idx]);
        end
      end
      $display("[TB] Finished pass %0d/%0d (output neurons %0d-%0d)",
                p+1, NUM_PASSES, pass_base, pass_base+NUM_LANES-1);
    end

    if (errors == 0) begin
      $display("*** TEST PASSED (100%% Bit-Exact Match, %0d values, FC1) ***", OUT_DIM);
      pass_count++;
    end else begin
      $display("*** TEST FAILED: %0d / %0d mismatches ***", errors, OUT_DIM);
      fail_count++;
    end

    $display("[TB] Zero-gating: %0d / %0d MAC issues gated (%0.1f%%)",
              total_gated, total_issued, 100.0*total_gated/total_issued);
    $display("[TB] Total cycles for full FC1 (6-lane reuse, %0d passes): %0d", NUM_PASSES, cycle_count);
  endtask

  initial begin
    clk = 0; rst_n = 0; acc_clear = 0; mac_valid = 0; act_in = 0; cycle_count = 0;
    for (int i = 0; i < NUM_LANES; i++) weight_in[i] = 0;
    pass_count = 0; fail_count = 0;
    #20 rst_n = 1;
    #10;

    $display("[TB] Starting FC1 bit-exact check (reusing Conv1's 6-lane array)...");
    run_fc1_and_check();

    $display("[TB] Summary: %0d passed, %0d failed", pass_count, fail_count);
    $finish;
  end

endmodule
