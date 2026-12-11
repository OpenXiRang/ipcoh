module cohdir_props (
  input logic       clk,
  input logic       rst_n,
  input logic       en,
  input logic [1:0] set_idx,
  input logic [1:0] op,
  input logic [1:0] sharer_id
);
  logic [10:0] step_out;
  logic [1:0]  st_cur, perm_cur;
  logic [3:0]  sh_cur;
  logic        swmr_ok;
  logic [2:0]  cyc;
  logic [3:0]  req_mask;

  assign req_mask = 4'b0001 << sharer_id;

  // DirStepOut#(4): nextState[10:9], nextSharers[8:5], probeMask[4:1], grantMod[0]
  wire [1:0] out_state   = step_out[10:9];
  wire [3:0] out_sharers = step_out[8:5];
  wire [3:0] out_probe   = step_out[4:1];
  wire       out_mod     = step_out[0];

  mkCohdirFormalTop dut (
    .CLK(clk),
    .RST_N(rst_n),
    .EN_access(en),
    .access_setIdx(set_idx),
    .access_op(op),
    .access_sharerId(sharer_id),
    .access(step_out),
    .RDY_access(),
    .stateOf_setIdx(set_idx),
    .stateOf(st_cur),
    .sharersOf_setIdx(set_idx),
    .sharersOf(sh_cur),
    .permOf_setIdx(set_idx),
    .permOf_sharerId(sharer_id),
    .permOf(perm_cur),
    .swmrOk(swmr_ok)
  );

  initial cyc = 3'd0;
  always @(*) begin
    assume (rst_n == (cyc != 3'd0));
    assume (op <= 2'd2);
  end

  always @(posedge clk) begin
    cyc <= (cyc == 3'd7) ? 3'd7 : (cyc + 3'd1);
  end

  always @(posedge clk) if (rst_n) begin
    p_swmr_invariant: assert (swmr_ok == 1'b1);
    p_modified_onehot: assert ((st_cur != 2'd2) || $onehot(sh_cur));
    p_invalid_empty:   assert ((st_cur != 2'd0) || (sh_cur == 4'd0));
    p_perm_consistent: assert ((st_cur != 2'd2) || !sh_cur[sharer_id] || (perm_cur == 2'd3));
    if (en && op == 2'd1) begin
      p_excl_probes_others: assert (out_probe == ((st_cur == 2'd0) ? 4'd0 : (sh_cur & ~req_mask)));
      p_excl_single_writer: assert (out_state == 2'd2 && out_sharers == req_mask && out_mod == 1'b1);
    end
  end
endmodule
