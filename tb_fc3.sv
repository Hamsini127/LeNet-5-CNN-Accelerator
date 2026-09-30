// tb_fc3.sv - Bit-exact FC3 layer testbench.

`timescale 1ns / 1ps

module tb_fc3;

  localparam int NUM_LANES  = 6;
  localparam int ACT_BITS   = 8;
  localparam int WEIGHT_BITS = 8;
  localparam int ACC_BITS   = 32;

  localparam int IN_DIM  = 84;
  localparam int OUT_DIM = 10;
  
  
  localparam int NUM_PASSES = (OUT_DIM + NUM_LANES - 1) / NUM_LANES;

  logic signed [ACT_BITS-1:0]    fc2_out_flat  [0:IN_DIM-1];
  logic signed [WEIGHT_BITS-1:0] fc3_weights   [0:OUT_DIM*IN_DIM-1]; 
  logic signed [ACC_BITS-1:0]    fc3_bias      [0:OUT_DIM-1];
  logic signed [ACC_BITS-1:0]    expected_fc3  [0:OUT_DIM-1]; 
  logic signed [ACC_BITS-1:0]    actual_fc3    [0:OUT_DIM-1];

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
    $readmemh("expected_fc2_act.hex", fc2_out_flat); 
    $readmemh("fc3_weights.hex",      fc3_weights);
    $readmemh("fc3_bias.hex",         fc3_bias);
    $readmemh("expected_fc3_logits.hex", expected_fc3);
    $display("[TB] Loaded golden-model reference files for FC3.");
  end

  mac_array_6lane #(
    .NUM_LANES(NUM_LANES), .ACT_BITS(ACT_BITS), .WEIGHT_BITS(WEIGHT_BITS), .ACC_BITS(ACC_BITS)
  ) dut (
    .clk(clk), .rst_n(rst_n), .acc_clear(acc_clear), .mac_valid(mac_valid),
    .act_in(act_in), .weight_in(weight_in),
    .mac_result(mac_result), .mac_done(mac_done), .gated(gated)
  );

  
  
  
  
  task automatic issue_mac(input logic signed [ACT_BITS-1:0] a, input int pass_base, i, active_lanes);
    int lane, w_idx;
    @(negedge clk);
    act_in = a;
    for (lane = 0; lane < NUM_LANES; lane++) begin
      if (lane < active_lanes) begin
        w_idx = (pass_base + lane) * IN_DIM + i;
        weight_in[lane] = fc3_weights[w_idx];
      end else begin
        weight_in[lane] = '0; 
      end
    end
    mac_valid = 1'b1;
    if (a == 0) total_gated += active_lanes; else total_gated += 0; 
    total_issued += active_lanes;
    @(negedge clk);
    mac_valid = 1'b0;
  endtask

  task automatic run_fc3_and_check();
    int p, lane, i, out_idx, pass_base, active_lanes;
    logic signed [ACC_BITS-1:0] acc_with_bias;
    int errors;

    errors = 0; total_gated = 0; total_issued = 0;

    for (p = 0; p < NUM_PASSES; p++) begin
      pass_base = p * NUM_LANES;
      
      active_lanes = (pass_base + NUM_LANES <= OUT_DIM) ? NUM_LANES : (OUT_DIM - pass_base);

      @(negedge clk); acc_clear = 1'b1;
      @(negedge clk); acc_clear = 1'b0;

      for (i = 0; i < IN_DIM; i++)
        issue_mac(fc2_out_flat[i], pass_base, i, active_lanes);

      
      
      
      for (lane = 0; lane < active_lanes; lane++) begin
        out_idx = pass_base + lane;
        acc_with_bias = mac_result[lane] + fc3_bias[out_idx]; 
        actual_fc3[out_idx] = acc_with_bias;

        if (actual_fc3[out_idx] !== expected_fc3[out_idx]) begin
          errors++;
          $display("[MISMATCH] out_idx=%0d got=%0d expected=%0d",
                    out_idx, actual_fc3[out_idx], expected_fc3[out_idx]);
        end
      end
      $display("[TB] Finished pass %0d/%0d (output neurons %0d-%0d, %0d active lanes)",
                p+1, NUM_PASSES, pass_base, pass_base+active_lanes-1, active_lanes);
    end

    if (errors == 0) begin
      $display("*** TEST PASSED (100%% Bit-Exact Match, %0d values, FC3 logits) ***", OUT_DIM);
      pass_count++;
    end else begin
      $display("*** TEST FAILED: %0d / %0d mismatches ***", errors, OUT_DIM);
      fail_count++;
    end

    $display("[TB] Zero-gating: %0d / %0d MAC issues gated (%0.1f%%)",
              total_gated, total_issued, 100.0*total_gated/total_issued);
    $display("[TB] Total cycles for full FC3 (6-lane reuse, %0d passes, partial last): %0d",
              NUM_PASSES, cycle_count);
  endtask

  initial begin
    clk = 0; rst_n = 0; acc_clear = 0; mac_valid = 0; act_in = 0; cycle_count = 0;
    for (int i = 0; i < NUM_LANES; i++) weight_in[i] = 0;
    pass_count = 0; fail_count = 0;
    #20 rst_n = 1;
    #10;

    $display("[TB] Starting FC3 bit-exact check (partial-lane final pass)...");
    run_fc3_and_check();

    $display("[TB] Summary: %0d passed, %0d failed", pass_count, fail_count);
    $finish;
  end

endmodule
