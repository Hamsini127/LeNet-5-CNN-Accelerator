// mac_array_6lane_conv2.sv - Six-lane MAC array for Conv2 input-channel parallelism.

module mac_array_6lane_conv2 #(
    parameter int NUM_LANES   = 6,   
    parameter int ACT_BITS    = 8,
    parameter int WEIGHT_BITS = 8,
    parameter int ACC_BITS    = 32
)(
    input  logic                          clk,
    input  logic                          rst_n,

    input  logic                          acc_clear,   
    input  logic                          mac_valid,   

    
    
    input  logic signed [NUM_LANES-1:0][ACT_BITS-1:0]    act_in,
    input  logic signed [NUM_LANES-1:0][WEIGHT_BITS-1:0] weight_in,

    output logic signed [ACC_BITS-1:0]    sum_result,  
    output logic                          mac_done,    
    output logic [NUM_LANES-1:0]          gated        
);

    logic signed [NUM_LANES-1:0][ACC_BITS-1:0] lane_result;
    logic [NUM_LANES-1:0] mac_done_vec;

    genvar i;
    generate
        for (i = 0; i < NUM_LANES; i++) begin : lane
            mac_lane #(
                .ACT_BITS(ACT_BITS), .WEIGHT_BITS(WEIGHT_BITS), .ACC_BITS(ACC_BITS)
            ) u_mac_lane (
                .clk        (clk),
                .rst_n      (rst_n),
                .acc_clear  (acc_clear),
                .weight_in  (weight_in[i]),
                .act_in     (act_in[i]),      
                .mac_valid  (mac_valid),
                .mac_result (lane_result[i]),
                .mac_done   (mac_done_vec[i]),
                .gated      (gated[i])
            );
        end
    endgenerate

    assign mac_done = mac_done_vec[0]; 

    
    
    
    
    
    
    logic signed [ACC_BITS-1:0] sum01, sum23, sum45;
    always_comb begin
        sum01 = lane_result[0] + lane_result[1];
        sum23 = lane_result[2] + lane_result[3];
        sum45 = lane_result[4] + lane_result[5];
        sum_result = (sum01 + sum23) + sum45;
    end

endmodule
