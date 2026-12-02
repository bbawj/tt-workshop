`default_nettype none

// Cheap approximation of ln(r) (or log2(r)) via the position of the
// highest set bit (priority encoder), optionally refined with the next
// couple of bits for a linear interpolation between octaves.
module log_approx #(
    parameter integer WIDTH = 12
) (
    input  wire [WIDTH-1:0] r_in,
    output wire [WIDTH-1:0] log_r_out
);

  // priority-encode the MSB position of r_in to get floor(log2(r)),
  // then use the following 1-2 bits below that position to interpolate
  // within the octave for a smoother gradient.

  integer pos_temp;
  reg [WIDTH-1:0] pos;
  reg [1:0] msb2;
  always_comb begin
    pos_temp = '0;
    pos = '0;
    msb2 = '0;
    for (integer i = 0; i < WIDTH; i = i + 1) begin
      if (r_in[i] == 1'b1) begin
        pos_temp = i;
        pos = pos_temp[WIDTH-1:0];
        msb2 = (i == 0) ? (2'b0) : ((i == 1'b1) ? {1'b0, r_in[0]} : r_in[i-1-:2]);
      end
    end
  end

  assign log_r_out = {pos << 2, msb2};

endmodule
