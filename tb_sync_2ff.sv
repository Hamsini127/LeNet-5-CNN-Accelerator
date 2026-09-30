// tb_sync_2ff.sv - Testbench for level and pulse synchronization.

`timescale 1ns / 1ps

module tb_sync_2ff;

  
  
  
  
  logic src_clk = 0, dst_clk = 0;
  always #1.5 src_clk = ~src_clk;   
  always #8.5 dst_clk = ~dst_clk;   

  logic src_rst_n, dst_rst_n;
  logic level_in, level_out;
  logic pulse_in, pulse_out;
  int pulse_out_count;
  int errors;

  sync_2ff #(.PULSE_MODE(0)) u_level_sync (
    .src_clk(src_clk), .src_rst_n(src_rst_n),
    .dst_clk(dst_clk), .dst_rst_n(dst_rst_n),
    .sig_in(level_in), .sig_out(level_out)
  );

  sync_2ff #(.PULSE_MODE(1)) u_pulse_sync (
    .src_clk(src_clk), .src_rst_n(src_rst_n),
    .dst_clk(dst_clk), .dst_rst_n(dst_rst_n),
    .sig_in(pulse_in), .sig_out(pulse_out)
  );

  always @(posedge dst_clk) if (pulse_out) pulse_out_count++;

  initial begin
    src_rst_n = 0; dst_rst_n = 0; level_in = 0; pulse_in = 0; pulse_out_count = 0; errors = 0;
    #20 src_rst_n = 1; dst_rst_n = 1;
    #20;

    
    @(posedge src_clk); level_in = 1;
    #50; 
    if (level_out !== 1) begin $display("[FAIL] level sync did not propagate 0->1"); errors++; end
    else $display("[PASS] level sync propagated 0->1");

    @(posedge src_clk); level_in = 0;
    #50;
    if (level_out !== 0) begin $display("[FAIL] level sync did not propagate 1->0"); errors++; end
    else $display("[PASS] level sync propagated 1->0");

    
    @(posedge src_clk); pulse_in = 1;
    @(posedge src_clk); pulse_in = 0; 
    #100; 

    if (pulse_out_count !== 1) begin
      $display("[FAIL] expected exactly 1 dst-domain pulse for 1 src pulse, got %0d", pulse_out_count);
      errors++;
    end else begin
      $display("[PASS] single narrow src pulse correctly produced exactly 1 dst pulse");
    end

    
    pulse_out_count = 0;
    for (int i = 0; i < 5; i++) begin
      @(posedge src_clk); pulse_in = 1;
      @(posedge src_clk); pulse_in = 0;
      #40; 
    end
    #50;

    if (pulse_out_count !== 5) begin
      $display("[FAIL] expected exactly 5 dst-domain pulses for 5 src pulses, got %0d", pulse_out_count);
      errors++;
    end else begin
      $display("[PASS] 5 spaced src pulses correctly produced exactly 5 dst pulses");
    end

    if (errors == 0)
      $display("*** TEST PASSED (all sync_2ff checks correct) ***");
    else
      $display("*** TEST FAILED: %0d error(s) ***", errors);

    $finish;
  end

endmodule
