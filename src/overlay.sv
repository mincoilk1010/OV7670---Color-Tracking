`timescale 1ns/1ps

module overlay #(
    parameter X_W = 9,
    parameter Y_W = 8,
    parameter [11:0] CROSS_COLOR = 12'hF0F,   // tim
    parameter [11:0] BBOX_COLOR  = 12'hFF0,   // vang
    parameter [11:0] HIGHLIGHT   = 12'h0F0    // xanh la
)(
    input  wire [X_W-1:0] i_x,
    input  wire [Y_W-1:0] i_y,
    input  wire [X_W-1:0] i_cx,
    input  wire [Y_W-1:0] i_cy,
    input  wire [X_W-1:0] i_x_min, i_x_max,
    input  wire [Y_W-1:0] i_y_min, i_y_max,
    input  wire           i_found,
    input  wire           i_hit,
    input  wire           i_mode,        // 1: bat overlay + highlight
    input  wire [11:0]    i_pix,         // anh goc
    output wire [11:0]    o_pix
);
    wire in_x = (i_x >= i_x_min) && (i_x <= i_x_max);
    wire in_y = (i_y >= i_y_min) && (i_y <= i_y_max);

    wire on_v = ((i_x == i_x_min) || (i_x == i_x_max)) && in_y;
    wire on_h = ((i_y == i_y_min) || (i_y == i_y_max)) && in_x;

    wire is_bbox  = i_mode && i_found && (on_v || on_h);
    wire is_cross = i_mode && i_found && ((i_x == i_cx) || (i_y == i_cy));

    assign o_pix = is_cross            ? CROSS_COLOR :
                   is_bbox             ? BBOX_COLOR  :
                   (i_mode && i_hit)   ? HIGHLIGHT   :
                                         i_pix;
endmodule