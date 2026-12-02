`default_nettype none

// Standard VGA 640x480 @ 60Hz timing generator, ported from TinyTapeout's
// vga-playground example
module vga_sync #(
    parameter H_DISPLAY = 640,
    parameter H_FRONT   = 16,
    parameter H_SYNC    = 96,
    parameter H_BACK    = 48,
    parameter V_DISPLAY = 480,
    parameter V_FRONT   = 10,
    parameter V_SYNC    = 2,
    parameter V_BACK    = 33
) (
    input  wire       clk,
    input  wire       rst_n,
    output reg        hsync,
    output reg        vsync,
    output reg  [9:0] hpos,
    output reg  [9:0] vpos,
    output wire       video_active
);

  localparam H_SYNC_START = H_DISPLAY + H_FRONT;
  localparam H_SYNC_END = H_DISPLAY + H_FRONT + H_SYNC - 1;
  localparam H_MAX = H_DISPLAY + H_BACK + H_FRONT + H_SYNC - 1;
  localparam V_SYNC_START = V_DISPLAY + V_FRONT;
  localparam V_SYNC_END = V_DISPLAY + V_FRONT + V_SYNC - 1;
  localparam V_MAX = V_DISPLAY + V_BACK + V_FRONT + V_SYNC - 1;

  wire hmaxxed = (hpos == H_MAX) || !rst_n;
  wire vmaxxed = (vpos == V_MAX) || !rst_n;

  // horizontal position counter
  always @(posedge clk) begin
    hsync <= ~(hpos >= H_SYNC_START && hpos <= H_SYNC_END);
    if (hmaxxed) hpos <= 0;
    else hpos <= hpos + 1;
  end

  // vertical position counter
  always @(posedge clk) begin
    vsync <= ~(vpos >= V_SYNC_START && vpos <= V_SYNC_END);
    if (hmaxxed) begin
      if (vmaxxed) vpos <= 0;
      else vpos <= vpos + 1;
    end
  end

  // video_active is set when the beam is in the visible frame
  assign video_active = (hpos < H_DISPLAY) && (vpos < V_DISPLAY);

endmodule
