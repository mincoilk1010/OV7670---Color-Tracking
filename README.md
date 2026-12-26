# OV7670 Real-Time Color Tracking on FPGA (Arty A7-35T)

Hệ thống thu ảnh và bám vật theo màu sắc thời gian thực triển khai hoàn toàn bằng **SystemVerilog** trên kit **Digilent Arty A7-35T (Artix-7 `xc7a35ticsg324-1L`)**, sử dụng camera **OV7670 (không FIFO)** và xuất hình qua **Pmod VGA** ($640\times480$ @ ~59,52 Hz).

---

##  Video Demo

> Nhấn vào ảnh bên dưới để xem video chạy thực tế trên YouTube:

[![Demo Red Color Tracking](https://img.youtube.com/vi/<VIDEO_ID>/maxresdefault.jpg)]([https://www.youtube.com/watch?v=<VIDEO_ID>](https://youtube.com/shorts/C9cbxi1QwPM?si=hPeEPeO3BM6y0cDO))
[![Demo Blue Color Tracking](https://img.youtube.com/vi/<VIDEO_ID>/maxresdefault.jpg)]([https://www.youtube.com/watch?v=<VIDEO_ID>](https://youtube.com/shorts/jDq5TNT-V7I?si=XgCrK2bB6MSnJXbU))
[![Demo Blue Color Tracking](https://img.youtube.com/vi/<VIDEO_ID>/maxresdefault.jpg)]([https://www.youtube.com/watch?v=<VIDEO_ID>](https://youtube.com/shorts/Hq3_MY85FcQ?si=7SmpEKI3e0ZwZzeL))
<!-- Hoặc nếu muốn phát video trực tiếp trên GitHub, kéo-thả file .mp4 vào đây và thay thế dòng trên -->

---

##  Tính năng chính

- **Cấu hình OV7670 qua SCCB (200 kHz):** Máy trạng thái nạp tự động 75 thanh ghi sang định dạng **RGB444**, lái `SIOD` chuẩn open-drain (`1'bz`).
- **Thu ảnh & Bộ nhớ khung Dual-Clock BRAM:** Ghép 2 byte/pixel, lấy mẫu $2\times2$ từ $640\times480 \to 320\times240$ (12-bit), đồng bộ giữa miền `PCLK` (camera) và `25 MHz` (VGA), phóng lại $2\times2$ ra màn hình $640\times480$.
- **Phân ngưỡng màu YCbCr (Fixed-Point):** Chuyển đổi `RGB444 -> YCbCr` bằng số học dấu phẩy tĩnh Q8/Q16, hỗ trợ bám **3 màu cơ bản (Đỏ, Xanh lá, Xanh dương)**.
- **Tính trọng tâm, khung bao & Phủ đồ họa (`overlay`):**
  - Đếm tọa độ điểm ảnh (`pixel_coord`) và tích lũy cực trị khung bao, chia tuần tự *restoring division* trong 54 chu kỳ `PCLK` (`centroid`, lọc nhiễu `MIN_COUNT = 200`).
  - Vẽ trực tiếp **tô nổi vùng màu** (xanh lá), **khung bao** (vàng) và **tâm ngắm chữ thập** (tím) lên ảnh gốc.

---

##  Điều khiển trên Kit Arty A7-35T

| Phần cứng | Cổng RTL | Chức năng |
| :--- | :--- | :--- |
| `CK_RST` | `arstn` | Reset toàn hệ thống (tích cực mức thấp) |
| `BTN0` | `i_start` | Bắt đầu cấu hình camera OV7670 (chống dội 20 ms) |
| `SW0` | `i_sw_mode` | `0`: Ảnh màu gốc \| `1`: Bật chế độ bám màu & overlay |
| `SW2..SW1` | `i_sel[1:0]` | `00`: Đỏ \| `01`: Xanh lá \| `10`: Xanh dương \| `11`: Tắt mặt nạ |
| `LD5..LD4` | `o_current_color[1:0]` | Hiển thị mã màu đang chọn |

---

##  Tài nguyên & Định thời (Vivado Post-Implementation)

- **Linh kiện:** `xc7a35ticsg324-1L` (Arty A7-35T)
- **Utilization:** `714 LUT` (3,43%) · `563 FF` (1,35%) · `36,5 BRAM` (73,00%) · `2 DSP` (2,22%) · `38 IO` (18,10%)
- **Timing:** `WNS = +4,026 ns` · `WHS = +0,096 ns` · `0 Failing Endpoints`

---

##  Cấu trúc thư mục

```text
├── src/                # Mã nguồn SystemVerilog (top, cam_*, sccb_master, vga_*, RGB_to_YCrBr, centroid, overlay...)
├── sim/                # Testbench tự kiểm tra (Icarus Verilog + GTKWave)       # File ràng buộc chân & clock (.xdc) cho Arty A7-35T
└── docs/               # Báo cáo chi tiết dự án (PDF / LaTeX)
```

---

##  Mô phỏng nhanh (Icarus Verilog)

```bash
# Ví dụ chạy mô phỏng bộ SCCB và khởi tạo camera
iverilog -g2012 -I. -o sim/sccb.out sim/sccb_master_tb.sv src/sccb_master.sv && vvp sim/sccb.out
iverilog -g2012 -I. -o sim/init.out sim/cam_init_tb.sv src/cam_init.sv src/cam_config.sv src/sccb_master.sv src/ov7670_rom.sv && vvp sim/init.out
iverilog -g2012 -I. -o sim/vga.out  sim/vga_top_tb.sv src/vga_top.sv src/vga_timing.sv src/vga_driver.sv src/mem_bram.sv src/clk_div.sv && vvp sim/vga.out
```

---
