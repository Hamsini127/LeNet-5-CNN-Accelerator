// axi4_stream_in.sv - AXI4-Stream input adapter with clock-domain crossing.

module axi4_stream_in #(
    parameter int FIFO_DEPTH = 16   
)(
    
    input  logic       s_axi_aclk,
    input  logic       s_axi_aresetn,
    input  logic [7:0] s_axis_tdata,
    input  logic       s_axis_tvalid,
    input  logic       s_axis_tlast,
    output logic       s_axis_tready,

    
    input  logic       core_clk,
    input  logic       core_rst_n,
    output logic [7:0] core_rd_data,
    output logic       core_rd_last,
    input  logic       core_rd_en,
    output logic       core_rd_empty
);

    logic [8:0] fifo_wr_data, fifo_rd_data;
    logic fifo_wr_en, fifo_wr_full, fifo_rd_empty;

    assign fifo_wr_data = {s_axis_tlast, s_axis_tdata};
    
    
    assign s_axis_tready = !fifo_wr_full;
    assign fifo_wr_en    = s_axis_tvalid && s_axis_tready;

    async_fifo #(.DATA_WIDTH(9), .DEPTH(FIFO_DEPTH)) u_fifo (
        .wr_clk(s_axi_aclk), .wr_rst_n(s_axi_aresetn), .wr_en(fifo_wr_en), .wr_data(fifo_wr_data), .wr_full(fifo_wr_full),
        .rd_clk(core_clk),   .rd_rst_n(core_rst_n),     .rd_en(core_rd_en), .rd_data(fifo_rd_data), .rd_empty(fifo_rd_empty)
    );

    assign core_rd_data  = fifo_rd_data[7:0];
    assign core_rd_last  = fifo_rd_data[8];
    assign core_rd_empty = fifo_rd_empty;

endmodule
