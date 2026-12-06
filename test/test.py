import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer

SETTLE_CYCLES = 14  # >= ITERATIONS, enough for cordic_vectoring to fully propagate
LOG_APPROX_LATENCY = 3  # pipeline depth of log_approx.v's r_in -> log_r_out path


@cocotb.test()
async def test_coord_center(dut):
    """coord_center: hpos/vpos -> centered dx/dy (pure combinational)."""
    cc = dut.coord_center_unit
    cases = [
        (320, 240, 0, 0),      # center pixel
        (0, 0, -320, -240),    # top-left corner
        (639, 479, 319, 239),  # bottom-right corner
        (420, 240, 100, 0),    # off-center in x only
        (320, 340, 0, 100),    # off-center in y only
    ]
    for hpos, vpos, exp_dx, exp_dy in cases:
        cc.hpos.value = hpos
        cc.vpos.value = vpos
        await Timer(1, unit="ns")
        assert cc.dx.value.to_signed() == exp_dx, f"dx mismatch at hpos={hpos} vpos={vpos}"
        assert cc.dy.value.to_signed() == exp_dy, f"dy mismatch at hpos={hpos} vpos={vpos}"


@cocotb.test()
async def test_log_approx_monotonic(dut):
    """log_approx: output should strictly increase for each successive r_in,
    including values that aren't exact powers of two."""
    clock = Clock(dut.clk, 10, unit="ns")
    cocotb.start_soon(clock.start())

    la = dut.log_approx_unit
    la.theta_in.value = 0
    prev = None
    for r in (1, 2, 3, 4, 6, 8, 12, 16, 24, 100, 1000, 2048, 3072, 4095):
        la.r_in.value = r
        for _ in range(LOG_APPROX_LATENCY):
            await RisingEdge(dut.clk)
        await Timer(1, unit="ns")
        out = int(la.log_r_out.value)
        if prev is not None:
            assert out > prev, f"log_r_out did not increase at r_in={r} (got {out}, prev {prev})"
        prev = out


@cocotb.test()
async def test_phase_calc(dut):
    """phase_calc: phase_out = (theta_in << k_in) + (log_r_in << c_in) + frame_phase.
    k_in/c_in are runtime-adjustable (set to 2/1 here for the test cases below).
    frame_phase only advances on a vsync falling edge, so holding vsync high
    keeps it at 0 (reset value) for the static cases."""
    clock = Clock(dut.clk, 10, unit="ns")
    cocotb.start_soon(clock.start())

    pc = dut.phase_calc_unit
    dut.rst_n.value = 0
    pc.vsync.value = 1
    pc.k_in.value = 2
    pc.c_in.value = 1
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    dut.rst_n.value = 1

    cases = [
        (100, 50, (100 << 2) + (50 << 1)),
        (0, 0, 0),
        (1, 1, (1 << 2) + (1 << 1)),
    ]
    for theta_in, log_r_in, expected in cases:
        pc.theta_in.value = theta_in
        pc.log_r_in.value = log_r_in
        await Timer(1, unit="ns")
        got = int(pc.phase_out.value)
        assert got == (expected & 0xFFF), f"phase_out mismatch at theta_in={theta_in} log_r_in={log_r_in}: got {got}, expected {expected & 0xFFF}"

    # A vsync falling edge should bump frame_phase by FRAME_STEP (default 100),
    # shifting phase_out by the same amount on the next cycle.
    pc.theta_in.value = 0
    pc.log_r_in.value = 0
    pc.vsync.value = 0
    await RisingEdge(dut.clk)
    await Timer(1, unit="ns")
    got = int(pc.phase_out.value)
    assert got == 100, f"frame_phase should be 100 after one vsync falling edge, got {got}"


@cocotb.test()
async def test_band_output(dut):
    """band_output: pixel_out = phase_in[WIDTH-1] (top bit of the wrapped phase)."""
    bo = dut.band_output_unit
    cases = [
        (0x000, 0),  # MSB clear
        (0x7FF, 0),  # everything but the MSB set -> MSB still clear
        (0x800, 1),  # only the MSB set
        (0xFFF, 1),  # MSB set
    ]
    for phase_in, expected in cases:
        bo.phase_in.value = phase_in
        await Timer(1, unit="ns")
        got = int(bo.pixel_out.value)
        assert got == expected, f"pixel_out mismatch at phase_in=0x{phase_in:x}: got {got}, expected {expected}"


@cocotb.test()
async def test_clocked_stages(dut):
    """cordic_vectoring and vga_sync, sharing one clock."""
    clock = Clock(dut.clk, 10, unit="ns")
    cocotb.start_soon(clock.start())

    dut.rst_n.value = 0
    dut.ena.value = 1
    dut.ui_in.value = 0
    dut.uio_in.value = 0
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    dut.rst_n.value = 1

    cv = dut.cordic_vectoring_unit

    async def check_cordic(dx, dy, exp_r, exp_theta, r_tol, theta_tol):
        cv.dx_in.value = dx
        cv.dy_in.value = dy
        for _ in range(SETTLE_CYCLES):
            await RisingEdge(dut.clk)
        await Timer(1, unit="ns")
        r = int(cv.r_out.value)
        theta = int(cv.theta_out.value)
        assert abs(r - exp_r) <= r_tol, f"r mismatch dx={dx} dy={dy}: got {r}, expected ~{exp_r}"
        assert abs(theta - exp_theta) <= theta_tol, f"theta mismatch dx={dx} dy={dy}: got {theta}, expected ~{exp_theta}"

    # r_out carries the uncorrected CORDIC gain (~1.6467x), not true magnitude.
    # theta_out is in "turns" units: 4096 == 360 degrees, 1024 == 90 degrees.
    await check_cordic(100, 0, 169, 0, 20, 30)       # along +x axis
    await check_cordic(0, 100, 168, 1024, 20, 30)    # along +y axis -> 90 deg
    await check_cordic(-100, 0, 169, 2048, 20, 30)   # along -x axis -> 180 deg
    await check_cordic(-100, -50, 188, 2350, 30, 40) # third quadrant, ~206.57 deg

    vs = dut.vga_sync_unit

    # Reset forces hpos/vpos to wrap to 0 every cycle; releasing it on a
    # clock edge means counting starts fresh from 0 on the next edge.
    vs_rst_n = dut.rst_n
    vs_rst_n.value = 0
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    vs_rst_n.value = 1
    await Timer(1, unit="ns")
    assert int(vs.hpos.value) == 0, f"hpos should start at 0 right after reset, got {int(vs.hpos.value)}"
    assert int(vs.vpos.value) == 0, f"vpos should start at 0 right after reset, got {int(vs.vpos.value)}"
    assert int(vs.video_active.value) == 1, "video_active should be set at hpos=0, vpos=0"

    # hpos should free-run, incrementing once per clock while in the line.
    for expected in range(1, 6):
        await RisingEdge(dut.clk)
        await Timer(1, unit="ns")
        assert int(vs.hpos.value) == expected, f"hpos should be {expected}, got {int(vs.hpos.value)}"

    # Advance to hpos == H_DISPLAY (640): video_active should drop here.
    for _ in range(640 - 5):
        await RisingEdge(dut.clk)
    await Timer(1, unit="ns")
    assert int(vs.hpos.value) == 640
    assert int(vs.video_active.value) == 0, "video_active should clear once hpos reaches H_DISPLAY"

    # Advance into the horizontal sync window (H_SYNC_START=656..H_SYNC_END=751)
    # hsync is registered, so it reflects the PREVIOUS cycle's hpos.
    for _ in range(656 - 640 + 1):  # one extra cycle for the register delay
        await RisingEdge(dut.clk)
    await Timer(1, unit="ns")
    assert int(vs.hsync.value) == 0, "hsync should be asserted (active-low) inside the sync window"


@cocotb.test()
async def test_pipeline_latency_alignment(dut):
    """project.v: hsync/vsync/video_active must be delayed by PIPE_LATENCY
    cycles (cordic_vectoring's ITERATIONS + log_approx's pipeline depth) so
    they stay aligned with `pixel`, which lags hpos/vpos by that much. If the
    delay is missing or the wrong length, the displayed image shifts relative
    to the sync signals, which shows up as a seam at the start of each line."""
    clock = Clock(dut.clk, 10, unit="ns")
    cocotb.start_soon(clock.start())

    chip = dut.user_project
    pipe_latency = int(chip.PIPE_LATENCY.value)

    dut.rst_n.value = 0
    dut.ena.value = 1
    dut.ui_in.value = 0
    dut.uio_in.value = 0
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    dut.rst_n.value = 1

    # Record the raw (undelayed) video_active each cycle, then check that
    # video_active_d reproduces that same history, offset by pipe_latency.
    history = []
    for _ in range(pipe_latency + 20):
        await RisingEdge(dut.clk)
        await Timer(1, unit="ns")
        history.append(int(chip.video_active.value))
        if len(history) > pipe_latency:
            expected = history[-(pipe_latency + 1)]
            got = int(chip.video_active_d.value)
            assert got == expected, (
                f"video_active_d not aligned: expected {expected} "
                f"(video_active from {pipe_latency} cycles ago), got {got}"
            )
