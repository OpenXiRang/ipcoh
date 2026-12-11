package Iopmp;

import Vector::*;
import ConfigReg::*;
import RegIf::*;
import IopmpRegs::*;
import PmpMatch::*;

typedef struct {
  Bool lockable;
} IopmpCfg;

interface IopmpIfc#(numeric type aw, numeric type dw, numeric type entries);
  interface RegIf#(aw, dw) regs;
  (* always_ready *) method Bool irq;
endinterface

module mkIopmp#(IopmpCfg cfg)(IopmpIfc#(aw, dw, entries))
    provisos (Mul#(TDiv#(dw, 8), 8, dw), Add#(_a, 8, aw), Add#(_w0, 32, dw));

  IopmpRegsIfc#(aw, dw) r <- mkIopmpRegs;

  Integer nEnt = valueOf(entries);
  Vector#(entries, Reg#(Bit#(32))) entAddr <- replicateM(mkConfigReg(0));
  Vector#(entries, Reg#(Bit#(8)))  entCfg  <- replicateM(mkConfigReg(0));

  Reg#(Bit#(32)) chkStsR  <- mkConfigReg(0);
  Reg#(Bool)     errValR  <- mkConfigReg(False);
  Reg#(Bit#(32)) errInfR  <- mkConfigReg(0);
  Reg#(Bit#(32)) errAddrR <- mkConfigReg(0);

  (* no_implicit_conditions, fire_when_enabled *)
  rule drive_regs;
    Bit#(16) n16 = fromInteger(nEnt);
    r.arch_id_in(32'h0600_0061);
    r.cap_in({ 15'b0, pack(cfg.lockable), n16 });
    r.version_in(32'h0001_0000);
    r.chk_sts_in(chkStsR);
    r.err_info_in({ pack(errValR), errInfR[30:0] });
    r.err_addr_in(errAddrR);
    r.entry0_addr_rd_in(entAddr[0]);
    r.entry0_cfg_rd_in(zeroExtend(entCfg[0]));
  endrule

  interface RegIf regs;
    method ActionValue#(RegRsp#(dw)) access(RegReq#(aw, dw) req);
      Bit#(8) a = truncate(req.addr);
      if (req.write) begin
        Bit#(32) v = truncate(req.wdata);
        if (a == 8'h10 && v[0] == 1'b1) begin
          Bit#(32) idx = r.entry_idx;
          for (Integer i = 0; i < nEnt; i = i + 1) begin
            if (idx == fromInteger(i)) begin
              Bool isLocked = cfg.lockable && (entCfg[i][7] == 1'b1);
              if (!isLocked) begin
                entAddr[i] <= r.entry_addr;
                entCfg[i]  <= r.entry_cfg[7:0];
              end
            end
          end
        end else if (a == 8'h20 && v[0] == 1'b1) begin
          Bit#(5) rrid = r.chk_rrid[4:0];
          Bool rridOk = ((r.srcmd_en & (32'h1 << rrid)) != 0);
          Bit#(2) attr = r.chk_attr[1:0];
          Bit#(32) pa = r.chk_addr;
          Bool matched = False;
          Bool permOk  = False;
          for (Integer i = 0; i < nEnt; i = i + 1) begin
            Bit#(32) prevA = (i == 0) ? 0 : entAddr[i - 1];
            Bit#(8) c = entCfg[i];
            if (!matched && pmpMatch(pa, prevA, entAddr[i], c[4:3])) begin
              matched = True;
              permOk  = pmpPermOk(c, attr);
            end
          end
          Bool allow = rridOk && matched && permOk;
          chkStsR <= { 29'b0, 1'b1, pack(!allow), pack(allow) };
          if (!allow) begin
            errValR  <= True;
            errInfR  <= { 16'b0, 3'b0, rrid, 6'b0, attr };
            errAddrR <= pa;
          end
        end else if (a == 8'h34 && v[0] == 1'b1) begin
          errValR <= False;
        end
      end
      let rsp <- r.regs.access(req);
      return rsp;
    endmethod
  endinterface

  method Bool irq = errValR && (r.err_cfg[0] == 1'b1);
endmodule

endpackage
