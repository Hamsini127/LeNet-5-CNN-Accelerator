// tb_axi4_lite_slave.sv - Testbench for the AXI4-Lite control interface.

`timescale 1ns / 1ps

module tb_axi4_lite_slave;

  localparam int ADDR_WIDTH = 4;
  localparam int DATA_WIDTH = 32;

  logic s_axi_aclk = 0, s_axi_aresetn;
  always #5 s_axi_aclk = ~s_axi_aclk;

  logic [ADDR_WIDTH-1:0] s_axi_awaddr;
  logic s_axi_awvalid, s_axi_awready;
  logic [DATA_WIDTH-1:0] s_axi_wdata;
  logic [3:0] s_axi_wstrb;
  logic s_axi_wvalid, s_axi_wready;
  logic [1:0] s_axi_bresp;
  logic s_axi_bvalid, s_axi_bready;
  logic [ADDR_WIDTH-1:0] s_axi_araddr;
  logic s_axi_arvalid, s_axi_arready;
  logic [DATA_WIDTH-1:0] s_axi_rdata;
  logic [1:0] s_axi_rresp;
  logic s_axi_rvalid, s_axi_rready;

  logic [DATA_WIDTH-1:0] reg_control, reg_config;
  logic reg_control_wr_pulse;
  logic [DATA_WIDTH-1:0] reg_status, reg_result;

  int errors;

  axi4_lite_slave #(.ADDR_WIDTH(ADDR_WIDTH), .DATA_WIDTH(DATA_WIDTH)) dut (
    .s_axi_aclk(s_axi_aclk), .s_axi_aresetn(s_axi_aresetn),
    .s_axi_awaddr(s_axi_awaddr), .s_axi_awvalid(s_axi_awvalid), .s_axi_awready(s_axi_awready),
    .s_axi_wdata(s_axi_wdata), .s_axi_wstrb(s_axi_wstrb), .s_axi_wvalid(s_axi_wvalid), .s_axi_wready(s_axi_wready),
    .s_axi_bresp(s_axi_bresp), .s_axi_bvalid(s_axi_bvalid), .s_axi_bready(s_axi_bready),
    .s_axi_araddr(s_axi_araddr), .s_axi_arvalid(s_axi_arvalid), .s_axi_arready(s_axi_arready),
    .s_axi_rdata(s_axi_rdata), .s_axi_rresp(s_axi_rresp), .s_axi_rvalid(s_axi_rvalid), .s_axi_rready(s_axi_rready),
    .reg_control(reg_control), .reg_control_wr_pulse(reg_control_wr_pulse),
    .reg_status(reg_status), .reg_config(reg_config), .reg_result(reg_result)
  );

  
  
  
  task automatic axi_write(input logic [ADDR_WIDTH-1:0] addr, input logic [DATA_WIDTH-1:0] data,
                            output logic [1:0] resp);
    
    
    
    
    
    
    
    logic aw_done, w_done;
    fork
      begin
        aw_done = 1'b0;
        while (!aw_done) begin
          @(negedge s_axi_aclk);
          if (s_axi_awready) begin
            s_axi_awaddr = addr; s_axi_awvalid = 1'b1;
            aw_done = 1'b1;
          end
        end
        @(negedge s_axi_aclk);
        s_axi_awvalid = 1'b0;
      end
      begin
        w_done = 1'b0;
        #2; 
        while (!w_done) begin
          @(negedge s_axi_aclk);
          if (s_axi_wready) begin
            s_axi_wdata = data; s_axi_wstrb = 4'hF; s_axi_wvalid = 1'b1;
            w_done = 1'b1;
          end
        end
        @(negedge s_axi_aclk);
        s_axi_wvalid = 1'b0;
      end
    join

    s_axi_bready = 1'b1;
    @(negedge s_axi_aclk);
    while (!s_axi_bvalid) @(negedge s_axi_aclk);
    resp = s_axi_bresp;
    @(negedge s_axi_aclk);
    s_axi_bready = 1'b0;
  endtask

  task automatic axi_read(input logic [ADDR_WIDTH-1:0] addr, output logic [DATA_WIDTH-1:0] data,
                           output logic [1:0] resp);
    logic ar_done;
    ar_done = 1'b0;
    while (!ar_done) begin
      @(negedge s_axi_aclk);
      if (s_axi_arready) begin
        s_axi_araddr = addr; s_axi_arvalid = 1'b1;
        ar_done = 1'b1;
      end
    end
    @(negedge s_axi_aclk);
    s_axi_arvalid = 1'b0;

    s_axi_rready = 1'b1;
    @(negedge s_axi_aclk);
    while (!s_axi_rvalid) @(negedge s_axi_aclk);
    data = s_axi_rdata; resp = s_axi_rresp;
    @(negedge s_axi_aclk);
    s_axi_rready = 1'b0;
  endtask

  logic [DATA_WIDTH-1:0] rdata;
  logic [1:0] wresp, rresp;

  initial begin
    s_axi_aresetn = 0; s_axi_awvalid=0; s_axi_wvalid=0; s_axi_bready=0;
    s_axi_arvalid=0; s_axi_rready=0; s_axi_awaddr=0; s_axi_wdata=0; s_axi_wstrb=0; s_axi_araddr=0;
    reg_status = 32'h0000_0005; 
    reg_result = 32'hDEAD_BEEF;
    errors = 0;
    #20 s_axi_aresetn = 1;
    #20;

    
    $display("[TB] Test 1: write CONTROL...");
    fork
      axi_write(4'h0, 32'h0000_0001, wresp);
      begin
        @(posedge reg_control_wr_pulse);
        $display("[PASS] reg_control_wr_pulse fired");
      end
    join
    if (wresp !== 2'b00) begin $display("[FAIL] CONTROL write resp=%b, expected OKAY", wresp); errors++; end
    else $display("[PASS] CONTROL write returned OKAY");
    if (reg_control !== 32'h0000_0001) begin $display("[FAIL] reg_control=%h, expected 1", reg_control); errors++; end
    else $display("[PASS] reg_control correctly updated to 0x1");

    
    $display("[TB] Test 2: write CONFIG...");
    axi_write(4'h8, 32'hABCD_1234, wresp);
    if (wresp !== 2'b00 || reg_config !== 32'hABCD_1234) begin
      $display("[FAIL] CONFIG write: resp=%b reg_config=%h", wresp, reg_config); errors++;
    end else $display("[PASS] CONFIG write correct");

    
    $display("[TB] Test 3: write to read-only STATUS (expect SLVERR)...");
    axi_write(4'h4, 32'hFFFF_FFFF, wresp);
    if (wresp !== 2'b10) begin $display("[FAIL] STATUS write resp=%b, expected SLVERR(10)", wresp); errors++; end
    else $display("[PASS] STATUS write correctly returned SLVERR");

    
    $display("[TB] Test 4: write to read-only RESULT (expect SLVERR)...");
    axi_write(4'hC, 32'hFFFF_FFFF, wresp);
    if (wresp !== 2'b10) begin $display("[FAIL] RESULT write resp=%b, expected SLVERR(10)", wresp); errors++; end
    else $display("[PASS] RESULT write correctly returned SLVERR");

    
    $display("[TB] Test 5: read CONTROL...");
    axi_read(4'h0, rdata, rresp);
    if (rdata !== 32'h0000_0001 || rresp !== 2'b00) begin
      $display("[FAIL] CONTROL read: data=%h resp=%b", rdata, rresp); errors++;
    end else $display("[PASS] CONTROL read correct");

    
    $display("[TB] Test 6: read STATUS...");
    axi_read(4'h4, rdata, rresp);
    if (rdata !== reg_status) begin $display("[FAIL] STATUS read: got=%h expected=%h", rdata, reg_status); errors++; end
    else $display("[PASS] STATUS read matches externally-driven value");

    
    $display("[TB] Test 7: read CONFIG...");
    axi_read(4'h8, rdata, rresp);
    if (rdata !== 32'hABCD_1234) begin $display("[FAIL] CONFIG read: got=%h", rdata); errors++; end
    else $display("[PASS] CONFIG read correct");

    
    $display("[TB] Test 8: read RESULT...");
    axi_read(4'hC, rdata, rresp);
    if (rdata !== 32'hDEAD_BEEF) begin $display("[FAIL] RESULT read: got=%h expected=DEAD_BEEF", rdata); errors++; end
    else $display("[PASS] RESULT read matches externally-driven value");

    if (errors == 0)
      $display("*** TEST PASSED (all AXI4-Lite register operations correct) ***");
    else
      $display("*** TEST FAILED: %0d error(s) ***", errors);

    $finish;
  end

  initial begin #100000; $display("[TB] TIMEOUT"); $finish; end

endmodule
