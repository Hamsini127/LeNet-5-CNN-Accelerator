// tb_async_fifo.sv - Testbench for the asynchronous FIFO.

`timescale 1ns / 1ps

module tb_async_fifo;

  localparam int DATA_WIDTH = 8;
  localparam int DEPTH = 16;

  
  
  
  logic wr_clk = 0, rd_clk = 0;
  always #3.5 wr_clk = ~wr_clk;   
  always #6.0 rd_clk = ~rd_clk;   

  logic wr_rst_n, rd_rst_n, wr_en, rd_en, wr_full, rd_empty;
  logic [DATA_WIDTH-1:0] wr_data, rd_data;

  async_fifo #(.DATA_WIDTH(DATA_WIDTH), .DEPTH(DEPTH)) dut (
    .wr_clk(wr_clk), .wr_rst_n(wr_rst_n), .wr_en(wr_en), .wr_data(wr_data), .wr_full(wr_full),
    .rd_clk(rd_clk), .rd_rst_n(rd_rst_n), .rd_en(rd_en), .rd_data(rd_data), .rd_empty(rd_empty)
  );

  int errors;

  
  logic [DATA_WIDTH-1:0] expected_q [$];
  logic [DATA_WIDTH-1:0] received_q [$];

  task automatic write_byte(input logic [DATA_WIDTH-1:0] d);
    
    
    
    
    
    
    
    
    logic done;
    done = 1'b0;
    wr_en = 1'b0;
    while (!done) begin
      @(negedge wr_clk);
      if (!wr_full) begin
        wr_data = d;
        wr_en = 1'b1;
        done = 1'b1;
      end
    end
    @(negedge wr_clk);
    wr_en = 1'b0;
    expected_q.push_back(d);
  endtask

  task automatic read_byte();
    
    
    
    logic done;
    done = 1'b0;
    rd_en = 1'b0;
    while (!done) begin
      @(negedge rd_clk);
      if (!rd_empty) begin
        received_q.push_back(rd_data);
        rd_en = 1'b1;
        done = 1'b1;
      end
    end
    @(negedge rd_clk);
    rd_en = 1'b0;
  endtask

  initial begin
    wr_rst_n = 0; rd_rst_n = 0; wr_en = 0; rd_en = 0; wr_data = 0; errors = 0;
    #20 wr_rst_n = 1; rd_rst_n = 1;
    #20;

    
    $display("[TB] Test 1: writing 50 values across the FIFO (depth=%0d, forces wraparound)...", DEPTH);
    fork
      begin
        for (int i = 0; i < 50; i++) write_byte(i[7:0] ^ 8'hA5); 
      end
      begin
        for (int i = 0; i < 50; i++) read_byte();
      end
    join

    if (expected_q.size() != received_q.size()) begin
      $display("[FAIL] size mismatch: wrote %0d, read %0d", expected_q.size(), received_q.size());
      errors++;
    end else begin
      int mismatches;
      mismatches = 0;
      for (int i = 0; i < expected_q.size(); i++) begin
        if (expected_q[i] !== received_q[i]) begin
          mismatches++;
          if (mismatches <= 5)
            $display("[FAIL] idx=%0d wrote=%0d read=%0d", i, expected_q[i], received_q[i]);
        end
      end
      if (mismatches == 0) $display("[PASS] all 50 values received, in order, bit-exact");
      else begin $display("[FAIL] %0d/%0d mismatches", mismatches, expected_q.size()); errors++; end
    end

    
    $display("[TB] Test 2: fill to full...");
    for (int i = 0; i < DEPTH; i++) write_byte(8'hFF);
    #20;
    if (!wr_full) begin $display("[FAIL] wr_full not asserted after filling to DEPTH"); errors++; end
    else $display("[PASS] wr_full correctly asserted when full");

    $display("[TB] Test 2: drain to empty...");
    for (int i = 0; i < DEPTH; i++) read_byte();
    #20;
    if (!rd_empty) begin $display("[FAIL] rd_empty not asserted after draining fully"); errors++; end
    else $display("[PASS] rd_empty correctly asserted when empty");

    if (errors == 0)
      $display("*** TEST PASSED (async_fifo correct across mismatched clocks) ***");
    else
      $display("*** TEST FAILED: %0d error(s) ***", errors);

    $finish;
  end

  
  initial begin
    #1_000_000;
    $display("[TB] TIMEOUT");
    $finish;
  end

endmodule
