// axi4_lite_slave.sv - AXI4-Lite control and status register interface.

module axi4_lite_slave #(
    parameter int ADDR_WIDTH = 4,   
    parameter int DATA_WIDTH = 32
)(
    input  logic                      s_axi_aclk,
    input  logic                      s_axi_aresetn,

    
    input  logic [ADDR_WIDTH-1:0]     s_axi_awaddr,
    input  logic                      s_axi_awvalid,
    output logic                      s_axi_awready,

    
    input  logic [DATA_WIDTH-1:0]     s_axi_wdata,
    input  logic [(DATA_WIDTH/8)-1:0] s_axi_wstrb,
    input  logic                      s_axi_wvalid,
    output logic                      s_axi_wready,

    
    output logic [1:0]                s_axi_bresp,
    output logic                      s_axi_bvalid,
    input  logic                      s_axi_bready,

    
    input  logic [ADDR_WIDTH-1:0]     s_axi_araddr,
    input  logic                      s_axi_arvalid,
    output logic                      s_axi_arready,

    
    output logic [DATA_WIDTH-1:0]     s_axi_rdata,
    output logic [1:0]                s_axi_rresp,
    output logic                      s_axi_rvalid,
    input  logic                      s_axi_rready,

    
    output logic [DATA_WIDTH-1:0]     reg_control,   
    output logic                      reg_control_wr_pulse, 
    input  logic [DATA_WIDTH-1:0]     reg_status,    
    output logic [DATA_WIDTH-1:0]     reg_config,    
    input  logic [DATA_WIDTH-1:0]     reg_result     
);

    localparam logic [1:0] RESP_OKAY = 2'b00;
    localparam logic [1:0] RESP_SLVERR = 2'b10;

    
    localparam logic [1:0] ADDR_CONTROL = 2'b00; 
    localparam logic [1:0] ADDR_STATUS  = 2'b01; 
    localparam logic [1:0] ADDR_CONFIG  = 2'b10; 
    localparam logic [1:0] ADDR_RESULT  = 2'b11; 

    
    logic aw_latched, w_latched;
    logic [ADDR_WIDTH-1:0] awaddr_latch;
    logic [DATA_WIDTH-1:0] wdata_latch;
    logic [(DATA_WIDTH/8)-1:0] wstrb_latch;

    assign s_axi_awready = !aw_latched;
    assign s_axi_wready  = !w_latched;

    always_ff @(posedge s_axi_aclk or negedge s_axi_aresetn) begin
        if (!s_axi_aresetn) begin
            aw_latched <= 1'b0; w_latched <= 1'b0;
            awaddr_latch <= '0; wdata_latch <= '0; wstrb_latch <= '0;
            reg_control <= '0; reg_config <= '0;
            s_axi_bvalid <= 1'b0; s_axi_bresp <= RESP_OKAY;
            reg_control_wr_pulse <= 1'b0;
        end else begin
            reg_control_wr_pulse <= 1'b0; 

            
            if (s_axi_awvalid && s_axi_awready) begin
                awaddr_latch <= s_axi_awaddr;
                aw_latched   <= 1'b1;
            end
            if (s_axi_wvalid && s_axi_wready) begin
                wdata_latch  <= s_axi_wdata;
                wstrb_latch  <= s_axi_wstrb;
                w_latched    <= 1'b1;
            end

            
            
            if (aw_latched && w_latched && !s_axi_bvalid) begin
                unique case (awaddr_latch[ADDR_WIDTH-1:2])
                    ADDR_CONTROL: begin
                        for (int b = 0; b < DATA_WIDTH/8; b++)
                            if (wstrb_latch[b]) reg_control[b*8 +: 8] <= wdata_latch[b*8 +: 8];
                        reg_control_wr_pulse <= 1'b1;
                        s_axi_bresp <= RESP_OKAY;
                    end
                    ADDR_CONFIG: begin
                        for (int b = 0; b < DATA_WIDTH/8; b++)
                            if (wstrb_latch[b]) reg_config[b*8 +: 8] <= wdata_latch[b*8 +: 8];
                        s_axi_bresp <= RESP_OKAY;
                    end
                    default: begin
                        
                        s_axi_bresp <= RESP_SLVERR;
                    end
                endcase
                s_axi_bvalid <= 1'b1;
                aw_latched   <= 1'b0;
                w_latched    <= 1'b0;
            end

            if (s_axi_bvalid && s_axi_bready) begin
                s_axi_bvalid <= 1'b0;
            end
        end
    end

    
    logic ar_latched;
    logic [ADDR_WIDTH-1:0] araddr_latch;

    assign s_axi_arready = !ar_latched;

    always_ff @(posedge s_axi_aclk or negedge s_axi_aresetn) begin
        if (!s_axi_aresetn) begin
            ar_latched <= 1'b0; araddr_latch <= '0;
            s_axi_rvalid <= 1'b0; s_axi_rdata <= '0; s_axi_rresp <= RESP_OKAY;
        end else begin
            if (s_axi_arvalid && s_axi_arready) begin
                araddr_latch <= s_axi_araddr;
                ar_latched   <= 1'b1;
            end

            if (ar_latched && !s_axi_rvalid) begin
                unique case (araddr_latch[ADDR_WIDTH-1:2])
                    ADDR_CONTROL: begin s_axi_rdata <= reg_control; s_axi_rresp <= RESP_OKAY; end
                    ADDR_STATUS:  begin s_axi_rdata <= reg_status;  s_axi_rresp <= RESP_OKAY; end
                    ADDR_CONFIG:  begin s_axi_rdata <= reg_config;  s_axi_rresp <= RESP_OKAY; end
                    ADDR_RESULT:  begin s_axi_rdata <= reg_result;  s_axi_rresp <= RESP_OKAY; end
                    default:      begin s_axi_rdata <= '0;          s_axi_rresp <= RESP_SLVERR; end
                endcase
                s_axi_rvalid <= 1'b1;
                ar_latched   <= 1'b0;
            end

            if (s_axi_rvalid && s_axi_rready) begin
                s_axi_rvalid <= 1'b0;
            end
        end
    end

endmodule
