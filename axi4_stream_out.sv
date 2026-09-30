// axi4_stream_out.sv - AXI4-Stream output adapter with clock-domain crossing.

module axi4_stream_out #(
    parameter int FIFO_DEPTH = 16
)(
    
    input  logic       core_clk,
    input  logic       core_rst_n,
    input  logic [7:0] core_wr_data,
    input  logic       core_wr_last,
    input  logic       core_wr_en,
    output logic       core_wr_full,

    
    input  logic       m_axi_aclk,
    input  logic       m_axi_aresetn,
    output logic [7:0] m_axis_tdata,
    output logic       m_axis_tvalid,
    output logic       m_axis_tlast,
    input  logic       m_axis_tready
);

    logic [8:0] fifo_wr_data, fifo_rd_data;
    logic fifo_rd_en, fifo_rd_empty;

    assign fifo_wr_data = {core_wr_last, core_wr_data};

    async_fifo #(.DATA_WIDTH(9), .DEPTH(FIFO_DEPTH)) u_fifo (
        .wr_clk(core_clk),  .wr_rst_n(core_rst_n),   .wr_en(core_wr_en), .wr_data(fifo_wr_data), .wr_full(core_wr_full),
        .rd_clk(m_axi_aclk), .rd_rst_n(m_axi_aresetn), .rd_en(fifo_rd_en), .rd_data(fifo_rd_data), .rd_empty(fifo_rd_empty)
    );

    
    
    
    assign m_axis_tvalid = !fifo_rd_empty;
    assign m_axis_tdata  = fifo_rd_data[7:0];
    assign m_axis_tlast  = fifo_rd_data[8];
    assign fifo_rd_en    = m_axis_tvalid && m_axis_tready;

endmodule
