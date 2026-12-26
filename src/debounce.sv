`timescale 1ns/1ps
module debounce 
#(
    parameter CLK_IN_KHZ = 100_000 //100Mhz
)
(
    input wire clk,
    input wire arstn,
    input wire i_in,
    output logic o_out
);
localparam DEBOUNCE_TIME = (CLK_IN_KHZ / 50) * 1000; //20ms
logic [$clog2(DEBOUNCE_TIME) - 1: 0] cnt;
logic btn_sync0, btn_sync1;

always_ff @(posedge clk or negedge arstn) begin
    if(~arstn) begin
        btn_sync0 <= 0;
        btn_sync1 <= 0;
    end
    else begin
        btn_sync0 <= i_in;
        btn_sync1 <= btn_sync0;
    end
end

always_ff @(posedge clk or negedge arstn) begin
    if(~arstn) begin
        cnt <= 0;
        o_out <= 0;
    end
    else begin
        if(btn_sync1 != o_out) begin
            cnt <= cnt + 1;
            if(cnt >= DEBOUNCE_TIME - 1) begin
                o_out <= btn_sync1;
                cnt <= 0;
            end
        end
        else begin
            cnt <= 0;
        end
    end
end
endmodule