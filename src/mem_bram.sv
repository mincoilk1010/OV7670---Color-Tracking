//Dual-Port Block RAM with Dual Clocks
`timescale 1ns/1ps
module mem_bram (
    input i_wclk, //pclk
    input i_wr,
    input [18:0] i_wr_addr,
    input [11:0] i_wr_data,
    
    input i_rclk, //25 Mhz
    input [18:0] i_rd_addr,
    output logic [19:0] o_rd_data
);
localparam WIDTH = 12;
localparam DEPTH = 640 * 480;

logic [WIDTH-1: 0] mem [0: DEPTH - 1];

always @(posedge i_wclk) begin
    if(i_wr) begin
        mem[i_wr_addr] <= i_wr_data;
    end
end

always @(posedge i_rclk) begin
    o_rd_data <= mem[i_rd_addr];
end
endmodule