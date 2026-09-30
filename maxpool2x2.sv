// maxpool2x2.sv - 2x2 max-pooling comparator block.

module maxpool2x2 #(
    parameter int DATA_BITS = 8
)(
    input  logic signed [DATA_BITS-1:0] in00, in01, in10, in11, 
    output logic signed [DATA_BITS-1:0] out_max
);

    logic signed [DATA_BITS-1:0] max_top, max_bot;

    always_comb begin
        max_top = (in00 > in01) ? in00 : in01;
        max_bot = (in10 > in11) ? in10 : in11;
        out_max = (max_top > max_bot) ? max_top : max_bot;
    end

endmodule
