// lenet5_axi_wrapper.sv - Top-level AXI, CDC, loader, and LeNet-5 integration wrapper.

module lenet5_axi_wrapper (
    
    input  logic        s_axi_aclk,
    input  logic        s_axi_aresetn,
    input  logic [3:0]  s_axi_awaddr,
    input  logic        s_axi_awvalid,
    output logic        s_axi_awready,
    input  logic [31:0] s_axi_wdata,
    input  logic [3:0]  s_axi_wstrb,
    input  logic        s_axi_wvalid,
    output logic        s_axi_wready,
    output logic [1:0]  s_axi_bresp,
    output logic        s_axi_bvalid,
    input  logic        s_axi_bready,
    input  logic [3:0]  s_axi_araddr,
    input  logic        s_axi_arvalid,
    output logic        s_axi_arready,
    output logic [31:0] s_axi_rdata,
    output logic [1:0]  s_axi_rresp,
    output logic        s_axi_rvalid,
    input  logic        s_axi_rready,

    
    input  logic [7:0]  s_axis_tdata,
    input  logic        s_axis_tvalid,
    input  logic        s_axis_tlast,
    output logic        s_axis_tready,

    
    output logic [7:0]  m_axis_tdata,
    output logic        m_axis_tvalid,
    output logic        m_axis_tlast,
    input  logic        m_axis_tready,

    
    input  logic         core_clk,
    input  logic         core_rst_n
);

    
    logic [31:0] reg_control, reg_config, reg_status, reg_result;
    logic reg_control_wr_pulse;

    

    axi4_lite_slave #(.ADDR_WIDTH(4), .DATA_WIDTH(32)) u_axi_lite (
        .s_axi_aclk(s_axi_aclk), .s_axi_aresetn(s_axi_aresetn),
        .s_axi_awaddr(s_axi_awaddr), .s_axi_awvalid(s_axi_awvalid), .s_axi_awready(s_axi_awready),
        .s_axi_wdata(s_axi_wdata), .s_axi_wstrb(s_axi_wstrb), .s_axi_wvalid(s_axi_wvalid), .s_axi_wready(s_axi_wready),
        .s_axi_bresp(s_axi_bresp), .s_axi_bvalid(s_axi_bvalid), .s_axi_bready(s_axi_bready),
        .s_axi_araddr(s_axi_araddr), .s_axi_arvalid(s_axi_arvalid), .s_axi_arready(s_axi_arready),
        .s_axi_rdata(s_axi_rdata), .s_axi_rresp(s_axi_rresp), .s_axi_rvalid(s_axi_rvalid), .s_axi_rready(s_axi_rready),
        .reg_control(reg_control), .reg_control_wr_pulse(reg_control_wr_pulse),
        .reg_status(reg_status), .reg_config(reg_config), .reg_result(reg_result)
    );

    
    logic start_pulse_axi_domain;
    assign start_pulse_axi_domain = reg_control_wr_pulse && reg_control[0];

    logic start_pulse_core_domain;
    sync_2ff #(.PULSE_MODE(1)) u_sync_start (
        .src_clk(s_axi_aclk), .src_rst_n(s_axi_aresetn),
        .dst_clk(core_clk),   .dst_rst_n(core_rst_n),
        .sig_in(start_pulse_axi_domain), .sig_out(start_pulse_core_domain)
    );

    
    logic core_ready;
    logic ready_synced_axi_domain;
    sync_2ff #(.PULSE_MODE(0)) u_sync_ready (
        .src_clk(core_clk), .src_rst_n(core_rst_n),   
        .dst_clk(s_axi_aclk), .dst_rst_n(s_axi_aresetn),
        .sig_in(core_ready), .sig_out(ready_synced_axi_domain)
    );

    
    logic core_done;
    logic done_pulse_axi_domain;
    sync_2ff #(.PULSE_MODE(1)) u_sync_done (
        .src_clk(core_clk),   .src_rst_n(core_rst_n),
        .dst_clk(s_axi_aclk), .dst_rst_n(s_axi_aresetn),
        .sig_in(core_done), .sig_out(done_pulse_axi_domain)
    );

    
    logic done_sticky;
    always_ff @(posedge s_axi_aclk or negedge s_axi_aresetn) begin
        if (!s_axi_aresetn) begin
            done_sticky <= 1'b0;
        end else begin
            if (start_pulse_axi_domain) done_sticky <= 1'b0;       
            else if (done_pulse_axi_domain) done_sticky <= 1'b1;   
        end
    end

    assign reg_status = {29'b0, 1'b0 , done_sticky, !ready_synced_axi_domain };

    
    logic [9:0][31:0] fc3_logits; 

    
    
    
    
    
    
    
    
    
    logic weight_load_mode_synced;
    sync_2ff #(.PULSE_MODE(0)) u_sync_loadmode (
        .src_clk(s_axi_aclk), .src_rst_n(s_axi_aresetn),
        .dst_clk(core_clk),   .dst_rst_n(core_rst_n),
        .sig_in(reg_control[2]), .sig_out(weight_load_mode_synced)
    );

    logic image_wr_en;
    logic [9:0] image_wr_addr;
    logic [7:0] image_wr_data;

    logic [7:0] stream_rd_data;
    logic stream_rd_last, stream_rd_empty, stream_rd_en;
    logic image_rd_en_i, weight_rd_en_i;
    logic image_rd_empty_gated, weight_rd_empty_gated;
    logic image_loaded, weight_loaded;

    assign image_rd_empty_gated  = weight_load_mode_synced ? 1'b1 : stream_rd_empty;
    assign weight_rd_empty_gated = weight_load_mode_synced ? stream_rd_empty : 1'b1;
    assign stream_rd_en = weight_load_mode_synced ? weight_rd_en_i : image_rd_en_i;

    axi4_stream_in #(.FIFO_DEPTH(16)) u_stream_in (
        .s_axi_aclk(s_axi_aclk), .s_axi_aresetn(s_axi_aresetn),
        .s_axis_tdata(s_axis_tdata), .s_axis_tvalid(s_axis_tvalid), .s_axis_tlast(s_axis_tlast), .s_axis_tready(s_axis_tready),
        .core_clk(core_clk), .core_rst_n(core_rst_n),
        .core_rd_data(stream_rd_data), .core_rd_last(stream_rd_last), .core_rd_en(stream_rd_en), .core_rd_empty(stream_rd_empty)
    );

    image_loader u_image_loader (
        .core_clk(core_clk), .core_rst_n(core_rst_n),
        .core_rd_data(stream_rd_data), .core_rd_last(stream_rd_last), .core_rd_en(image_rd_en_i), .core_rd_empty(image_rd_empty_gated),
        .image_wr_en(image_wr_en), .image_wr_addr(image_wr_addr), .image_wr_data(image_wr_data),
        .loaded(image_loaded)
    );

    logic weight_wr_en;
    logic [2:0] weight_wr_array_sel;
    logic [2:0] weight_wr_bank_sel;
    logic [12:0] weight_wr_offset;
    logic [7:0] weight_wr_data;

    logic bias_wr_en;
    logic [2:0] bias_wr_array_sel;
    logic [6:0] bias_wr_idx;
    logic [31:0] bias_wr_data;

    weight_loader u_weight_loader (
        .core_clk(core_clk), .core_rst_n(core_rst_n),
        .core_rd_data(stream_rd_data), .core_rd_last(stream_rd_last), .core_rd_en(weight_rd_en_i), .core_rd_empty(weight_rd_empty_gated),
        .weight_wr_en(weight_wr_en), .weight_wr_array_sel(weight_wr_array_sel),
        .weight_wr_bank_sel(weight_wr_bank_sel), .weight_wr_offset(weight_wr_offset), .weight_wr_data(weight_wr_data),
        .bias_wr_en(bias_wr_en), .bias_wr_array_sel(bias_wr_array_sel), .bias_wr_idx(bias_wr_idx), .bias_wr_data(bias_wr_data),
        .loaded(weight_loaded)
    );

    lenet5_top u_core (
        .clk(core_clk), .rst_n(core_rst_n),
        .start(start_pulse_core_domain),
        .ready(core_ready),
        .done(core_done),
        .fc3_logits(fc3_logits),
        .image_wr_en(image_wr_en), .image_wr_addr(image_wr_addr), .image_wr_data(image_wr_data),
        .weight_wr_en(weight_wr_en), .weight_wr_array_sel(weight_wr_array_sel),
        .weight_wr_bank_sel(weight_wr_bank_sel), .weight_wr_offset(weight_wr_offset), .weight_wr_data(weight_wr_data),
        .bias_wr_en(bias_wr_en), .bias_wr_array_sel(bias_wr_array_sel), .bias_wr_idx(bias_wr_idx), .bias_wr_data(bias_wr_data)
    );

    
    
    logic [7:0] res_wr_data;
    logic       res_wr_last, res_wr_en, res_wr_full, res_busy;
    logic [3:0] core_argmax;

    result_streamer u_result_streamer (
        .core_clk(core_clk), .core_rst_n(core_rst_n),
        .start(core_done),
        .logits(fc3_logits),
        .wr_data(res_wr_data), .wr_last(res_wr_last), .wr_en(res_wr_en), .wr_full(res_wr_full),
        .busy(res_busy),
        .argmax(core_argmax)
    );

    axi4_stream_out #(.FIFO_DEPTH(16)) u_stream_out (
        .core_clk(core_clk), .core_rst_n(core_rst_n),
        .core_wr_data(res_wr_data), .core_wr_last(res_wr_last), .core_wr_en(res_wr_en), .core_wr_full(res_wr_full),
        .m_axi_aclk(s_axi_aclk), .m_axi_aresetn(s_axi_aresetn),
        .m_axis_tdata(m_axis_tdata), .m_axis_tvalid(m_axis_tvalid), .m_axis_tlast(m_axis_tlast), .m_axis_tready(m_axis_tready)
    );

    
    
    
    
    logic [31:0] result_axi_domain;
    logic        result_axi_valid;
    logic        result_cdc_busy;

    req_ack_cdc #(.WIDTH(32)) u_result_cdc (
        .src_clk(core_clk), .src_rst_n(core_rst_n),
        .src_data({28'b0, core_argmax}), .src_valid(core_done), .src_busy(result_cdc_busy),
        .dst_clk(s_axi_aclk), .dst_rst_n(s_axi_aresetn),
        .dst_data(result_axi_domain), .dst_valid(result_axi_valid)
    );

    always_ff @(posedge s_axi_aclk or negedge s_axi_aresetn) begin
        if (!s_axi_aresetn) reg_result <= 32'h0;
        else if (result_axi_valid) reg_result <= result_axi_domain;
    end

endmodule
