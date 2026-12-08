//Dual-Port Block RAM with Dual Clocks
`timescale 1ns/1ps
module mem_bram 
#(
    // parameter WIDTH = 15; //160x120
    parameter ADDR_W = 17, //320x240
    //parameter WIDTH = 19; //640x480

    //parameter DEPTH = 640 * 480; //-> arty a7 35t cant use
    parameter DEPTH = 320 * 240 //-> for arty a7 35t
    // parameter DEPTH = 160*120; //for tang nano 9k 

)
(
    input i_wclk, //pclk
    input i_wr,
    input [ADDR_W-1:0] i_wr_addr,
    input [11:0] i_wr_data,
    
    input i_rclk, //25 Mhz
    input [ADDR_W-1:0] i_rd_addr,
    output logic [11:0] o_rd_data
);

logic [11: 0] mem [0: DEPTH - 1];

always @(posedge i_wclk) begin
    if(i_wr) begin
        mem[i_wr_addr] <= i_wr_data;
    end
end

always @(posedge i_rclk) begin
    o_rd_data <= mem[i_rd_addr];
end
endmodule