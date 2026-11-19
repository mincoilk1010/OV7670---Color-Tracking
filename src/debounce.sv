`timescale 1ns/1ps
module debounce 
#(
    parameter CLK_IN_KHZ = 100_000 //100Mhz
)
(
    input clk,
    input arstn,
    input i_in,
    output logic o_out
);
localparam DEBOUNCE_TIME = (CLK_IN_KHZ / 50) * 1000; //20ms
logic [$clog2(DEBOUNCE_TIME) - 1: 0] cnt;
always_ff @(posedge clk or negedge arstn) begin
    if(~arstn) begin
        o_out <= 0;
    end
    else begin
        cnt <= cnt + 1;
        if(cnt == DEBOUNCE_TIME) begin
            cnt <= 0;
            o_out <= 1;    
        end
    end
end
endmodule