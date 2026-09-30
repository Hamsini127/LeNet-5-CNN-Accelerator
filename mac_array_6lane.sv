// mac_array_6lane.sv - Six-lane MAC array for channel-parallel execution.

module mac_array_6lane #(
    parameter int NUM_LANES   = 6,
    parameter int ACT_BITS    = 8,
    parameter int WEIGHT_BITS = 8,
    parameter int ACC_BITS    = 32
)(
    input  logic                          clk,
    input  logic                          rst_n,

    input  logic                          acc_clear,     
    input  logic                          mac_valid,     

    input  logic signed [ACT_BITS-1:0]    act_in,        
    
    
    
    
    
    
    input  logic signed [NUM_LANES-1:0][WEIGHT_BITS-1:0] weight_in,   

    output logic signed [NUM_LANES-1:0][ACC_BITS-1:0]    mac_result, 
    output logic                          mac_done,      
    output logic [NUM_LANES-1:0]          gated          
);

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
                .act_in     (act_in),          
                .mac_valid  (mac_valid),
                .mac_result (mac_result[i]),
                .mac_done   (mac_done_vec[i]),
                .gated      (gated[i])
            );
        end
    endgenerate

    
    
    
    
    assign mac_done = mac_done_vec[0];

    
    
    
    
    
    
    
    
    
    
    
    
    
    

endmodule
