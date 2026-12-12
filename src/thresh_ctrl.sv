`timescale 1ns/1ps
module thresh_ctrl 
#(
    parameter STEP = 1
)
(
    input pclk,
    input arstn,

    input [2:0] i_sel, //000: Y_MIN, 001: Y_MAX, 010: Cb_MIN, 011: Cb_MAX, 100: Cr_MIN, 101: Cr_MAX
    input i_btn_up, 
    input i_btn_dwn,

    output wire [7:0] o_y_min, o_y_max, o_cb_min, o_cb_max, o_cr_min, o_cr_max,
    output wire [7:0] o_disp //value that i_sel is poiting to (Eg: Y_MIN, Y_MAX,...) -> use LED to debug
);

logic btn_up_prev, btn_up_current;
logic btn_dwn_prev, btn_dwn_current;
logic [2:0] sel_q1, sel_q2;

always_ff @(posedge pclk or negedge arstn) begin
    if(~arstn) begin
        btn_up_prev <= 1'b0;
        btn_up_current <= 1'b0;
        btn_dwn_prev <= 1'b0;
        btn_dwn_current <= 1'b0;
        sel_q1 <= 3'd0;
        sel_q2 <= 3'd0;
    end
    else begin
        btn_up_prev <= btn_up_current;
        btn_up_current <= i_btn_up;

        btn_dwn_prev <= btn_dwn_current;
        btn_dwn_current <= i_btn_dwn;

        sel_q1 <= i_sel;
        sel_q2 <= sel_q1;
    end
end 

wire up_pulse, dwn_pulse, sel_ok;
assign up_pulse = (!btn_up_prev) && (btn_up_current);
assign dwn_pulse = (!btn_dwn_prev) && (btn_dwn_current);

assign sel_ok = (sel_q2 <= 3'd5);

logic [7:0] thr [0:5];

always_ff @(posedge pclk or negedge arstn) begin
    if(~arstn) begin
        thr[0] <= 8'd30;  thr[1] <= 8'd255;   // Y_MIN,  Y_MAX
        thr[2] <= 8'd0;   thr[3] <= 8'd120;   // CB_MIN, CB_MAX
        thr[4] <= 8'd160; thr[5] <= 8'd255;   // CR_MIN, CR_MAX
    end
    else if(sel_ok) begin
        if(up_pulse) begin
            if(thr[sel_q2] > 8'd255 - STEP) begin
                thr[sel_q2] <= 8'd255;
            end
            else begin
                thr[sel_q2] <= thr[sel_q2] + STEP;
            end
        end
        else if(dwn_pulse) begin
            if(thr[sel_q2] < STEP) begin
                thr[sel_q2] <= 0;
            end
            else begin
                thr[sel_q2] <= thr[sel_q2] - STEP;
            end
        end
    end 
end

assign o_y_min  = thr[0];  assign o_y_max  = thr[1];
assign o_cb_min = thr[2];  assign o_cb_max = thr[3];
assign o_cr_min = thr[4];  assign o_cr_max = thr[5];
assign o_disp   = sel_ok ? thr[sel_q2] : 8'd0;
endmodule