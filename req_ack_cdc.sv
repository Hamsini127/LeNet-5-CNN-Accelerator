// req_ack_cdc.sv - Four-phase request/acknowledge CDC for multi-bit data.

module req_ack_cdc #(
    parameter int WIDTH = 32
)(
    
    input  logic             src_clk,
    input  logic             src_rst_n,
    input  logic [WIDTH-1:0] src_data,
    input  logic             src_valid,  
    output logic             src_busy,   

    
    input  logic             dst_clk,
    input  logic             dst_rst_n,
    output logic [WIDTH-1:0] dst_data,
    output logic             dst_valid   
);

    
    typedef enum logic [1:0] {S_IDLE, S_REQ_HIGH, S_WAIT_ACK_LOW} src_state_t;
    src_state_t src_state;

    logic [WIDTH-1:0] data_hold;
    logic req_reg;
    logic ack_synced; 

    assign src_busy = (src_state != S_IDLE);

    always_ff @(posedge src_clk or negedge src_rst_n) begin
        if (!src_rst_n) begin
            src_state <= S_IDLE;
            data_hold <= '0;
            req_reg   <= 1'b0;
        end else begin
            unique case (src_state)
                S_IDLE: begin
                    if (src_valid) begin
                        data_hold <= src_data; 
                        req_reg   <= 1'b1;
                        src_state <= S_REQ_HIGH;
                    end
                end
                S_REQ_HIGH: begin
                    if (ack_synced) begin      
                        req_reg   <= 1'b0;
                        src_state <= S_WAIT_ACK_LOW;
                    end
                end
                S_WAIT_ACK_LOW: begin
                    if (!ack_synced) begin     
                        src_state <= S_IDLE;
                    end
                end
                default: src_state <= S_IDLE;
            endcase
        end
    end

    
    typedef enum logic [1:0] {D_IDLE, D_CAPTURE, D_ACK_HIGH} dst_state_t;
    dst_state_t dst_state;

    logic ack_reg;
    logic req_synced; 

    always_ff @(posedge dst_clk or negedge dst_rst_n) begin
        if (!dst_rst_n) begin
            dst_state <= D_IDLE;
            ack_reg   <= 1'b0;
            dst_data  <= '0;
            dst_valid <= 1'b0;
        end else begin
            dst_valid <= 1'b0; 
            unique case (dst_state)
                D_IDLE: begin
                    if (req_synced) begin
                        
                        
                        
                        
                        dst_data  <= data_hold;
                        dst_valid <= 1'b1;
                        ack_reg   <= 1'b1;
                        dst_state <= D_ACK_HIGH;
                    end
                end
                D_ACK_HIGH: begin
                    if (!req_synced) begin 
                        ack_reg   <= 1'b0;
                        dst_state <= D_IDLE;
                    end
                end
                default: dst_state <= D_IDLE;
            endcase
        end
    end

    
    sync_2ff #(.PULSE_MODE(0)) u_sync_req (
        .src_clk(src_clk), .src_rst_n(src_rst_n),
        .dst_clk(dst_clk), .dst_rst_n(dst_rst_n),
        .sig_in(req_reg), .sig_out(req_synced)
    );

    sync_2ff #(.PULSE_MODE(0)) u_sync_ack (
        .src_clk(dst_clk), .src_rst_n(dst_rst_n),   
        .dst_clk(src_clk), .dst_rst_n(src_rst_n),   
        .sig_in(ack_reg), .sig_out(ack_synced)
    );

    
    
    
    

endmodule
