// tb_mac_array_6lane_conv2.sv - Bit-exact testbench for the six-lane Conv2 array.

`timescale 1ns / 1ps

module tb_mac_array_6lane_conv2;

  localparam int NUM_LANES   = 6;   
  localparam int OUT_CH      = 16;  
  localparam int ACT_BITS    = 8;
  localparam int WEIGHT_BITS = 8;
  localparam int ACC_BITS    = 32;

  localparam int IN_H = 14, IN_W = 14, K = 5, OUT_H = 10, OUT_W = 10;

  localparam int IN_SIZE       = NUM_LANES * IN_H * IN_W;       
  localparam int W_SIZE        = OUT_CH * NUM_LANES * K * K;    
  localparam int B_SIZE        = OUT_CH;                        
  localparam int OUT_SIZE      = OUT_CH * OUT_H * OUT_W;         

  logic signed [ACT_BITS-1:0]    pool1_act     [0:IN_SIZE-1];   
  logic signed [WEIGHT_BITS-1:0] conv2_weights [0:W_SIZE-1];
  logic signed [ACC_BITS-1:0]    conv2_bias    [0:B_SIZE-1];
  logic signed [ACT_BITS-1:0]    expected_conv2_act [0:OUT_SIZE-1];
  logic signed [ACT_BITS-1:0]    actual_conv2_act   [0:OUT_SIZE-1];

  logic clk, rst_n, acc_clear, mac_valid;
  logic signed [NUM_LANES-1:0][ACT_BITS-1:0]    act_in;
  logic signed [NUM_LANES-1:0][WEIGHT_BITS-1:0] weight_in;
  logic signed [ACC_BITS-1:0] sum_result;
  logic mac_done;
  logic [NUM_LANES-1:0] gated;

  int pass_count, fail_count;
  longint total_gated, total_issued, cycle_count;

  always #5 clk = ~clk;
  always @(posedge clk) if (rst_n) cycle_count++;

  initial begin
    $readmemh("expected_pool1_act.hex", pool1_act);   
    $readmemh("conv2_weights.hex",      conv2_weights);
    $readmemh("conv2_bias.hex",         conv2_bias);
    $readmemh("expected_conv2_act.hex", expected_conv2_act);
    $display("[TB] Loaded golden-model reference files for Conv2.");
  end

  mac_array_6lane_conv2 #(
    .NUM_LANES(NUM_LANES), .ACT_BITS(ACT_BITS), .WEIGHT_BITS(WEIGHT_BITS), .ACC_BITS(ACC_BITS)
  ) dut (
    .clk(clk), .rst_n(rst_n), .acc_clear(acc_clear), .mac_valid(mac_valid),
    .act_in(act_in), .weight_in(weight_in),
    .sum_result(sum_result), .mac_done(mac_done), .gated(gated)
  );

  task automatic issue_mac_all_lanes(input int oc, oh, ow, kh, kw);
    int ic, img_idx, w_idx;
    @(negedge clk);
    for (ic = 0; ic < NUM_LANES; ic++) begin
      img_idx = ic * IN_H * IN_W + (oh + kh) * IN_W + (ow + kw);
      w_idx   = ((oc * NUM_LANES + ic) * K + kh) * K + kw;
      act_in[ic]    = pool1_act[img_idx];
      weight_in[ic] = conv2_weights[w_idx];
      if (pool1_act[img_idx] == 0) total_gated++;
      total_issued++;
    end
    mac_valid = 1'b1;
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

  task automatic run_conv2_and_check();
    int oc, oh, ow, kh, kw, out_idx;
    logic signed [ACC_BITS-1:0] acc_with_bias;
    int errors;

    errors = 0; total_gated = 0; total_issued = 0;

    for (oc = 0; oc < OUT_CH; oc++) begin
      for (oh = 0; oh < OUT_H; oh++) begin
        for (ow = 0; ow < OUT_W; ow++) begin

          @(negedge clk); acc_clear = 1'b1;
          @(negedge clk); acc_clear = 1'b0;

          for (kh = 0; kh < K; kh++)
            for (kw = 0; kw < K; kw++)
              issue_mac_all_lanes(oc, oh, ow, kh, kw);

          
          
          acc_with_bias = sum_result + conv2_bias[oc];
          out_idx = (oc * OUT_H + oh) * OUT_W + ow;
          actual_conv2_act[out_idx] = requantize_relu(acc_with_bias);

          if (actual_conv2_act[out_idx] !== expected_conv2_act[out_idx]) begin
            errors++;
            if (errors <= 10)
              $display("[MISMATCH] idx=%0d (oc=%0d,oh=%0d,ow=%0d) got=%0d expected=%0d",
                        out_idx, oc, oh, ow, actual_conv2_act[out_idx], expected_conv2_act[out_idx]);
          end
        end
      end
      $display("[TB] Finished output channel %0d/%0d", oc+1, OUT_CH);
    end

    if (errors == 0) begin
      $display("*** TEST PASSED (100%% Bit-Exact Match, %0d values, Conv2) ***", OUT_SIZE);
      pass_count++;
    end else begin
      $display("*** TEST FAILED: %0d / %0d mismatches ***", errors, OUT_SIZE);
      fail_count++;
    end

    $display("[TB] Zero-gating: %0d / %0d MAC issues gated (%0.1f%%)",
              total_gated, total_issued, 100.0*total_gated/total_issued);
    $display("[TB] Total cycles for full Conv2 (6-lane, input-channel-parallel): %0d", cycle_count);
  endtask

  initial begin
    clk = 0; rst_n = 0; acc_clear = 0; mac_valid = 0; cycle_count = 0;
    for (int i = 0; i < NUM_LANES; i++) begin act_in[i] = 0; weight_in[i] = 0; end
    pass_count = 0; fail_count = 0;
    #20 rst_n = 1;
    #10;

    $display("[TB] Starting Conv2 bit-exact check (input-channel-parallel)...");
    run_conv2_and_check();

    $display("[TB] Summary: %0d passed, %0d failed", pass_count, fail_count);
    $finish;
  end

endmodule
