"""IOMMU behavioral testbench: bypass, valid translation, permission fault + IRQ, and invalidation."""
import pathlib
import sys

out = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else ".")
out.mkdir(parents=True, exist_ok=True)

(out / "IommuTb.bsv").write_text('''package IommuTb;

import RegIf::*;
import Iommu::*;

(* synthesize *)
module mkIommuTb(Empty);
  IommuIfc#(8, 32, 4) dut <- mkIommu(IommuCfg { reserved: 0 });
  Reg#(Bit#(8)) step <- mkReg(0);
  Reg#(Bool) bad <- mkReg(False);

  rule run;
    case (step)
      0: noAction;
      1: begin
        let _ <- dut.regs.access(RegReq { addr: 8'h14, write: True, wdata: 32'hABCD_0001, wstrb: 4'hF });
      end
      3: begin
        let rsp <- dut.regs.access(RegReq { addr: 8'h18, write: False, wdata: 0, wstrb: 4'hF });
        if (rsp.rdata != 32'hABCD_0000) begin $display("FAIL bypass=%08h", rsp.rdata); bad <= True; end
        let _ <- dut.regs.access(RegReq { addr: 8'h00, write: True, wdata: 1, wstrb: 4'hF });
      end
      4: begin
        let _ <- dut.regs.access(RegReq { addr: 8'h08, write: True, wdata: 0, wstrb: 4'hF });
      end
      5: begin
        let _ <- dut.regs.access(RegReq { addr: 8'h10, write: True, wdata: 32'h8005_0007, wstrb: 4'hF });
      end
      6: begin
        let _ <- dut.regs.access(RegReq { addr: 8'h0C, write: True, wdata: 32'h1234_0003, wstrb: 4'hF });
      end
      7: begin
        let _ <- dut.regs.access(RegReq { addr: 8'h14, write: True, wdata: 32'h1234_0007, wstrb: 4'hF });
      end
      9: begin
        let rsp <- dut.regs.access(RegReq { addr: 8'h18, write: False, wdata: 0, wstrb: 4'hF });
        if (rsp.rdata != 32'h8005_0000 || dut.irq) begin $display("FAIL xl=%08h irq=%b", rsp.rdata, dut.irq); bad <= True; end
        let _ <- dut.regs.access(RegReq { addr: 8'h14, write: True, wdata: 32'h1234_0107, wstrb: 4'hF });
      end
      10: begin
        if (!dut.irq) begin $display("FAIL write fault irq expected"); bad <= True; end
        let _ <- dut.regs.access(RegReq { addr: 8'h04, write: True, wdata: 1, wstrb: 4'hF });
      end
      11: begin
        let _ <- dut.regs.access(RegReq { addr: 8'h00, write: True, wdata: 3, wstrb: 4'hF });
      end
      12: begin
        if (dut.irq) begin $display("FAIL irq clear"); bad <= True; end
        let _ <- dut.regs.access(RegReq { addr: 8'h14, write: True, wdata: 32'h1234_0007, wstrb: 4'hF });
      end
      13: begin
        if (!dut.irq) begin $display("FAIL post-inval should fault"); bad <= True; end
      end
      default: if (step >= 14) begin
        if (bad) $finish(1);
        else begin $display("PASS IommuTb"); $finish(0); end
      end
    endcase
    step <= step + 1;
  endrule
endmodule

endpackage
''', encoding="utf-8")
