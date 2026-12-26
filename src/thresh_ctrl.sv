`timescale 1ns/1ps
module thresh_ctrl 
(
    input wire pclk,
    input wire arstn,

    input wire [2:0] i_sel, //000: RED, 001: GREEN, 010: BLUE

    output logic [7:0] o_y_min, o_y_max, o_cb_min, o_cb_max, o_cr_min, o_cr_max
);

logic [1:0] sel_q1, sel_q2;

always_ff @(posedge pclk or negedge arstn) begin
    if(~arstn) begin
        sel_q1 <= 3'd0;
        sel_q2 <= 3'd0;
    end
    else begin
        sel_q1 <= i_sel;
        sel_q2 <= sel_q1;
    end
end 

logic [7:0] thr [0:5];


always_comb begin
    o_y_max = 8'd255;
    case (sel_q2)
        2'd0: begin // RED: tách hẳn lên vùng Cb cao & Cr cao
            o_y_min  = 8'd25;
            o_cb_min = 8'd80;  o_cb_max = 8'd126;
            o_cr_min = 8'd172; o_cr_max = 8'd255;
        end
//        3'd1: begin // ORANGE: giữ Cb thấp & Cr trung bình
//            o_y_min  = 8'd50;
//            o_cb_min = 8'd50;  o_cb_max = 8'd86;
//            o_cr_min = 8'd150; o_cr_max = 8'd186;
//        end
//        3'd2: begin // YELLOW
//            o_y_min  = 8'd80;
//            o_cb_min = 8'd35;  o_cb_max = 8'd105;
//            o_cr_min = 8'd122; o_cr_max = 8'd147;
//        end
        2'd1: begin // GREEN
            o_y_min  = 8'd30;  o_y_max  = 8'd230;
            o_cb_min = 8'd20;  o_cb_max = 8'd106;
            o_cr_min = 8'd15;  o_cr_max = 8'd105;
        end
        2'd2: begin // BLUE
            o_y_min  = 8'd110; o_y_max  = 8'd255;
            o_cb_min = 8'd130; o_cb_max = 8'd200;
            o_cr_min = 8'd70;  o_cr_max = 8'd122;
        end
//        2'd3: begin // PURPLE
//            o_y_min  = 8'd15;
//            o_cb_min = 8'd140; o_cb_max = 8'd210;
//            o_cr_min = 8'd138; o_cr_max = 8'd200;
//        end
        default: begin
            o_y_min  = 8'd255;
            o_cb_min = 8'd255; o_cb_max = 8'd0;
            o_cr_min = 8'd255; o_cr_max = 8'd0;
        end
    endcase
end

endmodule