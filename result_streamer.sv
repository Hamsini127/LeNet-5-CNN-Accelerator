// result_streamer.sv - Serializes the final logits onto the output stream.

module result_streamer (
    input  logic core_clk,
    input  logic core_rst_n,

    input  logic start,                          
    input  logic signed [9:0][31:0] logits,      

    
    output logic [7:0] wr_data,
    output logic       wr_last,
    output logic       wr_en,
    input  logic       wr_full,

    output logic       busy,
    output logic [3:0] argmax                    
);

    typedef enum logic {R_IDLE, R_SEND} state_t;
    state_t state;

    logic signed [9:0][31:0] snap;   
    logic [5:0] idx;                 

    assign busy    = (state == R_SEND);
    assign wr_en   = (state == R_SEND) && !wr_full;
    assign wr_last = (idx == 6'd39);

    
    
    
    
    logic [31:0] cur_word;
    assign cur_word = snap[idx[5:2]];
    always_comb begin
        unique case (idx[1:0])
            2'd0: wr_data = cur_word[31:24];
            2'd1: wr_data = cur_word[23:16];
            2'd2: wr_data = cur_word[15:8];
            default: wr_data = cur_word[7:0];
        endcase
    end

    always_ff @(posedge core_clk or negedge core_rst_n) begin
        if (!core_rst_n) begin
            state <= R_IDLE;
            idx   <= '0;
            snap  <= '0;
        end else begin
            unique case (state)
                R_IDLE: begin
                    if (start) begin
                        snap  <= logits;
                        idx   <= '0;
                        state <= R_SEND;
                    end
                end
                R_SEND: begin
                    if (wr_en) begin   
                        if (wr_last) state <= R_IDLE;
                        else         idx <= idx + 1'b1;
                    end
                end
                default: state <= R_IDLE;
            endcase
        end
    end

    
    logic signed [31:0] best;
    always_comb begin
        argmax = 4'd0;
        best   = $signed(logits[0]);
        for (int i = 1; i < 10; i++) begin
            if ($signed(logits[i]) > best) begin
                best   = $signed(logits[i]);
                argmax = i[3:0];
            end
        end
    end

endmodule
