// tb_lenet5_axi_wrapper_stage2.sv - Stage 2 testbench for image loading and execution.

`timescale 1ns / 1ps

module tb_lenet5_axi_wrapper_stage2;

  logic s_axi_aclk = 0, core_clk = 0;
  always #5.0 s_axi_aclk = ~s_axi_aclk;
  always #5.0 core_clk   = ~core_clk;

  logic s_axi_aresetn, core_rst_n;
  logic [3:0] s_axi_awaddr, s_axi_araddr;
  logic s_axi_awvalid, s_axi_awready, s_axi_wvalid, s_axi_wready;
  logic [31:0] s_axi_wdata;
  logic [3:0] s_axi_wstrb;
  logic [1:0] s_axi_bresp, s_axi_rresp;
  logic s_axi_bvalid, s_axi_bready, s_axi_arvalid, s_axi_arready, s_axi_rvalid, s_axi_rready;
  logic [31:0] s_axi_rdata;
  logic [7:0] s_axis_tdata;
  logic s_axis_tvalid, s_axis_tlast, s_axis_tready;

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
  logic [7:0] expected_image [0:1023];
  logic signed [31:0] expected_fc3 [0:9];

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
  endtask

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

  initial begin
    s_axi_aresetn = 0; core_rst_n = 0;
    s_axi_awvalid=0; s_axi_wvalid=0; s_axi_bready=0; s_axi_arvalid=0; s_axi_rready=0;
    s_axi_awaddr=0; s_axi_wdata=0; s_axi_wstrb=0; s_axi_araddr=0;
    s_axis_tdata=0; s_axis_tvalid=0; s_axis_tlast=0;
    errors = 0;
    $readmemh("input_image.hex", expected_image);
    $readmemh("expected_fc3_logits.hex", expected_fc3);
    #20 s_axi_aresetn = 1; core_rst_n = 1;
    #20;

    
    $display("[TB] Loading 1024-byte image over real AXI4-Stream...");
    for (int i = 0; i < 1024; i++) axis_send(expected_image[i], (i == 1023));
    wait (dut.image_loaded);
    $display("[TB] Image load complete at t=%0t", $time);
    #50;

    
    begin
      int mism;
      mism = 0;
      for (int i = 0; i < 1024; i++)
        if (dut.u_core.image_mem[i] !== expected_image[i]) mism++;
      if (mism == 0) $display("[PASS] core's real image_mem matches the AXI-streamed image, bit-exact");
      else begin $display("[FAIL] %0d/1024 image_mem mismatches", mism); errors += mism; end
    end

    
    $display("[TB] Writing CONTROL (start=1) via real AXI4-Lite...");
    axi_write(4'h0, 32'h0000_0001, wresp);
    if (wresp !== 2'b00) begin $display("[FAIL] CONTROL write resp=%b", wresp); errors++; end

    
    $display("[TB] Polling STATUS until done...");
    rdata = 0;
    while (rdata[1] === 1'b0) begin
      axi_read(4'h4, rdata, rresp);
      #200; 
    end
    $display("[TB] STATUS shows done at t=%0t: %h", $time, rdata);

    
    begin
      int mism;
      mism = 0;
      for (int i = 0; i < 10; i++) begin
        if ($signed(dut.u_core.fc3_logits[i]) !== expected_fc3[i]) begin
          mism++;
          $display("[FAIL] logit[%0d] got=%0d expected=%0d", i, $signed(dut.u_core.fc3_logits[i]), expected_fc3[i]);
        end
      end
      if (mism == 0) $display("[PASS] all 10 logits bit-exact -- FULL real-AXI pipeline correct end to end");
      else errors += mism;
    end

    if (errors == 0)
      $display("*** TEST PASSED (Stage 2: real AXI4-Stream image load + real AXI4-Lite control, full pipeline correct) ***");
    else
      $display("*** TEST FAILED: %0d error(s) ***", errors);

    $finish;
  end

  initial begin #3_000_000; $display("[TB] TIMEOUT"); $finish; end

endmodule
