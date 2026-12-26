`timescale 1ns/1ps

module pixel_coord #(
    parameter IMG_W = 320,
    parameter IMG_H = 240,
    parameter X_W   = $clog2(IMG_W),
    parameter Y_W   = $clog2(IMG_H)
)(
    input  wire           pclk,
    input  wire           arstn,
    input  wire           i_vsync,
    input  wire           i_valid, //cam_capture signal indicate that 12 bit color data is valid    
    output wire [X_W-1:0] o_x,            
    output wire [Y_W-1:0] o_y,
    output wire           o_frame_end     
);

    logic [1:0] vs_q;
    always_ff @(posedge pclk or negedge arstn) begin
        if (!arstn) vs_q <= '0;
        else        vs_q <= {vs_q[0], i_vsync};
    end
    assign o_frame_end = vs_q[0] & ~vs_q[1];   // posedge vsync detector

    logic [X_W-1:0] x;
    logic [Y_W-1:0] y;
    always_ff @(posedge pclk or negedge arstn) begin
        if (!arstn) begin
            x <= '0; y <= '0;
        end else if (o_frame_end) begin
            x <= '0; y <= '0;
        end else if (i_valid) begin
            if (x == IMG_W-1) begin
                x <= '0;
                y <= (y == IMG_H-1) ? '0 : y + 1'b1;
            end else begin
                x <= x + 1'b1;
            end
        end
    end
    assign o_x = x;
    assign o_y = y;
endmodule