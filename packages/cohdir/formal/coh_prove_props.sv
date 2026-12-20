module coh_prove_props (
  input logic       clk,
  input logic [1:0] set_idx,
  input logic [1:0] op,
  input logic [1:0] sid
);
  logic rst_n = 1'b0;
  always @(posedge clk) rst_n <= 1'b1;

  logic swmr_ok;
  logic [6:0] step_out;
  logic rdy;

  mkCohdirFormalTop dut (
    .CLK(clk),
    .RST_N(rst_n),
    .access_setIdx(set_idx),
    .access_op(op),
    .access_sharerId(sid),
    .EN_access(rst_n),
    .RDY_access(rdy),
    .access(step_out),
    .swmrOk(swmr_ok)
  );

  // Unbounded k-induction proof of SWMR invariant across every reachable state.
  always @(posedge clk) begin
    if (rst_n) begin
      p_swmr_unbounded: assert (swmr_ok == 1'b1);
    end
  end
endmodule
