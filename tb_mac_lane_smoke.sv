// tb_mac_lane_smoke.sv - Small smoke test for the MAC lane.

`timescale 1ns/1ps
module tb_mac_lane_smoke;

  logic clk, rst_n, acc_clear, mac_valid;
  logic signed [7:0] weight_in, act_in;
  logic signed [31:0] mac_result;
  logic mac_done, gated;

  mac_lane #(.ACT_BITS(8), .WEIGHT_BITS(8), .ACC_BITS(32)) dut (
    .clk(clk), .rst_n(rst_n), .acc_clear(acc_clear),
    .weight_in(weight_in), .act_in(act_in), .mac_valid(mac_valid),
    .mac_result(mac_result), .mac_done(mac_done), .gated(gated)
  );

  always #5 clk = ~clk;

  int errors = 0;

  task automatic check(string label, logic signed [31:0] got, logic signed [31:0] exp);
    if (got !== exp) begin
      $display("[FAIL] %s: got=%0d expected=%0d", label, got, exp);
      errors++;
    end else begin
      $display("[PASS] %s: %0d", label, got);
    end
  endtask

  initial begin
    clk = 0; rst_n = 0; acc_clear = 0; mac_valid = 0; weight_in = 0; act_in = 0;
    #12 rst_n = 1;
    #10;

    
    @(negedge clk); acc_clear = 1; #1; @(negedge clk); acc_clear = 0;
    @(negedge clk); act_in = 3; weight_in = 5; mac_valid = 1;
    @(negedge clk); mac_valid = 0;
    #1;
    check("basic 3*5", mac_result, 15);

    
    @(negedge clk); act_in = 4; weight_in = 2; mac_valid = 1;
    @(negedge clk); mac_valid = 0;
    #1;
    check("accumulate +8 -> 23", mac_result, 23);

    
    @(negedge clk); act_in = 0; weight_in = 99; mac_valid = 1;
    @(negedge clk);
    if (!gated) begin
      $display("[FAIL] gated flag not set on zero activation operand");
      errors++;
    end else begin
      $display("[PASS] gated flag correctly set on zero operand");
    end
    mac_valid = 0;
    #1;
    check("accumulator unchanged after gated cycle", mac_result, 23);

    
    @(negedge clk); act_in = -4; weight_in = 3; mac_valid = 1;
    @(negedge clk); mac_valid = 0;
    #1;
    check("signed operand 23 + (-12) -> 11", mac_result, 11);

    
    @(negedge clk); acc_clear = 1;
    @(negedge clk); acc_clear = 0;
    #1;
    check("acc_clear resets to 0", mac_result, 0);

    if (errors == 0)
      $display("*** SMOKE TEST PASSED (all checks bit-exact) ***");
    else
      $display("*** SMOKE TEST FAILED: %0d error(s) ***", errors);

    $finish;
  end
endmodule
