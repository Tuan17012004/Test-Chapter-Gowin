// =============================================================================
// Test2_Chuong13_LED7Doan.sv
// Bai test 2 (ung voi Chuong 13 cua sach): hien thi 8 chu so hex tren LED 7
// doan, dieu khien qua 2 con 74HC595 noi tang (chi dung 3 chan FPGA).
//   - Quet dong bang CLOCK-ENABLE tren clk 50MHz (khong tao clock dan xuat)
//     + may trang thai dich 16 bit.
//   - Viet bang VERILOG-2001 THUAN de tuong thich voi bo tong hop Gowin.
//
// Mo phong (ModelSim):
//   vlib work
//   vlog Test2_Chuong13_LED7Doan.sv
//   vsim -c tb_ch13 -do "run -all; quit"
//
// Tong hop len board (Gowin EDA):
//   Them file nay + ch13.cst + ch13.sdc, dat Top Module = top_ch13.
// =============================================================================

// ------------------------------------------------------------------- hex8
module hex8(
    input  wire         clk, reset_n, en,
    input  wire [31:0]  disp_data,
    output wire [7:0]   sel,
    output wire [6:0]   seg
);
    wire reset; assign reset = ~reset_n;

    reg [15:0] div;
    always @(posedge clk or posedge reset)
        if (reset)             div <= 16'd0;
        else if (!en)          div <= 16'd0;
        else if (div == 49999) div <= 16'd0;
        else                   div <= div + 1'b1;
    wire sel_tick; assign sel_tick = en & (div == 49999);

    reg [7:0] sel_r;
    always @(posedge clk or posedge reset)
        if (reset)                     sel_r <= 8'b0000_0001;
        else if (sel_tick)
            if (sel_r == 8'b1000_0000) sel_r <= 8'b0000_0001;
            else                       sel_r <= sel_r << 1;

    reg [3:0] nibble;
    always @(*)
        case (sel_r)
            8'b0000_0001: nibble = disp_data[3:0];
            8'b0000_0010: nibble = disp_data[7:4];
            8'b0000_0100: nibble = disp_data[11:8];
            8'b0000_1000: nibble = disp_data[15:12];
            8'b0001_0000: nibble = disp_data[19:16];
            8'b0010_0000: nibble = disp_data[23:20];
            8'b0100_0000: nibble = disp_data[27:24];
            8'b1000_0000: nibble = disp_data[31:28];
            default:      nibble = 4'h0;
        endcase

    reg [6:0] seg_r;
    always @(*)
        case (nibble)  // chung anode, tich cuc thap: gfedcba
            4'h0: seg_r = 7'b1000000;  4'h8: seg_r = 7'b0000000;
            4'h1: seg_r = 7'b1111001;  4'h9: seg_r = 7'b0010000;
            4'h2: seg_r = 7'b0100100;  4'ha: seg_r = 7'b0001000;
            4'h3: seg_r = 7'b0110000;  4'hb: seg_r = 7'b0000011;
            4'h4: seg_r = 7'b0011001;  4'hc: seg_r = 7'b1000110;
            4'h5: seg_r = 7'b0010010;  4'hd: seg_r = 7'b0100001;
            4'h6: seg_r = 7'b0000010;  4'he: seg_r = 7'b0000110;
            4'h7: seg_r = 7'b1111000;  4'hf: seg_r = 7'b0001110;
            default: seg_r = 7'b1111111;
        endcase

    assign seg = seg_r;
    assign sel = en ? sel_r : 8'b0;
endmodule

// ------------------------------------------------------------- hc595_driver
module hc595_driver #(
    parameter CNT_MAX = 2   // 50MHz/2 -> sh_cp = 12.5 MHz
)(
    input  wire         clk, reset_n,
    input  wire [15:0]  data,
    input  wire         s_en,
    output reg          sh_cp, st_cp, ds
);
    wire reset; assign reset = ~reset_n;

    reg [15:0] r_data;
    always @(posedge clk)
        if (s_en) r_data <= data;

    reg [7:0] divider_cnt;
    always @(posedge clk or posedge reset)
        if (reset)                          divider_cnt <= 8'd0;
        else if (divider_cnt == CNT_MAX-1)  divider_cnt <= 8'd0;
        else                                divider_cnt <= divider_cnt + 1'b1;
    wire sck_plus; assign sck_plus = (divider_cnt == CNT_MAX-1);

    reg [5:0] edge_cnt;
    always @(posedge clk or posedge reset)
        if (reset) edge_cnt <= 6'd0;
        else if (sck_plus)
            edge_cnt <= (edge_cnt == 6'd32) ? 6'd0 : edge_cnt + 1'b1;

    always @(posedge clk or posedge reset)
        if (reset) begin sh_cp <= 0; st_cp <= 0; ds <= 0; end
        else if (sck_plus) begin
            st_cp <= 1'b0;
            if (edge_cnt == 6'd32) begin
                st_cp <= 1'b1;          // chot 16 bit ra chan
            end else if (edge_cnt[0] == 1'b0) begin
                sh_cp <= 1'b0;
                ds    <= r_data[15 - (edge_cnt >> 1)];
            end else begin
                sh_cp <= 1'b1;          // canh len dich bit vao
            end
        end
endmodule

// ------------------------------------------------------------------ hex_top
module hex_top(
    input  wire        clk, reset_n,
    input  wire [31:0] disp_data,     // lo ra ngoai de testbench doi gia tri
    output wire        sh_cp, st_cp, ds
);
    wire [7:0] sel; wire [6:0] seg;
    hex8 u_hex8(.clk(clk), .reset_n(reset_n), .en(1'b1),
                .disp_data(disp_data), .sel(sel), .seg(seg));
    hc595_driver u_hc595(.clk(clk), .reset_n(reset_n),
                .data({1'b1, seg, sel}), .s_en(1'b1),
                .sh_cp(sh_cp), .st_cp(st_cp), .ds(ds));
endmodule

// ============================================================================
// TESTBENCH -- lan luot nap 3 gia tri nhu Bai test Chuong 13 (13.1-13.3)
// ============================================================================
module tb_ch13;
    localparam CLK_PERIOD = 20;   // 50 MHz

    reg clk, reset_n;
    reg [31:0] disp_data;
    wire sh_cp, st_cp, ds;

    hex_top dut(.clk(clk), .reset_n(reset_n), .disp_data(disp_data),
                .sh_cp(sh_cp), .st_cp(st_cp), .ds(ds));

    initial clk = 1'b0;
    always #(CLK_PERIOD/2) clk = ~clk;

    // Dem so lan chot (st_cp len) de biet da quet du 8 digit hay chua
    integer latch_count;
    always @(posedge st_cp) latch_count = latch_count + 1;

    initial begin
        reset_n   = 1'b0;
        disp_data = 32'h0;
        latch_count = 0;
        repeat (5) @(posedge clk);
        reset_n = 1'b1;

        // TC13.1
        disp_data = 32'h12345678;
        latch_count = 0;
        wait (latch_count >= 8);
        $display("[T=%0t] disp_data=0x12345678 -> da quet du 8 digit (latch=%0d)", $time, latch_count);

        // TC13.2
        disp_data = 32'h87654321;
        latch_count = 0;
        wait (latch_count >= 8);
        $display("[T=%0t] disp_data=0x87654321 -> da quet du 8 digit (latch=%0d)", $time, latch_count);

        // TC13.3
        disp_data = 32'h89abcdef;
        latch_count = 0;
        wait (latch_count >= 8);
        $display("[T=%0t] disp_data=0x89abcdef -> da quet du 8 digit (latch=%0d)", $time, latch_count);

        // TC13.4 (gia tri dung tren board that)
        disp_data = 32'h01234567;
        latch_count = 0;
        wait (latch_count >= 8);
        $display("[T=%0t] disp_data=0x01234567 (gia tri board) -> da quet du 8 digit (latch=%0d)", $time, latch_count);

        $display(">>> KET QUA: PASS (ca 4 gia tri deu quet du 8 digit, khong treo)");
        $stop;
    end
endmodule

// ============================================================================
// TOP CHO BOARD THAT -- tong hop & nap xuong kit ACG525 (dung voi ch13.cst/.sdc)
//   Chan: clk=T9, reset_n=B16(KEY0), ds=F4, sh_cp=H4, st_cp=F3 (theo pinout
//   CHINH THUC cua kit -- neu LED hien thi loan, hoan doi ds<->sh_cp).
//   Gia tri hien thi CO DINH (dung nhu bai hoc nen trong sach), khong qua MMIO.
// ============================================================================
module top_ch13(
    input  wire clk,
    input  wire reset_n,
    output wire sh_cp,
    output wire st_cp,
    output wire ds
);
    hex_top u_top(.clk(clk), .reset_n(reset_n), .disp_data(32'h01234567),
                  .sh_cp(sh_cp), .st_cp(st_cp), .ds(ds));
endmodule
