// tb_axi4_stream_in.sv - Testbench for the AXI4-Stream input adapter.

`timescale 1ns / 1ps

module tb_axi4_stream_in;

  logic s_axi_aclk = 0, core_clk = 0;
  always #4.0 s_axi_aclk = ~s_axi_aclk;  
  always #6.5 core_clk   = ~core_clk;    

  logic s_axi_aresetn, core_rst_n;
  logic [7:0] s_axis_tdata;
  logic s_axis_tvalid, s_axis_tlast, s_axis_tready;
  logic [7:0] core_rd_data;
  logic core_rd_last, core_rd_en, core_rd_empty;

  axi4_stream_in #(.FIFO_DEPTH(16)) dut (
    .s_axi_aclk(s_axi_aclk), .s_axi_aresetn(s_axi_aresetn),
    .s_axis_tdata(s_axis_tdata), .s_axis_tvalid(s_axis_tvalid), .s_axis_tlast(s_axis_tlast), .s_axis_tready(s_axis_tready),
    .core_clk(core_clk), .core_rst_n(core_rst_n),
    .core_rd_data(core_rd_data), .core_rd_last(core_rd_last), .core_rd_en(core_rd_en), .core_rd_empty(core_rd_empty)
  );

  int errors;
  logic [7:0] expected_data_q [$];
  logic       expected_last_q [$];
  logic [7:0] received_data_q [$];
  logic       received_last_q [$];

  
  
  task automatic axis_send(input logic [7:0] d, input logic last);
    logic done;
    done = 1'b0;
    while (!done) begin
      @(negedge s_axi_aclk);
      if (s_axis_tready) begin
        s_axis_tdata = d; s_axis_tvalid = 1'b1; s_axis_tlast = last;
        done = 1'b1;
      end
    end
    @(negedge s_axi_aclk);
    s_axis_tvalid = 1'b0;
    expected_data_q.push_back(d);
    expected_last_q.push_back(last);
  endtask

  task automatic core_receive();
    logic done;
    done = 1'b0;
    while (!done) begin
      @(negedge core_clk);
      if (!core_rd_empty) begin
        received_data_q.push_back(core_rd_data);
        received_last_q.push_back(core_rd_last);
        core_rd_en = 1'b1;
        done = 1'b1;
      end
    end
    @(negedge core_clk);
    core_rd_en = 1'b0;
  endtask

  initial begin
    s_axi_aresetn = 0; core_rst_n = 0;
    s_axis_tdata = 0; s_axis_tvalid = 0; s_axis_tlast = 0; core_rd_en = 0;
    errors = 0;
    #20 s_axi_aresetn = 1; core_rst_n = 1;
    #20;

    
    $display("[TB] Test 1: sending 20-byte frame across mismatched clocks...");
    fork
      begin
        for (int i = 0; i < 20; i++) axis_send(i[7:0] ^ 8'h5A, (i == 19));
      end
      begin
        for (int i = 0; i < 20; i++) core_receive();
      end
    join

    if (expected_data_q.size() != received_data_q.size()) begin
      $display("[FAIL] size mismatch: sent %0d, received %0d", expected_data_q.size(), received_data_q.size());
      errors++;
    end else begin
      int mism;
      mism = 0;
      for (int i = 0; i < expected_data_q.size(); i++) begin
        if (expected_data_q[i] !== received_data_q[i] || expected_last_q[i] !== received_last_q[i]) begin
          mism++;
          $display("[FAIL] idx=%0d sent(data=%h,last=%b) recv(data=%h,last=%b)",
                    i, expected_data_q[i], expected_last_q[i], received_data_q[i], received_last_q[i]);
        end
      end
      if (mism == 0) $display("[PASS] all 20 bytes + TLAST correctly propagated, in order, bit-exact");
      else begin errors += mism; end
    end

    
    $display("[TB] Test 2: backpressure check (fill without draining)...");
    fork
      begin
        for (int i = 0; i < 16; i++) axis_send(8'hFF, 1'b0);
      end
    join
    #20;
    if (s_axis_tready !== 1'b0) begin
      $display("[FAIL] s_axis_tready did not deassert when FIFO filled to capacity");
      errors++;
    end else begin
      $display("[PASS] s_axis_tready correctly deasserted under backpressure");
    end

    
    for (int i = 0; i < 16; i++) core_receive();

    if (errors == 0)
      $display("*** TEST PASSED (axi4_stream_in correct, TLAST + backpressure verified) ***");
    else
      $display("*** TEST FAILED: %0d error(s) ***", errors);

    $finish;
  end

  initial begin #200000; $display("[TB] TIMEOUT"); $finish; end

endmodule
