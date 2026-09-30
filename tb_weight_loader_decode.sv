// tb_weight_loader_decode.sv - Testbench for the weight loader address decode.

`timescale 1ns/1ps
module tb_weight_loader_decode;
  logic core_clk = 0, core_rst_n;
  always #5 core_clk = ~core_clk;

  logic [7:0] core_rd_data;
  logic core_rd_last, core_rd_en, core_rd_empty;
  logic weight_wr_en;
  logic [2:0] weight_wr_array_sel;
  logic [2:0] weight_wr_bank_sel;
  logic [12:0] weight_wr_offset;
  logic [7:0] weight_wr_data;
  logic loaded;

  weight_loader dut (
    .core_clk(core_clk), .core_rst_n(core_rst_n),
    .core_rd_data(core_rd_data), .core_rd_last(core_rd_last), .core_rd_en(core_rd_en), .core_rd_empty(core_rd_empty),
    .weight_wr_en(weight_wr_en), .weight_wr_array_sel(weight_wr_array_sel),
    .weight_wr_bank_sel(weight_wr_bank_sel), .weight_wr_offset(weight_wr_offset), .weight_wr_data(weight_wr_data),
    .loaded(loaded)
  );

  localparam int CONV1_END = 150;
  localparam int CONV2_END = CONV1_END + 2400;
  localparam int FC1_END   = CONV2_END + 48000;
  localparam int FC2_END   = FC1_END + 10080;
  localparam int FC3_END   = FC2_END + 840;

  int total_sent;
  int total_written;
  int errors;

  assign core_rd_empty = 1'b0;
  assign core_rd_data  = total_sent[7:0];
  assign core_rd_last  = (total_sent == FC3_END - 1);

  task automatic expected_decode(input int cnt, output int arr, output int bank, output int off);
    int local_idx, oc, rem, neuron, in_idx, pass;
    if (cnt < CONV1_END) begin
      arr=0; bank=cnt/25; off=cnt%25;
    end else if (cnt < CONV2_END) begin
      local_idx = cnt-CONV1_END;
      oc = local_idx/150; rem = local_idx%150;
      arr=1; bank=rem/25; off=oc*25+(rem%25);
    end else if (cnt < FC1_END) begin
      local_idx = cnt-CONV2_END;
      neuron = local_idx/400; in_idx = local_idx%400; pass = neuron/6;
      arr=2; bank=neuron%6; off=pass*400+in_idx;
    end else if (cnt < FC2_END) begin
      local_idx = cnt-FC1_END;
      neuron = local_idx/120; in_idx = local_idx%120; pass = neuron/6;
      arr=3; bank=neuron%6; off=pass*120+in_idx;
    end else begin
      local_idx = cnt-FC2_END;
      neuron = local_idx/84; in_idx = local_idx%84; pass = neuron/6;
      arr=4; bank=neuron%6; off=pass*84+in_idx;
    end
  endtask

  always @(posedge core_clk) begin
    if (core_rd_en) total_sent <= total_sent + 1;
    if (weight_wr_en) begin
      int exp_arr, exp_bank, exp_off;
      expected_decode(total_written, exp_arr, exp_bank, exp_off);
      if (weight_wr_array_sel !== exp_arr || weight_wr_bank_sel !== exp_bank || weight_wr_offset !== exp_off) begin
        errors++;
        if (errors <= 10)
          $display("[FAIL] write #%0d: got array=%0d bank=%0d offset=%0d, expected array=%0d bank=%0d offset=%0d",
                    total_written, weight_wr_array_sel, weight_wr_bank_sel, weight_wr_offset, exp_arr, exp_bank, exp_off);
      end
      total_written <= total_written + 1;
    end
  end

  initial begin
    core_rst_n = 0; total_sent = 0; total_written = 0; errors = 0;
    #20 core_rst_n = 1;
    #20;

    $display("[TB] Streaming all %0d weight bytes, checking every single write's decode...", FC3_END);
    wait (loaded);
    #20;

    $display("[TB] Total writes observed: %0d (expected %0d)", total_written, FC3_END);
    if (total_written !== FC3_END) begin
      $display("[FAIL] write count mismatch"); errors++;
    end

    if (errors == 0)
      $display("*** TEST PASSED (all %0d writes decoded correctly, including every array boundary) ***", FC3_END);
    else
      $display("*** TEST FAILED: %0d error(s) ***", errors);

    $finish;
  end

  initial begin #2_000_000; $display("[TB] TIMEOUT, total_written=%0d", total_written); $finish; end
endmodule
