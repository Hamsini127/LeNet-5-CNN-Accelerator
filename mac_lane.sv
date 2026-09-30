// mac_lane.sv - Single signed MAC lane with zero gating and operand isolation.

module mac_lane #(
    parameter int ACT_BITS    = 8,
    parameter int WEIGHT_BITS = 8,
    parameter int ACC_BITS    = 32
)(
    input  logic                          clk,
    input  logic                          rst_n,

    input  logic                          acc_clear,   

    input  logic signed [WEIGHT_BITS-1:0] weight_in,
    input  logic signed [ACT_BITS-1:0]    act_in,
    input  logic                          mac_valid,   

    output logic signed [ACC_BITS-1:0]    mac_result,  
    output logic                          mac_done,    
    output logic                          gated         
);

    logic signed [ACC_BITS-1:0] acc_reg;
    logic signed [ACC_BITS-1:0] product_ext;

    
    
    
    
    logic signed [ACT_BITS+WEIGHT_BITS-1:0] product_raw;
    assign product_raw = act_in * weight_in;
    assign product_ext = {{(ACC_BITS-(ACT_BITS+WEIGHT_BITS)){product_raw[ACT_BITS+WEIGHT_BITS-1]}}, product_raw};

    
    
    
    
    
    wire do_mac = mac_valid && (act_in != '0);
    assign gated = mac_valid && (act_in == '0);

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            acc_reg    <= '0;
            mac_result <= '0;
            mac_done   <= 1'b0;
        end else begin
            
            
            
            
            
            
            
            mac_done <= acc_clear || do_mac;

            if (acc_clear) begin
                acc_reg    <= do_mac ? product_ext : '0;
                mac_result <= do_mac ? product_ext : '0;
            end else if (do_mac) begin
                acc_reg    <= acc_reg + product_ext;
                mac_result <= acc_reg + product_ext;
            end
            
            
        end
    end

endmodule
