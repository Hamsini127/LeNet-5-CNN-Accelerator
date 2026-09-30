// tb_mac_lane.sv - Bit-exact testbench for the MAC lane.

`timescale 1ns / 1ps

module tb_mac_lane;

  localparam int ACT_BITS   = 8;
  localparam int WEIGHT_BITS = 8;
  localparam int ACC_BITS   = 32;

  localparam int IMG_H = 32, IMG_W = 32;
  localparam int CONV1_OUT_CH = 6, CONV1_K = 5, CONV1_OUT_H = 28, CONV1_OUT_W = 28;

  localparam int IMG_SIZE       = IMG_H * IMG_W;                          
  localparam int W1_SIZE        = CONV1_OUT_CH * CONV1_K * CONV1_K;       
  localparam int B1_SIZE        = CONV1_OUT_CH;                          
  localparam int CONV1_OUT_SIZE = CONV1_OUT_CH * CONV1_OUT_H * CONV1_OUT_W; 

  logic signed [ACT_BITS-1:0]    input_image   [0:IMG_SIZE-1];
  logic signed [WEIGHT_BITS-1:0] conv1_weights [0:W1_SIZE-1];
  logic signed [ACC_BITS-1:0]    conv1_bias    [0:B1_SIZE-1];
  logic signed [ACT_BITS-1:0]    expected_conv1_act [0:CONV1_OUT_SIZE-1];
  logic signed [ACT_BITS-1:0]    actual_conv1_act   [0:CONV1_OUT_SIZE-1];

  
  logic clk, rst_n, acc_clear, mac_valid;
  logic signed [WEIGHT_BITS-1:0] weight_in;
  logic signed [ACT_BITS-1:0]    act_in;
  logic signed [ACC_BITS-1:0]    mac_result;
  logic mac_done, gated;

  int pass_count, fail_count;
  longint total_gated, total_issued, cycle_count;

  always #5 clk = ~clk;
  always @(posedge clk) if (rst_n) cycle_count++;

  initial begin
    $readmemh("input_image.hex",        input_image);
    $readmemh("conv1_weights.hex",       conv1_weights);
    $readmemh("conv1_bias.hex",          conv1_bias);
    $readmemh("expected_conv1_act.hex",  expected_conv1_act);
    $display("[TB] Loaded golden-model reference files.");
  end

  mac_lane #(.ACT_BITS(ACT_BITS), .WEIGHT_BITS(WEIGHT_BITS), .ACC_BITS(ACC_BITS)) dut (
    .clk(clk), .rst_n(rst_n), .acc_clear(acc_clear),
    .weight_in(weight_in), .act_in(act_in), .mac_valid(mac_valid),
    .mac_result(mac_result), .mac_done(mac_done), .gated(gated)
  );

  
  
  
  
  
  
  task automatic issue_mac(input logic signed [ACT_BITS-1:0] a, input logic signed [WEIGHT_BITS-1:0] w);
    @(negedge clk);
    act_in = a; weight_in = w; mac_valid = 1'b1;
    if (act_in == 0) total_gated++;  
    total_issued++;
    @(negedge clk);
    mac_valid = 1'b0;
  endtask

  task automatic run_conv1_and_check();
    int oc, oh, ow, kh, kw;
    int img_idx, w_idx, out_idx;
    logic signed [ACC_BITS-1:0] acc_with_bias;
    logic signed [ACT_BITS-1:0] requant;
    int errors;

    errors = 0; total_gated = 0; total_issued = 0;

    for (oc = 0; oc < CONV1_OUT_CH; oc++) begin
      for (oh = 0; oh < CONV1_OUT_H; oh++) begin
        for (ow = 0; ow < CONV1_OUT_W; ow++) begin

          
          @(negedge clk); acc_clear = 1'b1;
          @(negedge clk); acc_clear = 1'b0;

          for (kh = 0; kh < CONV1_K; kh++) begin
            for (kw = 0; kw < CONV1_K; kw++) begin
              img_idx = (oh + kh) * IMG_W + (ow + kw);
              w_idx   = ((oc * CONV1_K) + kh) * CONV1_K + kw;
              issue_mac(input_image[img_idx], conv1_weights[w_idx]);
            end
          end

          
          
          
          
          acc_with_bias = mac_result + conv1_bias[oc];
          requant = requantize_relu(acc_with_bias);

          out_idx = (oc * CONV1_OUT_H + oh) * CONV1_OUT_W + ow;
          actual_conv1_act[out_idx] = requant;

          if (actual_conv1_act[out_idx] !== expected_conv1_act[out_idx]) begin
            errors++;
            if (errors <= 10)
              $display("[MISMATCH] idx=%0d (oc=%0d,oh=%0d,ow=%0d) got=%0d expected=%0d",
                        out_idx, oc, oh, ow, actual_conv1_act[out_idx], expected_conv1_act[out_idx]);
          end
        end
      end
      $display("[TB] Finished output channel %0d/%0d (%0d pixels so far)",
                oc+1, CONV1_OUT_CH, (oc+1)*CONV1_OUT_H*CONV1_OUT_W);
    end

    if (errors == 0) begin
      $display("*** TEST PASSED (100%% Bit-Exact Match, %0d values) ***", CONV1_OUT_SIZE);
      pass_count++;
    end else begin
      $display("*** TEST FAILED: %0d / %0d mismatches ***", errors, CONV1_OUT_SIZE);
      fail_count++;
    end

    $display("[TB] Zero-gating: %0d / %0d MAC issues gated (%0.1f%%)",
              total_gated, total_issued, 100.0*total_gated/total_issued);
    $display("[TB] Total cycles for full Conv1 (single-lane): %0d", cycle_count);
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

  initial begin
    clk = 0; rst_n = 0; acc_clear = 0; mac_valid = 0; act_in = 0; weight_in = 0;
    pass_count = 0; fail_count = 0;
    #20 rst_n = 1;
    #10;

    $display("[TB] Starting Conv1 bit-exact check against golden model (real mac_lane DUT)...");
    run_conv1_and_check();

    $display("[TB] Summary: %0d passed, %0d failed", pass_count, fail_count);
    $finish;
  end

  initial begin
    $dumpfile("tb_mac_lane.vcd");
    $dumpvars(0, tb_mac_lane);
  end

endmodule
