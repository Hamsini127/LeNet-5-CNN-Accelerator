// tb_lenet5_axi_wrapper_stage4.sv - Stage 4 end-to-end testbench for the result path.

`timescale 1ns / 1ps

module tb_lenet5_axi_wrapper_stage4;

  
  
  
  
  logic s_axi_aclk = 0, core_clk = 0;
  always #4.0 s_axi_aclk = ~s_axi_aclk;    
  always #6.5 core_clk   = ~core_clk;      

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
  logic m_axis_tvalid, m_axis_tlast, m_axis_tready;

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

  
  
  
  logic [7:0] out_bytes [0:63];
  logic       out_last  [0:63];
  int out_count;
  always @(posedge s_axi_aclk) begin
    if (m_axis_tvalid && m_axis_tready) begin
      if (out_count < 64) begin
        out_bytes[out_count] <= m_axis_tdata;
        out_last[out_count]  <= m_axis_tlast;
      end
      out_count <= out_count + 1;
    end
  end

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
  int expected_class;

  initial begin
    s_axi_aresetn = 0; core_rst_n = 0;
    s_axi_awvalid=0; s_axi_wvalid=0; s_axi_bready=0; s_axi_arvalid=0; s_axi_rready=0;
    s_axi_awaddr=0; s_axi_wdata=0; s_axi_wstrb=0; s_axi_araddr=0;
    s_axis_tdata=0; s_axis_tvalid=0; s_axis_tlast=0;
    m_axis_tready = 1'b1;
    out_count = 0;
    errors = 0;
    $readmemh("input_image.hex", expected_image);
    $readmemh("expected_fc3_logits.hex", expected_fc3);

    
    expected_class = 0;
    for (int i = 1; i < 10; i++) if (expected_fc3[i] > expected_fc3[expected_class]) expected_class = i;

    #40 s_axi_aresetn = 1; core_rst_n = 1;
    #40;

    
    $display("[TB] Loading 1024-byte image over AXI4-Stream (AXI=8ns, core=13ns clocks)...");
    for (int i = 0; i < 1024; i++) axis_send(expected_image[i], (i == 1023));
    wait (dut.image_loaded);
    #100;

    
    axi_read(4'hC, rdata, rresp);
    if (rdata !== 32'h0) begin $display("[FAIL] RESULT before inference = %h, expected 0", rdata); errors++; end
    else $display("[PASS] RESULT reads 0 before any inference");

    
    $display("[TB] Writing CONTROL (start=1)...");
    axi_write(4'h0, 32'h0000_0001, wresp);

    
    $display("[TB] Waiting for the 40-byte result stream...");
    wait (out_count >= 40);
    #500; 

    if (out_count !== 40) begin
      $display("[FAIL] expected exactly 40 output bytes, got %0d", out_count); errors++;
    end else $display("[PASS] exactly 40 bytes received on the output stream");

    
    begin
      int bad_last;
      bad_last = 0;
      for (int i = 0; i < 40; i++) begin
        if (i == 39 && out_last[i] !== 1'b1) bad_last++;
        if (i != 39 && out_last[i] !== 1'b0) bad_last++;
      end
      if (bad_last == 0) $display("[PASS] TLAST asserted on the final byte only");
      else begin $display("[FAIL] %0d TLAST placement errors", bad_last); errors += bad_last; end
    end

    
    begin
      int mism;
      logic signed [31:0] got;
      mism = 0;
      for (int i = 0; i < 10; i++) begin
        got = {out_bytes[i*4], out_bytes[i*4+1], out_bytes[i*4+2], out_bytes[i*4+3]};
        if (got !== expected_fc3[i]) begin
          mism++;
          $display("[FAIL] streamed logit[%0d] = %0d, expected %0d", i, got, expected_fc3[i]);
        end
      end
      if (mism == 0) $display("[PASS] all 10 logits received over the output stream are bit-exact");
      else errors += mism;
    end

    
    axi_read(4'hC, rdata, rresp);
    $display("[TB] RESULT register = %0d (expected predicted class %0d)", rdata, expected_class);
    if (rdata !== expected_class) begin $display("[FAIL] RESULT register wrong"); errors++; end
    else $display("[PASS] RESULT register holds the correct predicted class");

    
    axi_read(4'h4, rdata, rresp);
    if (rdata[1] !== 1'b1 || rdata[0] !== 1'b0) begin $display("[FAIL] STATUS=%h, expected done=1 busy=0", rdata); errors++; end
    else $display("[PASS] STATUS shows done, not busy");

    if (errors == 0)
      $display("*** TEST PASSED (Stage 4: output stream + RESULT register correct across mismatched clocks) ***");
    else
      $display("*** TEST FAILED: %0d error(s) ***", errors);
    $finish;
  end

  initial begin #5_000_000; $display("[TB] TIMEOUT (out_count=%0d)", out_count); $finish; end

endmodule
