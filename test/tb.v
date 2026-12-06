`default_nettype none
`timescale 1ns/1ps

module tb;

  // --- The actual chip, as it will be fabricated ---
  reg        clk;
  reg        rst_n;
  reg        ena;
  reg  [7:0] ui_in;
  reg  [7:0] uio_in;
  wire [7:0] uo_out;
  wire [7:0] uio_out;
  wire [7:0] uio_oe;

  initial begin
    $dumpfile("tb.vcd");
    $dumpvars(0, tb);
  end

  tt_um_snail_shader user_project (
      .ui_in  (ui_in),
      .uo_out (uo_out),
      .uio_in (uio_in),
      .uio_out(uio_out),
      .uio_oe (uio_oe),
      .ena    (ena),
      .clk    (clk),
      .rst_n  (rst_n)
  );

  // --- Standalone instances of each pipeline stage ---
  // Kept separate from user_project so each stage can be driven directly by
  // cocotb without fighting the chip's own internal continuous assigns
  // (e.g. coord_center's hpos/vpos inside user_project are wired straight
  // to vga_sync's outputs there).

  reg         [9:0] cc_hpos, cc_vpos;
  wire signed [11:0] cc_dx, cc_dy;
  coord_center coord_center_unit (
      .hpos(cc_hpos),
      .vpos(cc_vpos),
      .dx  (cc_dx),
      .dy  (cc_dy)
  );

  reg  [11:0] la_r_in, la_theta_in;
  wire [11:0] la_log_r_out, la_theta_out;
  log_approx log_approx_unit (
      .clk      (clk),
      .r_in     (la_r_in),
      .theta_in (la_theta_in),
      .log_r_out(la_log_r_out),
      .theta_out(la_theta_out)
  );

  reg  signed [11:0] cv_dx_in, cv_dy_in;
  wire        [11:0] cv_r_out, cv_theta_out;
  cordic_vectoring cordic_vectoring_unit (
      .clk      (clk),
      .rst_n    (rst_n),
      .dx_in    (cv_dx_in),
      .dy_in    (cv_dy_in),
      .r_out    (cv_r_out),
      .theta_out(cv_theta_out)
  );

  reg         pc_vsync;
  reg  [ 1:0] pc_k_in, pc_c_in;
  reg  [11:0] pc_theta_in, pc_log_r_in;
  wire [11:0] pc_phase_out;
  phase_calc phase_calc_unit (
      .clk      (clk),
      .rst_n    (rst_n),
      .vsync    (pc_vsync),
      .k_in     (pc_k_in),
      .c_in     (pc_c_in),
      .theta_in (pc_theta_in),
      .log_r_in (pc_log_r_in),
      .phase_out(pc_phase_out)
  );

  reg  [11:0] bo_phase_in;
  wire        bo_pixel_out;
  band_output band_output_unit (
      .phase_in (bo_phase_in),
      .pixel_out(bo_pixel_out)
  );

  wire       vs_hsync, vs_vsync, vs_video_active;
  wire [9:0] vs_hpos, vs_vpos;
  vga_sync vga_sync_unit (
      .clk         (clk),
      .rst_n       (rst_n),
      .hsync       (vs_hsync),
      .vsync       (vs_vsync),
      .hpos        (vs_hpos),
      .vpos        (vs_vpos),
      .video_active(vs_video_active)
  );

endmodule
