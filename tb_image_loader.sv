// tb_image_loader.sv - Testbench for image loading and stream handling.

`timescale 1ns / 1ps

module tb_image_loader;

  logic s_axi_aclk = 0, core_clk = 0;
  always #4.0 s_axi_aclk = ~s_axi_aclk;
  always #6.5 core_clk   = ~core_clk;

  logic s_axi_aresetn, core_rst_n;
  logic [7:0] s_axis_tdata;
  logic s_axis_tvalid, s_axis_tlast, s_axis_tready;
  logic [7:0] core_rd_data;
  logic core_rd_last, core_rd_en, core_rd_empty;

  axi4_stream_in #(.FIFO_DEPTH(16)) u_stream_in (
    .s_axi_aclk(s_axi_aclk), .s_axi_aresetn(s_axi_aresetn),
    .s_axis_tdata(s_axis_tdata), .s_axis_tvalid(s_axis_tvalid), .s_axis_tlast(s_axis_tlast), .s_axis_tready(s_axis_tready),
    .core_clk(core_clk), .core_rst_n(core_rst_n),
    .core_rd_data(core_rd_data), .core_rd_last(core_rd_last), .core_rd_en(core_rd_en), .core_rd_empty(core_rd_empty)
  );

  logic image_wr_en;
  logic [9:0] image_wr_addr;
  logic [7:0] image_wr_data;
  logic loaded;

  image_loader u_loader (
    .core_clk(core_clk), .core_rst_n(core_rst_n),
    .core_rd_data(core_rd_data), .core_rd_last(core_rd_last), .core_rd_en(core_rd_en), .core_rd_empty(core_rd_empty),
    .image_wr_en(image_wr_en), .image_wr_addr(image_wr_addr), .image_wr_data(image_wr_data),
    .loaded(loaded)
  );

  
  logic [7:0] mock_image_mem [0:1023];
  always_ff @(posedge core_clk) begin
    if (image_wr_en) mock_image_mem[image_wr_addr] <= image_wr_data;
  end

  logic [7:0] expected_image [0:1023];
  int errors;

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

  initial begin
    s_axi_aresetn = 0; core_rst_n = 0;
    s_axis_tdata = 0; s_axis_tvalid = 0; s_axis_tlast = 0;
    errors = 0;
    $readmemh("input_image.hex", expected_image);
    #20 s_axi_aresetn = 1; core_rst_n = 1;
    #20;

    $display("[TB] Sending 1024-byte image over real AXI4-Stream...");
    for (int i = 0; i < 1024; i++) begin
      axis_send(expected_image[i], (i == 1023));
    end

    wait (loaded);
    $display("[TB] Loader signaled 'loaded' at t=%0t", $time);
    #50;

    begin
      int mism;
      mism = 0;
      for (int i = 0; i < 1024; i++) begin
        if (mock_image_mem[i] !== expected_image[i]) begin
          mism++;
          if (mism <= 10)
            $display("[FAIL] addr=%0d got=%h expected=%h", i, mock_image_mem[i], expected_image[i]);
        end
      end
      if (mism == 0) $display("[PASS] all 1024 bytes correctly loaded via real AXI4-Stream, bit-exact");
      else begin $display("[FAIL] %0d/1024 mismatches", mism); errors += mism; end
    end

    if (errors == 0)
      $display("*** TEST PASSED (image_loader + axi4_stream_in correct) ***");
    else
      $display("*** TEST FAILED: %0d error(s) ***", errors);

    $finish;
  end

  initial begin #2_000_000; $display("[TB] TIMEOUT"); $finish; end

endmodule
