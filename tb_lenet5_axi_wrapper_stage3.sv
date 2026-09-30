// tb_lenet5_axi_wrapper_stage3.sv - Stage 3 testbench for weight and bias loading.

`timescale 1ns / 1ps

module tb_lenet5_axi_wrapper_stage3;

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
  logic [7:0] conv1_w_flat [0:149];
  logic [7:0] conv2_w_flat [0:2399];
  logic [7:0] fc1_w_flat   [0:47999];
  logic [7:0] fc2_w_flat   [0:10079];
  logic [7:0] fc3_w_flat   [0:839];
  logic [31:0] conv1_b_ref [0:5];
  logic [31:0] conv2_b_ref [0:15];
  logic [31:0] fc1_b_ref   [0:119];
  logic [31:0] fc2_b_ref   [0:83];
  logic [31:0] fc3_b_ref   [0:9];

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
    $readmemh("conv1_weights.hex", conv1_w_flat);
    $readmemh("conv2_weights.hex", conv2_w_flat);
    $readmemh("fc1_weights.hex", fc1_w_flat);
    $readmemh("fc2_weights.hex", fc2_w_flat);
    $readmemh("fc3_weights.hex", fc3_w_flat);
    $readmemh("conv1_bias.hex", conv1_b_ref);
    $readmemh("conv2_bias.hex", conv2_b_ref);
    $readmemh("fc1_bias.hex", fc1_b_ref);
    $readmemh("fc2_bias.hex", fc2_b_ref);
    $readmemh("fc3_bias.hex", fc3_b_ref);
    #20 s_axi_aresetn = 1; core_rst_n = 1;
    #20;

    
    
    
    
    
    
    
    for (int l = 0; l < 6; l++) begin
      for (int i = 0; i < 25;   i++) dut.u_core.conv1_w_bank[l][i] = 8'h55;
      for (int i = 0; i < 400;  i++) dut.u_core.conv2_w_bank[l][i] = 8'h55;
      for (int i = 0; i < 8000; i++) dut.u_core.fc1_w_bank[l][i]   = 8'h55;
      for (int i = 0; i < 1680; i++) dut.u_core.fc2_w_bank[l][i]   = 8'h55;
      for (int i = 0; i < 168;  i++) dut.u_core.fc3_w_bank[l][i]   = 8'h55;
    end
    for (int i = 0; i < 6;   i++) dut.u_core.conv1_b[i] = 32'hDEADDEAD;
    for (int i = 0; i < 16;  i++) dut.u_core.conv2_b[i] = 32'hDEADDEAD;
    for (int i = 0; i < 120; i++) dut.u_core.fc1_b[i]   = 32'hDEADDEAD;
    for (int i = 0; i < 84;  i++) dut.u_core.fc2_b[i]   = 32'hDEADDEAD;
    for (int i = 0; i < 10;  i++) dut.u_core.fc3_b[i]   = 32'hDEADDEAD;
    $display("[TB] All weight banks scrambled to 0x55 -- only a real AXI load can fix them now.");

    
    $display("[TB] Setting weight_load_mode (CONTROL=0x4)...");
    axi_write(4'h0, 32'h0000_0004, wresp);

    
    $display("[TB] Streaming conv1_w (150 bytes)...");
    for (int i = 0; i < 150; i++) axis_send(conv1_w_flat[i], 1'b0);
    $display("[TB] Streaming conv2_w (2400 bytes)...");
    for (int i = 0; i < 2400; i++) axis_send(conv2_w_flat[i], 1'b0);
    $display("[TB] Streaming fc1_w (48000 bytes)...");
    for (int i = 0; i < 48000; i++) axis_send(fc1_w_flat[i], 1'b0);
    $display("[TB] Streaming fc2_w (10080 bytes)...");
    for (int i = 0; i < 10080; i++) axis_send(fc2_w_flat[i], 1'b0);
    $display("[TB] Streaming fc3_w (840 bytes)...");
    for (int i = 0; i < 840; i++) axis_send(fc3_w_flat[i], 1'b0);

    $display("[TB] Streaming all 5 bias arrays (236 words, 944 bytes, big-endian, TLAST on final byte)...");
    begin
      logic [31:0] all_bias [0:235];
      int k;
      k = 0;
      for (int i = 0; i < 6;   i++) all_bias[k++] = conv1_b_ref[i];
      for (int i = 0; i < 16;  i++) all_bias[k++] = conv2_b_ref[i];
      for (int i = 0; i < 120; i++) all_bias[k++] = fc1_b_ref[i];
      for (int i = 0; i < 84;  i++) all_bias[k++] = fc2_b_ref[i];
      for (int i = 0; i < 10;  i++) all_bias[k++] = fc3_b_ref[i];
      for (int w = 0; w < 236; w++) begin
        axis_send(all_bias[w][31:24], 1'b0);
        axis_send(all_bias[w][23:16], 1'b0);
        axis_send(all_bias[w][15:8],  1'b0);
        axis_send(all_bias[w][7:0],   (w == 235));
      end
    end

    wait (dut.weight_loaded);
    $display("[TB] Weight+bias load complete at t=%0t", $time);
    #50;

    
    
    
    
    
    begin
      int m1, m2, m3, m4, m5;
      m1 = 0; m2 = 0; m3 = 0; m4 = 0; m5 = 0;
      for (int lane = 0; lane < 6; lane++) begin
        for (int i = 0; i < 25; i++)
          if (dut.u_core.conv1_w_bank[lane][i] !== conv1_w_flat[lane*25 + i]) m1++;
        for (int i = 0; i < 400; i++)
          if (dut.u_core.conv2_w_bank[lane][i] !== conv2_w_flat[(i/25)*150 + lane*25 + (i%25)]) m2++;
        for (int i = 0; i < 8000; i++)
          if (dut.u_core.fc1_w_bank[lane][i] !== fc1_w_flat[(i/400)*2400 + lane*400 + (i%400)]) m3++;
        for (int i = 0; i < 1680; i++)
          if (dut.u_core.fc2_w_bank[lane][i] !== fc2_w_flat[(i/120)*720 + lane*120 + (i%120)]) m4++;
        for (int i = 0; i < 168; i++) begin
          int flat_idx;
          flat_idx = ((i/84)*6 + lane)*84 + (i%84);
          if (flat_idx < 840) 
            if (dut.u_core.fc3_w_bank[lane][i] !== fc3_w_flat[flat_idx]) m5++;
        end
      end
      if (m1==0) $display("[PASS] conv1_w_bank: all 150 entries correct");  else begin $display("[FAIL] conv1_w_bank: %0d mismatches", m1); errors += m1; end
      if (m2==0) $display("[PASS] conv2_w_bank: all 2400 entries correct"); else begin $display("[FAIL] conv2_w_bank: %0d mismatches", m2); errors += m2; end
      if (m3==0) $display("[PASS] fc1_w_bank: all 48000 entries correct");  else begin $display("[FAIL] fc1_w_bank: %0d mismatches", m3); errors += m3; end
      if (m4==0) $display("[PASS] fc2_w_bank: all 10080 entries correct");  else begin $display("[FAIL] fc2_w_bank: %0d mismatches", m4); errors += m4; end
      if (m5==0) $display("[PASS] fc3_w_bank: all 840 real entries correct"); else begin $display("[FAIL] fc3_w_bank: %0d mismatches", m5); errors += m5; end
    end

    begin
      int mb1, mb2, mb3, mb4, mb5;
      mb1=0; mb2=0; mb3=0; mb4=0; mb5=0;
      for (int i = 0; i < 6;   i++) if (dut.u_core.conv1_b[i] !== conv1_b_ref[i]) mb1++;
      for (int i = 0; i < 16;  i++) if (dut.u_core.conv2_b[i] !== conv2_b_ref[i]) mb2++;
      for (int i = 0; i < 120; i++) if (dut.u_core.fc1_b[i]   !== fc1_b_ref[i])   mb3++;
      for (int i = 0; i < 84;  i++) if (dut.u_core.fc2_b[i]   !== fc2_b_ref[i])   mb4++;
      for (int i = 0; i < 10;  i++) if (dut.u_core.fc3_b[i]   !== fc3_b_ref[i])   mb5++;
      if (mb1==0) $display("[PASS] conv1_b: all 6 entries correct");   else begin $display("[FAIL] conv1_b: %0d mismatches", mb1); errors += mb1; end
      if (mb2==0) $display("[PASS] conv2_b: all 16 entries correct");  else begin $display("[FAIL] conv2_b: %0d mismatches", mb2); errors += mb2; end
      if (mb3==0) $display("[PASS] fc1_b: all 120 entries correct");   else begin $display("[FAIL] fc1_b: %0d mismatches", mb3); errors += mb3; end
      if (mb4==0) $display("[PASS] fc2_b: all 84 entries correct");    else begin $display("[FAIL] fc2_b: %0d mismatches", mb4); errors += mb4; end
      if (mb5==0) $display("[PASS] fc3_b: all 10 entries correct");    else begin $display("[FAIL] fc3_b: %0d mismatches", mb5); errors += mb5; end
    end

    
    $display("[TB] Clearing weight_load_mode (CONTROL=0x0)...");
    axi_write(4'h0, 32'h0000_0000, wresp);

    
    $display("[TB] Streaming 1024-byte image...");
    for (int i = 0; i < 1024; i++) axis_send(expected_image[i], (i == 1023));
    wait (dut.image_loaded);
    $display("[TB] Image load complete at t=%0t", $time);
    #50;

    
    $display("[TB] Writing CONTROL (start=1)...");
    axi_write(4'h0, 32'h0000_0001, wresp);

    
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
      if (mism == 0) $display("[PASS] all 10 logits bit-exact -- FULL real-AXI weight+image pipeline correct");
      else errors += mism;
    end

    if (errors == 0)
      $display("*** TEST PASSED (Stage 3: real AXI4-Stream weight+image load, real AXI4-Lite control, full pipeline correct) ***");
    else
      $display("*** TEST FAILED: %0d error(s) ***", errors);

    $finish;
  end

  initial begin #10_000_000; $display("[TB] TIMEOUT"); $finish; end

endmodule
