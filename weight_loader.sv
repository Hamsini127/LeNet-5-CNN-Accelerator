// weight_loader.sv - Loads weights and biases from the AXI4-Stream input.

module weight_loader (
    input  logic       core_clk,
    input  logic       core_rst_n,

    input  logic [7:0] core_rd_data,
    input  logic       core_rd_last,
    output logic       core_rd_en,
    input  logic       core_rd_empty,

    
    output logic        weight_wr_en,
    output logic [2:0]  weight_wr_array_sel,
    output logic [2:0]  weight_wr_bank_sel,
    output logic [12:0] weight_wr_offset,
    output logic [7:0]  weight_wr_data,

    
    output logic        bias_wr_en,
    output logic [2:0]  bias_wr_array_sel, 
    output logic [6:0]  bias_wr_idx,       
    output logic [31:0] bias_wr_data,

    output logic        loaded   
);

    localparam int CONV1_END = 150;
    localparam int CONV2_END = CONV1_END + 2400;
    localparam int FC1_END   = CONV2_END + 48000;
    localparam int FC2_END   = FC1_END + 10080;
    localparam int WEIGHT_END = FC2_END + 840;      
    localparam int BIAS_END   = WEIGHT_END + 944;   

    
    localparam int B_CONV1_END = 6;
    localparam int B_CONV2_END = B_CONV1_END + 16;   
    localparam int B_FC1_END   = B_CONV2_END + 120;  
    localparam int B_FC2_END   = B_FC1_END + 84;     
    localparam int B_FC3_END   = B_FC2_END + 10;     

    typedef enum logic [1:0] {W_IDLE, W_POP, W_WRITE} state_t;
    state_t state;

    logic [16:0] total_cnt; 
    logic [7:0] captured_data;
    logic captured_last;

    
    
    logic [2:0] array_sel;
    logic [2:0] bank_sel;
    logic [12:0] offset;
    logic [16:0] local_idx; 
    
    
    
    
    
    
    
    
    
    
    
    logic [16:0] oc_scratch, rem_scratch, neuron_scratch, pass_scratch, inidx_scratch;

    always_comb begin
        if (total_cnt < CONV1_END) begin
            
            array_sel = 3'd0;
            bank_sel  = total_cnt[16:0] / 25;
            offset    = total_cnt[16:0] % 25;
        end else if (total_cnt < CONV2_END) begin
            
            
            local_idx = total_cnt - CONV1_END;
            oc_scratch  = local_idx / 150;
            rem_scratch = local_idx % 150;
            array_sel = 3'd1;
            bank_sel  = rem_scratch / 25;                    
            offset    = oc_scratch * 25 + (rem_scratch % 25); 
        end else if (total_cnt < FC1_END) begin
            
            
            local_idx = total_cnt - CONV2_END;
            neuron_scratch = local_idx / 400;
            inidx_scratch  = local_idx % 400;
            pass_scratch   = neuron_scratch / 6;
            array_sel = 3'd2;
            bank_sel  = neuron_scratch % 6;
            offset    = pass_scratch * 400 + inidx_scratch;
        end else if (total_cnt < FC2_END) begin
            
            local_idx = total_cnt - FC1_END;
            neuron_scratch = local_idx / 120;
            inidx_scratch  = local_idx % 120;
            pass_scratch   = neuron_scratch / 6;
            array_sel = 3'd3;
            bank_sel  = neuron_scratch % 6;
            offset    = pass_scratch * 120 + inidx_scratch;
        end else if (total_cnt < WEIGHT_END) begin
            
            
            
            
            
            local_idx = total_cnt - FC2_END;
            neuron_scratch = local_idx / 84;
            inidx_scratch  = local_idx % 84;
            pass_scratch   = neuron_scratch / 6;
            array_sel = 3'd4;
            bank_sel  = neuron_scratch % 6;
            offset    = pass_scratch * 84 + inidx_scratch;
        end else begin
            
            
            
            array_sel = 3'd0; bank_sel = 3'd0; offset = 13'd0;
        end
    end

    
    
    logic [9:0] bias_local_idx, bias_word_idx;
    logic [1:0] bias_byte_in_word;
    logic [2:0] b_array_sel;
    logic [6:0] b_idx;

    always_comb begin
        bias_local_idx    = total_cnt - WEIGHT_END;
        bias_word_idx     = bias_local_idx / 4;
        bias_byte_in_word = bias_local_idx[1:0];

        if (bias_word_idx < B_CONV1_END) begin
            b_array_sel = 3'd0; b_idx = bias_word_idx[6:0];
        end else if (bias_word_idx < B_CONV2_END) begin
            b_array_sel = 3'd1; b_idx = bias_word_idx[6:0] - B_CONV1_END[6:0];
        end else if (bias_word_idx < B_FC1_END) begin
            b_array_sel = 3'd2; b_idx = bias_word_idx[6:0] - B_CONV2_END[6:0];
        end else if (bias_word_idx < B_FC2_END) begin
            b_array_sel = 3'd3; b_idx = bias_word_idx[6:0] - B_FC1_END[6:0];
        end else begin
            b_array_sel = 3'd4; b_idx = bias_word_idx[6:0] - B_FC2_END[6:0];
        end
    end

    assign core_rd_en = (state == W_POP) && !core_rd_empty;

    
    assign weight_wr_en        = (state == W_WRITE) && (total_cnt < WEIGHT_END);
    assign weight_wr_array_sel = array_sel;
    assign weight_wr_bank_sel  = bank_sel;
    assign weight_wr_offset    = offset;
    assign weight_wr_data      = captured_data;

    
    
    
    assign bias_wr_en        = (state == W_WRITE) && (total_cnt >= WEIGHT_END) && (captured_byte_in_word == 2'd3);
    assign bias_wr_array_sel = captured_b_array_sel;
    assign bias_wr_idx       = captured_b_idx;
    assign bias_wr_data      = {bias_shift[23:0], captured_data}; 

    logic [1:0] captured_byte_in_word;
    logic [2:0] captured_b_array_sel;
    logic [6:0] captured_b_idx;
    logic [23:0] bias_shift; 

    always_ff @(posedge core_clk or negedge core_rst_n) begin
        if (!core_rst_n) begin
            state <= W_IDLE;
            total_cnt <= '0;
            loaded <= 1'b0;
            captured_data <= '0;
            captured_last <= 1'b0;
            captured_byte_in_word <= '0;
            captured_b_array_sel <= '0;
            captured_b_idx <= '0;
            bias_shift <= '0;
        end else begin
            loaded <= 1'b0;

            unique case (state)
                W_IDLE: begin
                    total_cnt <= '0;
                    state <= W_POP;
                end
                W_POP: begin
                    if (!core_rd_empty) begin
                        
                        
                        captured_data <= core_rd_data;
                        captured_last <= core_rd_last;
                        captured_byte_in_word <= bias_byte_in_word; 
                        captured_b_array_sel  <= b_array_sel;
                        captured_b_idx        <= b_idx;
                        
                        
                        
                        
                        
                        
                        
                        
                        
                        
                        
                        
                        
                        
                        
                        
                        if (bias_byte_in_word == 2'd0) bias_shift <= {16'b0, core_rd_data};
                        else if (bias_byte_in_word != 2'd3) bias_shift <= {bias_shift[15:0], core_rd_data};
                        state <= W_WRITE;
                    end
                end
                W_WRITE: begin
                    if (captured_last) begin
                        loaded <= 1'b1;
                        state  <= W_IDLE;
                    end else begin
                        total_cnt <= total_cnt + 1'b1;
                        state <= W_POP;
                    end
                end
                default: state <= W_IDLE;
            endcase
        end
    end

endmodule
