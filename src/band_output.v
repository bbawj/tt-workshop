`default_nettype none

// Thresholds the wrapped phase into alternating bands, producing the
// visible black/white (or on/off) spiral stripes.
module band_output #(
    parameter integer WIDTH = 12
) (
    input  wire [WIDTH-1:0] phase_in,
    output wire             pixel_out  // 1 = "on" band colour, 0 = background
);

  // TODO: pixel_out = phase_in[WIDTH-1] (which half of the wrapped phase
  // we're in), giving alternating light/dark spiral bands. Widen to
  // phase_in[WIDTH-1:WIDTH-2] etc. for more/thinner bands per turn.

  assign pixel_out = phase_in[WIDTH-1];

endmodule
