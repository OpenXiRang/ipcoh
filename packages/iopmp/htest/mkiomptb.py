"""IOPMP behavioral testbench: TOR/NAPOT check, RRID filter, lock enforcement, violation IRQ."""
import json
import pathlib
import sys

out = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else ".").resolve()
out.mkdir(parents=True, exist_ok=True)
cfg = json.loads(sys.argv[2]) if len(sys.argv) > 2 else {}
label = cfg.get("label", "")
k = cfg.get("knobs") or {}
entries = int(k.get("entries", 8))
lockable = bool(k.get("lockable", True))

(out / f"Iopmp{label}Tb.bsv").write_text(f'''package Iopmp{label}Tb;

import ConfigReg::*;
import RegIf::*;
import Iopmp::*;

(* synthesize *)
module mkIopmp{label}Tb(Empty);
  IopmpIfc#(8, 32, {entries}) dut <- mkIopmp(IopmpCfg {{ lockable: {str(lockable).title()} }});
  Reg#(Bit#(8)) step <- mkConfigReg(0);
  Reg#(Bool) bad <- mkReg(False);
  Reg#(Bool) irqObs <- mkConfigReg(False);

  rule obs_irq;
    irqObs <= dut.irq;
  endrule

  rule run;
    Bool failNow = False;
    case (step)
      0: noAction;
      1: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h30, write: True, wdata: 32'h1, wstrb: 4'hF }}); // err_cfg IE=1
      end
      2: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h00, write: True, wdata: 32'h1, wstrb: 4'hF }}); // srcmd RRID 0
      end
      3: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h04, write: True, wdata: 32'h0, wstrb: 4'hF }});
      end
      4: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h08, write: True, wdata: 32'h107F, wstrb: 4'hF }}); // NAPOT [0x1000..0x10FF]
      end
      5: begin
        // A=3 (NAPOT), R=1, L=lockable -> 0x99
        let _ <- dut.regs.access(RegReq {{ addr: 8'h0C, write: True, wdata: 32'h0000_0099, wstrb: 4'hF }});
      end
      6: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h10, write: True, wdata: 32'h1, wstrb: 4'hF }});
      end
      7: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h18, write: True, wdata: 32'h1020, wstrb: 4'hF }}); // inside R OK
      end
      8: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h20, write: True, wdata: 32'h1, wstrb: 4'hF }});
      end
      9: begin
        let rsp <- dut.regs.access(RegReq {{ addr: 8'h24, write: False, wdata: 0, wstrb: 4'hF }});
        if (rsp.rdata[2:0] != 3'b101) begin $display("FAIL allow sts=%08h", rsp.rdata); failNow = True; end
      end
      10: begin
        if ({str(lockable).title()}) begin
          let _ <- dut.regs.access(RegReq {{ addr: 8'h08, write: True, wdata: 32'h2000, wstrb: 4'hF }}); // attempt tamper
        end
      end
      11: begin
        if ({str(lockable).title()}) begin
          let _ <- dut.regs.access(RegReq {{ addr: 8'h10, write: True, wdata: 32'h1, wstrb: 4'hF }});
        end
      end
      12: begin
        let r0 <- dut.regs.access(RegReq {{ addr: 8'h38, write: False, wdata: 0, wstrb: 4'hF }});
        if ({str(lockable).title()} && r0.rdata != 32'h107F) begin $display("FAIL lock broken %08h", r0.rdata); failNow = True; end
      end
      13: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h1C, write: True, wdata: 32'h1, wstrb: 4'hF }}); // write denied
      end
      14: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h20, write: True, wdata: 32'h1, wstrb: 4'hF }});
      end
      16: begin
        let rsp <- dut.regs.access(RegReq {{ addr: 8'h24, write: False, wdata: 0, wstrb: 4'hF }});
        let ea  <- dut.regs.access(RegReq {{ addr: 8'h2C, write: False, wdata: 0, wstrb: 4'hF }});
        if (rsp.rdata[2:0] != 3'b110 || !irqObs || ea.rdata != 32'h1020) begin
          $display("FAIL deny sts=%08h irq=%b addr=%08h", rsp.rdata, irqObs, ea.rdata);
          failNow = True;
        end
      end
      default: if (step >= 18) begin
        if (bad || failNow) $finish(1);
        else begin $display("PASS IopmpTb"); $finish(0); end
      end
    endcase
    if (failNow) bad <= True;
    step <= step + 1;
  endrule
endmodule

endpackage
''', encoding="utf-8")
