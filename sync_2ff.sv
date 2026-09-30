// sync_2ff.sv - Two-flop synchronizer for single-bit CDC signals.

module sync_2ff #(
    parameter bit PULSE_MODE = 0
)(
    input  logic src_clk,     
    input  logic src_rst_n,
    input  logic dst_clk,
    input  logic dst_rst_n,
    input  logic sig_in,      
    output logic sig_out      
);

    generate
    if (PULSE_MODE == 0) begin : g_level_sync

        logic [1:0] sync_ff;
        always_ff @(posedge dst_clk or negedge dst_rst_n) begin
            if (!dst_rst_n) sync_ff <= 2'b00;
            else            sync_ff <= {sync_ff[0], sig_in};
        end
        assign sig_out = sync_ff[1];

    end else begin : g_pulse_sync

        
        logic toggle_reg;
        always_ff @(posedge src_clk or negedge src_rst_n) begin
            if (!src_rst_n) toggle_reg <= 1'b0;
            else if (sig_in) toggle_reg <= ~toggle_reg;
        end

        
        
        logic [2:0] dst_sync_ff; 
        always_ff @(posedge dst_clk or negedge dst_rst_n) begin
            if (!dst_rst_n) dst_sync_ff <= 3'b000;
            else            dst_sync_ff <= {dst_sync_ff[1:0], toggle_reg};
        end
        assign sig_out = dst_sync_ff[2] ^ dst_sync_ff[1]; 

    end
    endgenerate

endmodule
