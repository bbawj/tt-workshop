`default_nettype none

// Converts raw scan position (hpos, vpos) into a center-relative,
// signed coordinate pair (dx, dy) for the polar pipeline stages.
module coord_center #(
    parameter integer WIDTH    = 12,
    parameter signed [WIDTH-1:0] CENTER_X = 320,
    parameter signed [WIDTH-1:0] CENTER_Y = 240
) (
    input  wire        [      9:0] hpos,
    input  wire        [      9:0] vpos,
    output wire signed [WIDTH-1:0] dx,
    output wire signed [WIDTH-1:0] dy
);

  // TODO: dx = $signed(hpos) - CENTER_X, dy = $signed(vpos) - CENTER_Y

  assign dx = {{(WIDTH - 10) {1'b0}}, hpos} - CENTER_X;
  assign dy = {{(WIDTH - 10) {1'b0}}, vpos} - CENTER_Y;

endmodule
