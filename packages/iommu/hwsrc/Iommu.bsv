package Iommu;

import Vector::*;
import RegIf::*;
import IommuRegs::*;

typedef struct {
  Bit#(1) reserved;
} IommuCfg;

interface IommuIfc#(numeric type aw, numeric type dw, numeric type tlbEntries);
  interface RegIf#(aw, dw) regs;
  (* always_ready *) method Bool irq;
endinterface

module mkIommu#(IommuCfg cfg)(IommuIfc#(aw, dw, tlbEntries))
    provisos (Mul#(TDiv#(dw, 8), 8, dw), Add#(_a, 8, aw), Add#(_w0, 1, dw), Add#(_w1, 32, dw), Add#(_w2, 8, dw));

  IommuRegsIfc#(aw, dw) r <- mkIommuRegs;

  Integer nTlb = valueOf(tlbEntries);
  Vector#(tlbEntries, Reg#(Bit#(32))) tagV <- replicateM(mkReg(0));
  Vector#(tlbEntries, Reg#(Bit#(32))) paV  <- replicateM(mkReg(0));

  Reg#(Bit#(32)) rspPaR  <- mkReg(0);
  Reg#(Bit#(32)) faultR  <- mkReg(0);
  Reg#(Bool)     irqR    <- mkReg(False);
  Reg#(Bool)     invalClrR <- mkReg(False);

  rule drive_id;
    r.arch_id_in(32'h0600_0046);
    r.cap_in(fromInteger(nTlb));
    r.version_in(32'h0001_0000);
    r.rsp_pa_in(rspPaR);
    r.fault_info_in(faultR);
    r.ipsr_in(irqR ? 32'h1 : 32'h0);
    if (invalClrR) begin
      r.fctl_inval_in(0);
      invalClrR <= False;
    end
  endrule

  interface RegIf regs;
    method ActionValue#(RegRsp#(dw)) access(RegReq#(aw, dw) req);
      Bit#(8) a = truncate(req.addr);
      if (req.write) begin
        Bit#(32) v = truncate(req.wdata);
        if (a == 8'h00 && v[1] == 1'b1) begin
          for (Integer i = 0; i < nTlb; i = i + 1) tagV[i] <= 0;
          invalClrR <= True;
        end else if (a == 8'h04 && v[0] == 1'b1) begin
          irqR <= False;
        end else if (a == 8'h0C) begin
          Bit#(32) idx32 = zeroExtend(r.entry_idx_idx);
          if (idx32 < fromInteger(nTlb)) begin
            tagV[r.entry_idx_idx] <= v;
            paV[r.entry_idx_idx]  <= r.entry_pa;
          end
        end else if (a == 8'h14) begin
          if (r.fctl_en == 1'b0) begin
            rspPaR <= { v[31:12], 12'h0 };
          end else begin
            Bit#(20) vpn = v[31:12];
            Bool isWr = (v[8] == 1'b1);
            Bit#(8) did = v[7:0];
            Bool hit = False;
            Bool permOk = False;
            Bit#(20) ppn = 0;
            for (Integer i = 0; i < nTlb; i = i + 1) begin
              Bit#(32) t = tagV[i];
              Bit#(32) p = paV[i];
              if (t[0] == 1'b1 && t[31:12] == vpn && p[7:0] == did) begin
                hit = True;
                ppn = p[31:12];
                permOk = isWr ? (t[2] == 1'b1) : (t[1] == 1'b1);
              end
            end
            if (hit && permOk) begin
              rspPaR <= { ppn, 12'h0 };
            end else begin
              rspPaR <= 0;
              faultR <= { vpn, 4'h0, (hit ? 7'h0D : 7'h0C), 1'b1 };
              irqR   <= True;
            end
          end
        end
      end
      let rsp <- r.regs.access(req);
      return rsp;
    endmethod
  endinterface

  method Bool irq = irqR;
endmodule

endpackage
