// tb_axi4_stream_out.sv - Testbench for the AXI4-Stream output adapter.

`timescale 1ns / 1ps

module tb_axi4_stream_out;

  logic core_clk = 0, m_axi_aclk = 0;
  always #6.5 core_clk   = ~core_clk;    
  always #4.0 m_axi_aclk = ~m_axi_aclk;  

  logic core_rst_n, m_axi_aresetn;
  logic [7:0] core_wr_data;
  logic core_wr_last, core_wr_en, core_wr_full;
  logic [7:0] m_axis_tdata;
  logic m_axis_tvalid, m_axis_tlast, m_axis_tready;

  axi4_stream_out #(.FIFO_DEPTH(16)) dut (
    .core_clk(core_clk), .core_rst_n(core_rst_n),
    .core_wr_data(core_wr_data), .core_wr_last(core_wr_last), .core_wr_en(core_wr_en), .core_wr_full(core_wr_full),
    .m_axi_aclk(m_axi_aclk), .m_axi_aresetn(m_axi_aresetn),
    .m_axis_tdata(m_axis_tdata), .m_axis_tvalid(m_axis_tvalid), .m_axis_tlast(m_axis_tlast), .m_axis_tready(m_axis_tready)
  );

  int errors;
  logic [7:0] expected_data_q [$];
  logic       expected_last_q [$];
  logic [7:0] received_data_q [$];
  logic       received_last_q [$];

  task automatic core_push(input logic [7:0] d, input logic last);
    logic done;
    done = 1'b0;
    while (!done) begin
      @(negedge core_clk);
      if (!core_wr_full) begin
        core_wr_data = d; core_wr_en = 1'b1; core_wr_last = last;
        done = 1'b1;
      end
    end
    @(negedge core_clk);
    core_wr_en = 1'b0;
    expected_data_q.push_back(d);
    expected_last_q.push_back(last);
  endtask

  
  
  
  
  
  
  task automatic axis_receive(input bit stall_first);
    logic done;
    int stall_cycles;
    stall_cycles = stall_first ? 3 : 0;
    done = 1'b0;
    m_axis_tready = 1'b0;
    while (!done) begin
      @(negedge m_axi_aclk);
      if (stall_cycles > 0) begin
        stall_cycles--;
      end else if (m_axis_tvalid) begin
        m_axis_tready = 1'b1;
        received_data_q.push_back(m_axis_tdata);
        received_last_q.push_back(m_axis_tlast);
        done = 1'b1;
      end
    end
    @(negedge m_axi_aclk);
    m_axis_tready = 1'b0;
  endtask

  initial begin
    core_rst_n = 0; m_axi_aresetn = 0;
    core_wr_data = 0; core_wr_en = 0; core_wr_last = 0; m_axis_tready = 0;
    errors = 0;
    #20 core_rst_n = 1; m_axi_aresetn = 1;
    #20;

    $display("[TB] Test 1: pushing 20-byte frame, receiver stalls periodically...");
    fork
      begin
        for (int i = 0; i < 20; i++) core_push(i[7:0] ^ 8'hA3, (i == 19));
      end
      begin
        for (int i = 0; i < 20; i++) axis_receive(i % 4 == 0); 
      end
    join

    if (expected_data_q.size() != received_data_q.size()) begin
      $display("[FAIL] size mismatch: pushed %0d, received %0d", expected_data_q.size(), received_data_q.size());
      errors++;
    end else begin
      int mism;
      mism = 0;
      for (int i = 0; i < expected_data_q.size(); i++) begin
        if (expected_data_q[i] !== received_data_q[i] || expected_last_q[i] !== received_last_q[i]) begin
          mism++;
          $display("[FAIL] idx=%0d pushed(data=%h,last=%b) recv(data=%h,last=%b)",
                    i, expected_data_q[i], expected_last_q[i], received_data_q[i], received_last_q[i]);
        end
      end
      if (mism == 0) $display("[PASS] all 20 bytes + TLAST correctly received despite periodic stalls, in order, bit-exact");
      else begin errors += mism; end
    end

    if (errors == 0)
      $display("*** TEST PASSED (axi4_stream_out correct, TLAST + downstream backpressure verified) ***");
    else
      $display("*** TEST FAILED: %0d error(s) ***", errors);

    $finish;
  end

  initial begin #200000; $display("[TB] TIMEOUT"); $finish; end

endmodule
