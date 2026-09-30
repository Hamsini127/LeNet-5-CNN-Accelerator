// tb_req_ack_cdc.sv - Testbench for the request/acknowledge CDC block.

`timescale 1ns / 1ps

module tb_req_ack_cdc;

  localparam int WIDTH = 32;

  
  
  logic src_clk = 0, dst_clk = 0;
  always #4.0 src_clk = ~src_clk;   
  always #6.5 dst_clk = ~dst_clk;   

  logic src_rst_n, dst_rst_n;
  logic [WIDTH-1:0] src_data, dst_data;
  logic src_valid, src_busy, dst_valid;

  req_ack_cdc #(.WIDTH(WIDTH)) dut (
    .src_clk(src_clk), .src_rst_n(src_rst_n), .src_data(src_data), .src_valid(src_valid), .src_busy(src_busy),
    .dst_clk(dst_clk), .dst_rst_n(dst_rst_n), .dst_data(dst_data), .dst_valid(dst_valid)
  );

  int errors;
  logic [WIDTH-1:0] expected_q [$];
  logic [WIDTH-1:0] received_q [$];

  
  
  
  
  
  
  
  
  
  
  
  
  logic [WIDTH-1:0] data_hold_prev;
  logic handshake_in_progress_prev;
  always @(posedge src_clk) begin
    if (!src_rst_n) begin
      data_hold_prev <= '0;
      handshake_in_progress_prev <= 1'b0;
    end else begin
      if (handshake_in_progress_prev && (dut.data_hold !== data_hold_prev)) begin
        $display("[ASSERTION FAIL] data_hold changed while a handshake was in progress");
        errors++;
      end
      data_hold_prev <= dut.data_hold;
      handshake_in_progress_prev <= (dut.src_state == dut.S_REQ_HIGH || dut.src_state == dut.S_WAIT_ACK_LOW);
    end
  end

  task automatic send(input logic [WIDTH-1:0] d);
    @(negedge src_clk);
    while (src_busy) @(negedge src_clk); 
    src_data = d;
    src_valid = 1'b1;
    @(negedge src_clk);
    src_valid = 1'b0;
    expected_q.push_back(d);
  endtask

  always @(posedge dst_clk) begin
    if (dst_valid) received_q.push_back(dst_data);
  end

  initial begin
    src_rst_n = 0; dst_rst_n = 0; src_data = 0; src_valid = 0; errors = 0;
    #20 src_rst_n = 1; dst_rst_n = 1;
    #20;

    $display("[TB] Sending 10 sequential transfers, mismatched clocks...");
    for (int i = 0; i < 10; i++) begin
      send(32'hCAFE_0000 + i);
    end

    
    @(negedge src_clk);
    while (src_busy) @(negedge src_clk);
    #100;

    if (expected_q.size() != received_q.size()) begin
      $display("[FAIL] size mismatch: sent %0d, received %0d", expected_q.size(), received_q.size());
      errors++;
    end else begin
      int mismatches;
      mismatches = 0;
      for (int i = 0; i < expected_q.size(); i++) begin
        if (expected_q[i] !== received_q[i]) begin
          mismatches++;
          $display("[FAIL] idx=%0d sent=%h received=%h", i, expected_q[i], received_q[i]);
        end
      end
      if (mismatches == 0) $display("[PASS] all 10 transfers received, in order, bit-exact");
      else begin errors += mismatches; end
    end

    if (errors == 0)
      $display("*** TEST PASSED (req_ack_cdc correct, data stability SVA held throughout) ***");
    else
      $display("*** TEST FAILED: %0d error(s) ***", errors);

    $finish;
  end

  initial begin #200000; $display("[TB] TIMEOUT"); $finish; end

endmodule
