// image_loader.sv - Loads image bytes from the input stream into image memory.

module image_loader (
    input  logic       core_clk,
    input  logic       core_rst_n,

    
    input  logic [7:0] core_rd_data,
    input  logic       core_rd_last,
    output logic       core_rd_en,
    input  logic       core_rd_empty,

    
    output logic       image_wr_en,
    output logic [9:0] image_wr_addr,
    output logic [7:0] image_wr_data,

    output logic       loaded   
);

    typedef enum logic [1:0] {L_IDLE, L_POP, L_WRITE} state_t;
    state_t state;

    logic [9:0] addr;
    logic [7:0] captured_data;
    logic captured_last;

    assign core_rd_en    = (state == L_POP) && !core_rd_empty;
    assign image_wr_en   = (state == L_WRITE);
    assign image_wr_addr = addr;
    
    
    
    
    
    
    
    
    assign image_wr_data = captured_data;

    always_ff @(posedge core_clk or negedge core_rst_n) begin
        if (!core_rst_n) begin
            state <= L_IDLE;
            addr  <= '0;
            loaded <= 1'b0;
            captured_data <= '0;
            captured_last <= 1'b0;
        end else begin
            loaded <= 1'b0; 

            unique case (state)
                L_IDLE: begin
                    addr  <= '0;
                    state <= L_POP;
                end
                L_POP: begin
                    if (!core_rd_empty) begin
                        captured_data <= core_rd_data; 
                        captured_last <= core_rd_last;
                        state <= L_WRITE;
                    end
                end
                L_WRITE: begin
                    if (captured_last) begin
                        loaded <= 1'b1;
                        state  <= L_IDLE; 
                    end else begin
                        addr  <= addr + 1'b1;
                        state <= L_POP;
                    end
                end
                default: state <= L_IDLE;
            endcase
        end
    end

endmodule
