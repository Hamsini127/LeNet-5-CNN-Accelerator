// lenet5_top.sv - Synthesizable LeNet-5 compute engine and layer sequencing FSM.

module lenet5_top #(
    parameter int ACT_BITS    = 8,
    parameter int WEIGHT_BITS = 8,
    parameter int ACC_BITS    = 32
)(
    input  logic clk,
    input  logic rst_n,
    input  logic start,               
    output logic ready,               
    output logic done,                
    
    
    
    output logic signed [9:0][ACC_BITS-1:0] fc3_logits,

    
    
    
    
    
    
    
    input  logic        image_wr_en,
    input  logic [9:0]  image_wr_addr,
    input  logic [ACT_BITS-1:0] image_wr_data,

    
    
    input  logic         weight_wr_en,
    input  logic [2:0]   weight_wr_array_sel, 
    input  logic [2:0]   weight_wr_bank_sel,
    input  logic [12:0]  weight_wr_offset,
    input  logic [WEIGHT_BITS-1:0] weight_wr_data,

    
    input  logic         bias_wr_en,
    input  logic [2:0]   bias_wr_array_sel, 
    input  logic [6:0]   bias_wr_idx,
    input  logic [ACC_BITS-1:0] bias_wr_data
);

    
    
    logic signed [ACT_BITS-1:0] image_mem [0:1023];

    
    logic signed [WEIGHT_BITS-1:0] conv1_w_flat [0:149];
    logic signed [WEIGHT_BITS-1:0] conv2_w_flat [0:2399];
    logic signed [WEIGHT_BITS-1:0] fc1_w_flat   [0:47999];
    logic signed [WEIGHT_BITS-1:0] fc2_w_flat   [0:10079];
    logic signed [WEIGHT_BITS-1:0] fc3_w_flat   [0:839];

    logic signed [ACC_BITS-1:0] conv1_b [0:5];
    logic signed [ACC_BITS-1:0] conv2_b [0:15];
    logic signed [ACC_BITS-1:0] fc1_b   [0:119];
    logic signed [ACC_BITS-1:0] fc2_b   [0:83];
    logic signed [ACC_BITS-1:0] fc3_b   [0:9];

    
    
    logic signed [WEIGHT_BITS-1:0] conv1_w_bank [0:5][0:24];    
    logic signed [WEIGHT_BITS-1:0] conv2_w_bank [0:5][0:399];   
    logic signed [WEIGHT_BITS-1:0] fc1_w_bank   [0:5][0:7999];  
    logic signed [WEIGHT_BITS-1:0] fc2_w_bank   [0:5][0:1679];  
    logic signed [WEIGHT_BITS-1:0] fc3_w_bank   [0:5][0:167];   

    
    logic signed [ACT_BITS-1:0] conv1_out_bank [0:5][0:783];  
    logic signed [ACT_BITS-1:0] pool1_out_bank  [0:5][0:195];  
    logic signed [ACT_BITS-1:0] conv2_out       [0:1599];      
    logic signed [ACT_BITS-1:0] pool2_out       [0:399];       
    logic signed [ACT_BITS-1:0] fc1_out_bank    [0:5][0:19];   
    logic signed [ACT_BITS-1:0] fc2_out_bank    [0:5][0:13];   

    initial begin
        $readmemh("input_image.hex",   image_mem);
        $readmemh("conv1_weights.hex", conv1_w_flat); $readmemh("conv1_bias.hex", conv1_b);
        $readmemh("conv2_weights.hex", conv2_w_flat); $readmemh("conv2_bias.hex", conv2_b);
        $readmemh("fc1_weights.hex",   fc1_w_flat);   $readmemh("fc1_bias.hex",   fc1_b);
        $readmemh("fc2_weights.hex",   fc2_w_flat);   $readmemh("fc2_bias.hex",   fc2_b);
        $readmemh("fc3_weights.hex",   fc3_w_flat);   $readmemh("fc3_bias.hex",   fc3_b);

        
        
        
        for (int lane = 0; lane < 6; lane++)
            for (int i = 0; i < 25; i++)
                conv1_w_bank[lane][i] = conv1_w_flat[lane * 25 + i];

        for (int ic = 0; ic < 6; ic++)
            for (int i = 0; i < 400; i++) begin
                int oc_i, rem_i;
                oc_i = i / 25; rem_i = i % 25; 
                conv2_w_bank[ic][i] = conv2_w_flat[oc_i * 150 + ic * 25 + rem_i]; 
            end

        for (int lane = 0; lane < 6; lane++)
            for (int i = 0; i < 8000; i++)
                fc1_w_bank[lane][i] = fc1_w_flat[(i / 400) * 6 * 400 + lane * 400 + (i % 400)];

        for (int lane = 0; lane < 6; lane++)
            for (int i = 0; i < 1680; i++)
                fc2_w_bank[lane][i] = fc2_w_flat[(i / 120) * 6 * 120 + lane * 120 + (i % 120)];

        for (int lane = 0; lane < 6; lane++)
            for (int i = 0; i < 168; i++) begin
                int pass_i, off_i, flat_idx;
                pass_i = i / 84; off_i = i % 84;
                flat_idx = (pass_i * 6 + lane) * 84 + off_i;
                if (flat_idx < 840) fc3_w_bank[lane][i] = fc3_w_flat[flat_idx];
                else fc3_w_bank[lane][i] = '0; 
            end
    end

    
    
    
    always_ff @(posedge clk) begin
        if (image_wr_en) image_mem[image_wr_addr] <= image_wr_data;
    end

    
    
    
    always_ff @(posedge clk) begin
        if (weight_wr_en) begin
            unique case (weight_wr_array_sel)
                3'd0: conv1_w_bank[weight_wr_bank_sel][weight_wr_offset[4:0]]  <= weight_wr_data; 
                3'd1: conv2_w_bank[weight_wr_bank_sel][weight_wr_offset[8:0]]  <= weight_wr_data; 
                3'd2: fc1_w_bank[weight_wr_bank_sel][weight_wr_offset[12:0]]   <= weight_wr_data; 
                3'd3: fc2_w_bank[weight_wr_bank_sel][weight_wr_offset[10:0]]   <= weight_wr_data; 
                3'd4: fc3_w_bank[weight_wr_bank_sel][weight_wr_offset[7:0]]    <= weight_wr_data; 
                default: ; 
            endcase
        end
    end

    
    
    always_ff @(posedge clk) begin
        if (bias_wr_en) begin
            unique case (bias_wr_array_sel)
                3'd0: conv1_b[bias_wr_idx[2:0]] <= bias_wr_data;
                3'd1: conv2_b[bias_wr_idx[3:0]] <= bias_wr_data;
                3'd2: fc1_b[bias_wr_idx[6:0]]   <= bias_wr_data;
                3'd3: fc2_b[bias_wr_idx[6:0]]   <= bias_wr_data;
                3'd4: fc3_b[bias_wr_idx[3:0]]   <= bias_wr_data;
                default: ;
            endcase
        end
    end

    
    typedef enum logic [4:0] {
        S_IDLE,
        S_CONV1_CLEAR, S_CONV1_TAP, S_CONV1_WRITE,
        S_POOL1_TOP, S_POOL1_BOT,
        S_CONV2_CLEAR, S_CONV2_TAP, S_CONV2_WRITE,
        S_POOL2_TOP, S_POOL2_BOT,
        S_FC1_CLEAR, S_FC1_TAP, S_FC1_WRITE,
        S_FC2_CLEAR, S_FC2_TAP, S_FC2_WRITE,
        S_FC3_CLEAR, S_FC3_TAP, S_FC3_WRITE,
        S_DONE
    } state_t;
    state_t state, next_state;

    assign ready = (state == S_IDLE);

    
    logic [4:0] oh, ow;
    logic [4:0] kh, kw;
    logic [4:0] oc;
    logic [8:0] tap_cnt;
    logic [4:0] pass_idx;
    logic [3:0] active_lanes;

    
    
    
    
    logic signed [ACT_BITS-1:0] pool_top0, pool_top1;

    function automatic logic signed [ACT_BITS-1:0] requantize_relu(logic signed [ACC_BITS-1:0] acc);
        localparam int SHIFT = 7;
        logic signed [ACC_BITS-1:0] relu_val, shifted;
        relu_val = (acc[ACC_BITS-1]) ? '0 : acc;
        shifted  = relu_val >>> SHIFT;
        if (shifted > (2**(ACT_BITS-1))-1) return (2**(ACT_BITS-1))-1;
        else if (shifted < -(2**(ACT_BITS-1))) return -(2**(ACT_BITS-1));
        else return shifted[ACT_BITS-1:0];
    endfunction

    
    
    
    logic c1_acc_clear, c1_mac_valid;
    logic signed [ACT_BITS-1:0] c1_act_in;
    logic signed [5:0][WEIGHT_BITS-1:0] c1_weight_in;
    logic signed [5:0][ACC_BITS-1:0]    c1_mac_result;
    logic c1_mac_done; logic [5:0] c1_gated;

    mac_array_6lane #(.NUM_LANES(6), .ACT_BITS(ACT_BITS), .WEIGHT_BITS(WEIGHT_BITS), .ACC_BITS(ACC_BITS))
    u_conv1_array (
        .clk(clk), .rst_n(rst_n), .acc_clear(c1_acc_clear), .mac_valid(c1_mac_valid),
        .act_in(c1_act_in), .weight_in(c1_weight_in),
        .mac_result(c1_mac_result), .mac_done(c1_mac_done), .gated(c1_gated)
    );

    always_comb begin
        c1_act_in = image_mem[(oh + kh) * 32 + (ow + kw)];
        for (int lane = 0; lane < 6; lane++)
            c1_weight_in[lane] = conv1_w_bank[lane][kh * 5 + kw]; 
        c1_acc_clear = (state == S_CONV1_CLEAR);
        c1_mac_valid = (state == S_CONV1_TAP);
    end

    
    
    
    logic c2_acc_clear, c2_mac_valid;
    logic signed [5:0][ACT_BITS-1:0]    c2_act_in;
    logic signed [5:0][WEIGHT_BITS-1:0] c2_weight_in;
    logic signed [ACC_BITS-1:0] c2_sum_result;
    logic c2_mac_done; logic [5:0] c2_gated;

    mac_array_6lane_conv2 #(.NUM_LANES(6), .ACT_BITS(ACT_BITS), .WEIGHT_BITS(WEIGHT_BITS), .ACC_BITS(ACC_BITS))
    u_conv2_array (
        .clk(clk), .rst_n(rst_n), .acc_clear(c2_acc_clear), .mac_valid(c2_mac_valid),
        .act_in(c2_act_in), .weight_in(c2_weight_in),
        .sum_result(c2_sum_result), .mac_done(c2_mac_done), .gated(c2_gated)
    );

    always_comb begin
        for (int ic = 0; ic < 6; ic++) begin
            
            c2_act_in[ic]    = pool1_out_bank[ic][(oh + kh) * 14 + (ow + kw)];
            c2_weight_in[ic] = conv2_w_bank[ic][(oc * 5 + kh) * 5 + kw]; 
        end
        c2_acc_clear = (state == S_CONV2_CLEAR);
        c2_mac_valid = (state == S_CONV2_TAP);
    end

    
    
    
    logic fc_acc_clear, fc_mac_valid;
    logic signed [ACT_BITS-1:0] fc_act_in;
    logic signed [5:0][WEIGHT_BITS-1:0] fc_weight_in;
    logic signed [5:0][ACC_BITS-1:0]    fc_mac_result;
    logic fc_mac_done; logic [5:0] fc_gated;

    mac_array_6lane #(.NUM_LANES(6), .ACT_BITS(ACT_BITS), .WEIGHT_BITS(WEIGHT_BITS), .ACC_BITS(ACC_BITS))
    u_fc_array (
        .clk(clk), .rst_n(rst_n), .acc_clear(fc_acc_clear), .mac_valid(fc_mac_valid),
        .act_in(fc_act_in), .weight_in(fc_weight_in),
        .mac_result(fc_mac_result), .mac_done(fc_mac_done), .gated(fc_gated)
    );

    always_comb begin
        fc_act_in = '0;
        for (int lane = 0; lane < 6; lane++) fc_weight_in[lane] = '0;

        unique case (state)
            S_FC1_CLEAR, S_FC1_TAP: begin
                fc_act_in = pool2_out[tap_cnt]; 
                for (int lane = 0; lane < 6; lane++)
                    fc_weight_in[lane] = fc1_w_bank[lane][pass_idx * 400 + tap_cnt];
            end
            S_FC2_CLEAR, S_FC2_TAP: begin
                
                
                fc_act_in = fc1_out_bank[tap_cnt % 6][tap_cnt / 6];
                for (int lane = 0; lane < 6; lane++)
                    fc_weight_in[lane] = fc2_w_bank[lane][pass_idx * 120 + tap_cnt];
            end
            S_FC3_CLEAR, S_FC3_TAP: begin
                fc_act_in = fc2_out_bank[tap_cnt % 6][tap_cnt / 6];
                for (int lane = 0; lane < 6; lane++)
                    if (lane < active_lanes)
                        fc_weight_in[lane] = fc3_w_bank[lane][pass_idx * 84 + tap_cnt];
            end
            default: ;
        endcase

        fc_acc_clear = (state == S_FC1_CLEAR) || (state == S_FC2_CLEAR) || (state == S_FC3_CLEAR);
        fc_mac_valid = (state == S_FC1_TAP)   || (state == S_FC2_TAP)   || (state == S_FC3_TAP);
    end

    
    
    
    logic signed [ACT_BITS-1:0] pool_bot0, pool_bot1;
    logic signed [ACT_BITS-1:0] pool_out_max;

    maxpool2x2 #(.DATA_BITS(ACT_BITS)) u_pool (
        .in00(pool_top0), .in01(pool_top1), .in10(pool_bot0), .in11(pool_bot1), .out_max(pool_out_max)
    );

    logic signed [ACT_BITS-1:0] pool1_top0_comb, pool1_top1_comb, pool1_bot0_comb, pool1_bot1_comb;
    logic signed [ACT_BITS-1:0] pool2_top0_comb, pool2_top1_comb, pool2_bot0_comb, pool2_bot1_comb;

    always_comb begin
        
        pool1_top0_comb = conv1_out_bank[oc][(oh*2)   * 28 + ow*2];
        pool1_top1_comb = conv1_out_bank[oc][(oh*2)   * 28 + ow*2 + 1];
        pool1_bot0_comb = conv1_out_bank[oc][(oh*2+1) * 28 + ow*2];
        pool1_bot1_comb = conv1_out_bank[oc][(oh*2+1) * 28 + ow*2 + 1];

        
        pool2_top0_comb = conv2_out[(oc * 10 + oh*2)   * 10 + ow*2];
        pool2_top1_comb = conv2_out[(oc * 10 + oh*2)   * 10 + ow*2 + 1];
        pool2_bot0_comb = conv2_out[(oc * 10 + oh*2+1) * 10 + ow*2];
        pool2_bot1_comb = conv2_out[(oc * 10 + oh*2+1) * 10 + ow*2 + 1];

        pool_bot0 = '0; pool_bot1 = '0;
        if (state == S_POOL1_BOT) begin pool_bot0 = pool1_bot0_comb; pool_bot1 = pool1_bot1_comb; end
        else if (state == S_POOL2_BOT) begin pool_bot0 = pool2_bot0_comb; pool_bot1 = pool2_bot1_comb; end
    end

    
    
    
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= S_IDLE;
            oh <= 0; ow <= 0; kh <= 0; kw <= 0; oc <= 0; tap_cnt <= 0; pass_idx <= 0;
            done <= 1'b0;
            pool_top0 <= 0; pool_top1 <= 0;
        end else begin
            state <= next_state;
            done  <= (state != S_DONE) && (next_state == S_DONE);

            unique case (state)
                
                S_CONV1_CLEAR: begin kh <= 0; kw <= 0; end
                S_CONV1_TAP: begin
                    if (kw == 4) begin kw <= 0; if (kh == 4) kh <= 0; else kh <= kh + 1; end
                    else kw <= kw + 1;
                end
                S_CONV1_WRITE: begin
                    for (int lane = 0; lane < 6; lane++)
                        conv1_out_bank[lane][oh * 28 + ow] <=
                            requantize_relu(c1_mac_result[lane] + conv1_b[lane]);
                    if (ow == 27) begin ow <= 0; if (oh == 27) oh <= 0; else oh <= oh + 1; end
                    else ow <= ow + 1;
                end

                
                S_POOL1_TOP: begin
                    pool_top0 <= pool1_top0_comb;
                    pool_top1 <= pool1_top1_comb;
                end
                S_POOL1_BOT: begin
                    pool1_out_bank[oc][oh * 14 + ow] <= pool_out_max;
                    if (ow == 13) begin
                        ow <= 0;
                        if (oh == 13) begin oh <= 0; if (oc == 5) oc <= 0; else oc <= oc + 1; end
                        else oh <= oh + 1;
                    end else ow <= ow + 1;
                end

                
                S_CONV2_CLEAR: begin kh <= 0; kw <= 0; end
                S_CONV2_TAP: begin
                    if (kw == 4) begin kw <= 0; if (kh == 4) kh <= 0; else kh <= kh + 1; end
                    else kw <= kw + 1;
                end
                S_CONV2_WRITE: begin
                    conv2_out[(oc * 10 + oh) * 10 + ow] <= requantize_relu(c2_sum_result + conv2_b[oc]);
                    if (ow == 9) begin
                        ow <= 0;
                        if (oh == 9) begin oh <= 0; if (oc == 15) oc <= 0; else oc <= oc + 1; end
                        else oh <= oh + 1;
                    end else ow <= ow + 1;
                end

                
                S_POOL2_TOP: begin
                    pool_top0 <= pool2_top0_comb;
                    pool_top1 <= pool2_top1_comb;
                end
                S_POOL2_BOT: begin
                    pool2_out[(oc * 5 + oh) * 5 + ow] <= pool_out_max;
                    if (ow == 4) begin
                        ow <= 0;
                        if (oh == 4) begin oh <= 0; if (oc == 15) oc <= 0; else oc <= oc + 1; end
                        else oh <= oh + 1;
                    end else ow <= ow + 1;
                end

                
                S_FC1_CLEAR: tap_cnt <= 0;
                S_FC1_TAP:   tap_cnt <= tap_cnt + 1;
                S_FC1_WRITE: begin
                    for (int lane = 0; lane < 6; lane++)
                        fc1_out_bank[lane][pass_idx] <= requantize_relu(fc_mac_result[lane] + fc1_b[pass_idx * 6 + lane]);
                    if (pass_idx == 19) pass_idx <= 0; else pass_idx <= pass_idx + 1;
                end

                
                S_FC2_CLEAR: tap_cnt <= 0;
                S_FC2_TAP:   tap_cnt <= tap_cnt + 1;
                S_FC2_WRITE: begin
                    for (int lane = 0; lane < 6; lane++)
                        fc2_out_bank[lane][pass_idx] <= requantize_relu(fc_mac_result[lane] + fc2_b[pass_idx * 6 + lane]);
                    if (pass_idx == 13) pass_idx <= 0; else pass_idx <= pass_idx + 1;
                end

                
                S_FC3_CLEAR: begin
                    tap_cnt <= 0;
                    active_lanes <= (pass_idx == 0) ? 6 : 4;
                end
                S_FC3_TAP: tap_cnt <= tap_cnt + 1;
                S_FC3_WRITE: begin
                    for (int lane = 0; lane < 6; lane++)
                        if (lane < active_lanes)
                            fc3_logits[pass_idx * 6 + lane] <= fc_mac_result[lane] + fc3_b[pass_idx * 6 + lane];
                    if (pass_idx == 0) pass_idx <= 1; else pass_idx <= 0;
                end

                default: ;
            endcase
        end
    end

    
    always_comb begin
        next_state = state;
        unique case (state)
            S_IDLE:          if (start) next_state = S_CONV1_CLEAR;

            S_CONV1_CLEAR:   next_state = S_CONV1_TAP;
            S_CONV1_TAP:     next_state = state_t'((kh == 4 && kw == 4) ? S_CONV1_WRITE : S_CONV1_TAP);
            S_CONV1_WRITE:   next_state = state_t'((oh == 27 && ow == 27) ? S_POOL1_TOP : S_CONV1_CLEAR);

            S_POOL1_TOP:     next_state = S_POOL1_BOT;
            S_POOL1_BOT:     next_state = state_t'((oc == 5 && oh == 13 && ow == 13) ? S_CONV2_CLEAR : S_POOL1_TOP);

            S_CONV2_CLEAR:   next_state = S_CONV2_TAP;
            S_CONV2_TAP:     next_state = state_t'((kh == 4 && kw == 4) ? S_CONV2_WRITE : S_CONV2_TAP);
            S_CONV2_WRITE:   next_state = state_t'((oc == 15 && oh == 9 && ow == 9) ? S_POOL2_TOP : S_CONV2_CLEAR);

            S_POOL2_TOP:     next_state = S_POOL2_BOT;
            S_POOL2_BOT:     next_state = state_t'((oc == 15 && oh == 4 && ow == 4) ? S_FC1_CLEAR : S_POOL2_TOP);

            S_FC1_CLEAR:     next_state = S_FC1_TAP;
            S_FC1_TAP:       next_state = state_t'((tap_cnt == 399) ? S_FC1_WRITE : S_FC1_TAP);
            S_FC1_WRITE:     next_state = state_t'((pass_idx == 19) ? S_FC2_CLEAR : S_FC1_CLEAR);

            S_FC2_CLEAR:     next_state = S_FC2_TAP;
            S_FC2_TAP:       next_state = state_t'((tap_cnt == 119) ? S_FC2_WRITE : S_FC2_TAP);
            S_FC2_WRITE:     next_state = state_t'((pass_idx == 13) ? S_FC3_CLEAR : S_FC2_CLEAR);

            S_FC3_CLEAR:     next_state = S_FC3_TAP;
            S_FC3_TAP:       next_state = state_t'((tap_cnt == 83) ? S_FC3_WRITE : S_FC3_TAP);
            S_FC3_WRITE:     next_state = state_t'((pass_idx == 0) ? S_FC3_CLEAR : S_DONE);

            S_DONE:          next_state = S_IDLE;
            default:         next_state = S_IDLE;
        endcase
    end

endmodule
