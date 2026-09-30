// tb_pool1.sv - Bit-exact testbench for Pool1.

`timescale 1ns / 1ps

module tb_pool1;

  localparam int DATA_BITS = 8;
  localparam int CH = 6, IN_H = 28, IN_W = 28, OUT_H = 14, OUT_W = 14;

  localparam int IN_SIZE  = CH * IN_H * IN_W;   
  localparam int OUT_SIZE = CH * OUT_H * OUT_W; 

  logic signed [DATA_BITS-1:0] conv1_act        [0:IN_SIZE-1];   
  logic signed [DATA_BITS-1:0] expected_pool1    [0:OUT_SIZE-1];
  logic signed [DATA_BITS-1:0] actual_pool1      [0:OUT_SIZE-1];

  logic signed [DATA_BITS-1:0] in00, in01, in10, in11;
  logic signed [DATA_BITS-1:0] out_max;

  int errors;

  maxpool2x2 #(.DATA_BITS(DATA_BITS)) dut (
    .in00(in00), .in01(in01), .in10(in10), .in11(in11), .out_max(out_max)
  );

  initial begin
    $readmemh("expected_conv1_act.hex", conv1_act);   
    $readmemh("expected_pool1_act.hex", expected_pool1);
    $display("[TB] Loaded conv1 output and pool1 reference.");

    errors = 0;

    for (int c = 0; c < CH; c++) begin
      for (int oh = 0; oh < OUT_H; oh++) begin
        for (int ow = 0; ow < OUT_W; ow++) begin
          int base_row, base_col, idx00, idx01, idx10, idx11, out_idx;
          base_row = oh * 2;
          base_col = ow * 2;
          idx00 = (c * IN_H + base_row)     * IN_W + base_col;
          idx01 = (c * IN_H + base_row)     * IN_W + base_col + 1;
          idx10 = (c * IN_H + base_row + 1) * IN_W + base_col;
          idx11 = (c * IN_H + base_row + 1) * IN_W + base_col + 1;

          in00 = conv1_act[idx00]; in01 = conv1_act[idx01];
          in10 = conv1_act[idx10]; in11 = conv1_act[idx11];
          #1; 

          out_idx = (c * OUT_H + oh) * OUT_W + ow;
          actual_pool1[out_idx] = out_max;

          if (actual_pool1[out_idx] !== expected_pool1[out_idx]) begin
            errors++;
            if (errors <= 10)
              $display("[MISMATCH] idx=%0d (c=%0d,oh=%0d,ow=%0d) got=%0d expected=%0d",
                        out_idx, c, oh, ow, actual_pool1[out_idx], expected_pool1[out_idx]);
          end
        end
      end
    end

    if (errors == 0)
      $display("*** TEST PASSED (100%% Bit-Exact Match, %0d values, Pool1) ***", OUT_SIZE);
    else
      $display("*** TEST FAILED: %0d / %0d mismatches ***", errors, OUT_SIZE);

    $finish;
  end

endmodule
