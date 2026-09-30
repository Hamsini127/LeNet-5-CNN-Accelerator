// tb_lenet5_axi_wrapper.sv - Stage 1 testbench for AXI4-Lite control and status.

`timescale 1ns / 1ps

module tb_lenet5_axi_wrapper;

  logic s_axi_aclk = 0, core_clk = 0;
  always #5.0 s_axi_aclk = ~s_axi_aclk;  
  always #5.0 core_clk   = ~core_clk;    
                                          
                                          

  logic s_axi_aresetn, core_rst_n;
  logic [3:0] s_axi_awaddr, s_axi_araddr;
  logic s_axi_awvalid, s_axi_awready, s_axi_wvalid, s_axi_wready;
  logic [31:0] s_axi_wdata;
  logic [3:0] s_axi_wstrb;
  logic [1:0] s_axi_bresp, s_axi_rresp;
  logic s_axi_bvalid, s_axi_bready;
  logic s_axi_arvalid, s_axi_arready, s_axi_rvalid, s_axi_rready;
  logic [31:0] s_axi_rdata;

  logic [7:0] s_axis_tdata = 8'h00;
  logic s_axis_tvalid = 1'b0, s_axis_tlast = 1'b0, s_axis_tready;
  logic [7:0] m_axis_tdata;
  logic m_axis_tvalid, m_axis_tlast;
  logic m_axis_tready = 1'b1; 

  lenet5_axi_wrapper dut (
    .s_axi_aclk(s_axi_aclk), .s_axi_aresetn(s_axi_aresetn),
    .s_axi_awaddr(s_axi_awaddr), .s_axi_awvalid(s_axi_awvalid), .s_axi_awready(s_axi_awready),
    .s_axi_wdata(s_axi_wdata), .s_axi_wstrb(s_axi_wstrb), .s_axi_wvalid(s_axi_wvalid), .s_axi_wready(s_axi_wready),
    .s_axi_bresp(s_axi_bresp), .s_axi_bvalid(s_axi_bvalid), .s_axi_bready(s_axi_bready),
    .s_axi_araddr(s_axi_araddr), .s_axi_arvalid(s_axi_arvalid), .s_axi_arready(s_axi_arready),
    .s_axi_rdata(s_axi_rdata), .s_axi_rresp(s_axi_rresp), .s_axi_rvalid(s_axi_rvalid), .s_axi_rready(s_axi_rready),
    .s_axis_tdata(s_axis_tdata), .s_axis_tvalid(s_axis_tvalid), .s_axis_tlast(s_axis_tlast), .s_axis_tready(s_axis_tready),
    .m_axis_tdata(m_axis_tdata), .m_axis_tvalid(m_axis_tvalid), .m_axis_tlast(m_axis_tlast), .m_axis_tready(m_axis_tready),
    .core_clk(core_clk), .core_rst_n(core_rst_n)
  );

  int errors;

  
  task automatic axi_write(input logic [3:0] addr, input logic [31:0] data, output logic [1:0] resp);
    logic aw_done, w_done;
    fork
      begin
        aw_done = 1'b0;
        while (!aw_done) begin
          @(negedge s_axi_aclk);
          if (s_axi_awready) begin s_axi_awaddr = addr; s_axi_awvalid = 1'b1; aw_done = 1'b1; end
        end
        @(negedge s_axi_aclk); s_axi_awvalid = 1'b0;
      end
      begin
        w_done = 1'b0;
        while (!w_done) begin
          @(negedge s_axi_aclk);
          if (s_axi_wready) begin s_axi_wdata = data; s_axi_wstrb = 4'hF; s_axi_wvalid = 1'b1; w_done = 1'b1; end
        end
        @(negedge s_axi_aclk); s_axi_wvalid = 1'b0;
      end
    join
    s_axi_bready = 1'b1;
    @(negedge s_axi_aclk);
    while (!s_axi_bvalid) @(negedge s_axi_aclk);
    resp = s_axi_bresp;
    @(negedge s_axi_aclk); s_axi_bready = 1'b0;
  endtask

  task automatic axi_read(input logic [3:0] addr, output logic [31:0] data, output logic [1:0] resp);
    logic ar_done;
    ar_done = 1'b0;
    while (!ar_done) begin
      @(negedge s_axi_aclk);
      if (s_axi_arready) begin s_axi_araddr = addr; s_axi_arvalid = 1'b1; ar_done = 1'b1; end
    end
    @(negedge s_axi_aclk); s_axi_arvalid = 1'b0;
    s_axi_rready = 1'b1;
    @(negedge s_axi_aclk);
    while (!s_axi_rvalid) @(negedge s_axi_aclk);
    data = s_axi_rdata; resp = s_axi_rresp;
    @(negedge s_axi_aclk); s_axi_rready = 1'b0;
  endtask

  logic [31:0] rdata; logic [1:0] wresp, rresp;
  logic signed [31:0] expected_fc3 [0:9];

  initial begin
    s_axi_aresetn = 0; core_rst_n = 0;
    s_axi_awvalid=0; s_axi_wvalid=0; s_axi_bready=0; s_axi_arvalid=0; s_axi_rready=0;
    s_axi_awaddr=0; s_axi_wdata=0; s_axi_wstrb=0; s_axi_araddr=0;
    errors = 0;
    $readmemh("expected_fc3_logits.hex", expected_fc3);
    #20 s_axi_aresetn = 1; core_rst_n = 1;
    #20;

    
    axi_read(4'h4, rdata, rresp);
    $display("[TB] Initial STATUS = %h (expect busy=0)", rdata);
    if (rdata[0] !== 1'b0) begin $display("[FAIL] busy should be 0 before start"); errors++; end
    else $display("[PASS] busy correctly 0 before start");

    
    $display("[TB] Writing CONTROL (start=1)...");
    axi_write(4'h0, 32'h0000_0001, wresp);
    if (wresp !== 2'b00) begin $display("[FAIL] CONTROL write resp=%b", wresp); errors++; end

    
    #100;
    axi_read(4'h4, rdata, rresp);
    $display("[TB] STATUS shortly after start = %h", rdata);
    if (rdata[0] !== 1'b1) begin $display("[FAIL] busy should be 1 shortly after start"); errors++; end
    else $display("[PASS] busy correctly 1 after start");
    if (rdata[1] !== 1'b0) begin $display("[FAIL] done should still be 0 while busy"); errors++; end
    else $display("[PASS] done correctly still 0 while busy");

    
    $display("[TB] Waiting for core to finish (~77,443 cycles)...");
    wait (dut.core_done);
    $display("[TB] Core signaled done internally at t=%0t", $time);
    #200; 

    axi_read(4'h4, rdata, rresp);
    $display("[TB] STATUS after completion = %h", rdata);
    if (rdata[1] !== 1'b1) begin $display("[FAIL] done should be 1 after completion"); errors++; end
    else $display("[PASS] done correctly 1 after completion");
    if (rdata[0] !== 1'b0) begin $display("[FAIL] busy should be 0 after completion"); errors++; end
    else $display("[PASS] busy correctly 0 after completion");

    
    $display("[TB] Checking core's actual computed output (hierarchical peek)...");
    begin
      int mism;
      mism = 0;
      for (int i = 0; i < 10; i++) begin
        if ($signed(dut.u_core.fc3_logits[i]) !== expected_fc3[i]) begin
          mism++;
          $display("[FAIL] logit[%0d] got=%0d expected=%0d", i, $signed(dut.u_core.fc3_logits[i]), expected_fc3[i]);
        end
      end
      if (mism == 0) $display("[PASS] all 10 logits bit-exact -- core computed correctly despite new AXI wrapper");
      else errors += mism;
    end

    if (errors == 0)
      $display("*** TEST PASSED (CONTROL/STATUS wiring correct, core computation unaffected) ***");
    else
      $display("*** TEST FAILED: %0d error(s) ***", errors);

    $finish;
  end

  initial begin #2_000_000; $display("[TB] TIMEOUT"); $finish; end

endmodule
