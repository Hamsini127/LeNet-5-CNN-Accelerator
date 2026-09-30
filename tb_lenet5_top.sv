// tb_lenet5_top.sv - End-to-end bit-exact testbench for the LeNet-5 core.

`timescale 1ns / 1ps

module tb_lenet5_top;

  logic clk, rst_n, start, ready, done;
  logic signed [9:0][31:0] fc3_logits;  
  logic signed [31:0] expected_fc3 [0:9];

  longint cycle_count;
  int errors;

  always #5 clk = ~clk;
  always @(posedge clk) if (rst_n) cycle_count++;

  lenet5_top dut (
    .clk(clk), .rst_n(rst_n), .start(start), .ready(ready), .done(done), .fc3_logits(fc3_logits),
    .image_wr_en(1'b0), .image_wr_addr(10'b0), .image_wr_data(8'b0), 
    .weight_wr_en(1'b0), .weight_wr_array_sel(3'b0), .weight_wr_bank_sel(3'b0), .weight_wr_offset(13'b0), .weight_wr_data(8'b0), .bias_wr_en(1'b0), .bias_wr_array_sel(3'b0), .bias_wr_idx(7'b0), .bias_wr_data(32'b0)
  );

  initial begin
    $readmemh("expected_fc3_logits.hex", expected_fc3);

    clk = 0; rst_n = 0; start = 0; cycle_count = 0;
    #20 rst_n = 1;
    #10;

    @(posedge clk); start = 1;
    @(posedge clk); start = 0;

    $display("[TB] Starting full LeNet-5 inference (image_mem -> fc3_logits)...");

    wait (done);
    #1;

    errors = 0;
    for (int i = 0; i < 10; i++) begin
      $display("logit[%0d]: got=%0d expected=%0d", i, $signed(fc3_logits[i]), $signed(expected_fc3[i]));
      if (fc3_logits[i] !== expected_fc3[i]) errors++;
    end

    if (errors == 0)
      $display("*** FULL NETWORK TEST PASSED (100%% Bit-Exact Match, all 10 logits) ***");
    else
      $display("*** FULL NETWORK TEST FAILED: %0d / 10 mismatches ***", errors);

    $display("[TB] Total cycles for full inference (input image -> final logits): %0d", cycle_count);

    $finish;
  end

  
  initial begin
    #50_000_000;
    $display("[TB] TIMEOUT -- FSM did not reach done.");
    $finish;
  end

endmodule
