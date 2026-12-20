package CohL2Hub;

import Vector::*;
import ConfigReg::*;
import CohIf::*;
import CohFsm::*;
import Ecc::*;

// Multi-master MESI directory L2 hub with SECDED ECC, coherent LR/SC, AMO/AMOCAS, Zicbom/Ziccid, and snoop watchdog.
interface CohL2HubIfc#(numeric type masters, numeric type sets);
  method ActionValue#(Bool) submitReq(
      Bit#(TLog#(masters)) mid,
      Bit#(TLog#(sets))    setIdx,
      Bool                 exclusive,
      CohAmoOp             amo,
      CohCmoOp             cmo,
      Bit#(64)             operand,
      Bit#(64)             cmpVal,
      Bit#(4)              qosId,
      Bool                 acqRel);
  (* always_ready *) method Bool              probeValid;
  (* always_ready *) method Bit#(masters)     probeMask;
  (* always_ready *) method Bit#(TLog#(sets)) probeSet;
  method Action probeAck(Bit#(TLog#(masters)) mid, Bool hasData, Bit#(64) dirtyData);
  (* always_ready *) method Bool              grantValid;
  (* always_ready *) method Bit#(TLog#(masters)) grantMaster;
  (* always_ready *) method Bit#(64)          grantData;
  (* always_ready *) method Bool              grantScOk;
  (* always_ready *) method Bool              grantErr;
  method Action grantAck;
  (* always_ready *) method Bool              icacheInvalPulse;
  (* always_ready *) method Bool              swmrOk;
  (* always_ready *) method Bool              eccUncorrectable;
  (* always_ready *) method Bit#(16)          eccCorrectedCount;
  (* always_ready *) method Bool              snoopTimeout;
  (* always_ready *) method Bit#(64)          peekLine(Bit#(TLog#(sets)) setIdx);
  method Action injectEccFlip(Bit#(TLog#(sets)) setIdx, Bit#(72) flipMask);
  method Action seedLine(Bit#(TLog#(sets)) setIdx, Bit#(64) val);
endinterface

function Bit#(64) applyAmoOp(CohAmoOp op, Bit#(64) oldV, Bit#(64) srcV, Bit#(64) cmpV);
  Int#(64) oldS = unpack(oldV);
  Int#(64) srcS = unpack(srcV);
  if (op == AmoSwap)      return srcV;
  else if (op == AmoAdd)  return oldV + srcV;
  else if (op == AmoXor)  return oldV ^ srcV;
  else if (op == AmoAnd)  return oldV & srcV;
  else if (op == AmoOr)   return oldV | srcV;
  else if (op == AmoMin)  return (oldS < srcS) ? oldV : srcV;
  else if (op == AmoMax)  return (oldS > srcS) ? oldV : srcV;
  else if (op == AmoCas)  return (oldV == cmpV) ? srcV : oldV;
  else                    return oldV;
endfunction

module mkCohL2Hub#(Integer maxProbeCycles)(CohL2HubIfc#(masters, sets))
    provisos (Add#(1, _m, masters), Add#(1, _s, sets));

  Vector#(sets, Reg#(DirState))       dirSt   <- replicateM(mkConfigReg(DirInvalid));
  Vector#(sets, Reg#(Bit#(masters)))  sharers <- replicateM(mkConfigReg(0));
  Vector#(sets, Reg#(Bit#(72)))       dataEcc <- replicateM(mkConfigReg(eccEncode64(0)));

  // Per-master coherent LR/SC reservation table.
  Vector#(masters, Reg#(Bool))              resValid <- replicateM(mkConfigReg(False));
  Vector#(masters, Reg#(Bit#(TLog#(sets)))) resSet   <- replicateM(mkConfigReg(0));

  Reg#(Bit#(2))              fsm      <- mkConfigReg(0); // 0=IDLE, 1=PROBE, 2=GRANT
  Reg#(Bit#(TLog#(masters))) curMid   <- mkConfigReg(0);
  Reg#(Bit#(TLog#(sets)))    curSet   <- mkConfigReg(0);
  Reg#(Bool)                 curExcl  <- mkConfigReg(False);
  Reg#(CohAmoOp)             curAmo   <- mkConfigReg(AmoNone);
  Reg#(CohCmoOp)             curCmo   <- mkConfigReg(CmoNone);
  Reg#(Bit#(64))             curOp    <- mkConfigReg(0);
  Reg#(Bit#(64))             curCmp   <- mkConfigReg(0);
  Reg#(Bit#(masters))        pendMask <- mkConfigReg(0);
  Reg#(Bool)                 gScOkR   <- mkConfigReg(False);
  Reg#(Bit#(64))             gDataR   <- mkConfigReg(0);
  Reg#(Bool)                 gErrR    <- mkConfigReg(False);
  Reg#(Bool)                 icInvR   <- mkConfigReg(False);
  Reg#(Bool)                 ueR      <- mkConfigReg(False);
  Reg#(Bit#(16))             ceCntR   <- mkConfigReg(0);
  Reg#(Bit#(16))             wdogCnt  <- mkConfigReg(0);
  Reg#(Bool)                 wdogErr  <- mkConfigReg(False);

  PulseWire ackW <- mkPulseWire;
  PulseWire reqW <- mkPulseWire;
  PulseWire gntW <- mkPulseWire;

  rule clear_ic_inv (icInvR && !reqW);
    icInvR <= False;
  endrule

  rule tick_snoop_wdog (fsm == 1 && !ackW && !reqW && !gntW);
    if (wdogCnt >= fromInteger(maxProbeCycles)) begin
      wdogErr  <= True;
      pendMask <= 0;
      gErrR    <= True;
      fsm      <= 2;
    end else begin
      wdogCnt <= wdogCnt + 1;
    end
  endrule

  method ActionValue#(Bool) submitReq(
      Bit#(TLog#(masters)) mid,
      Bit#(TLog#(sets))    setIdx,
      Bool                 exclusive,
      CohAmoOp             amo,
      CohCmoOp             cmo,
      Bit#(64)             operand,
      Bit#(64)             cmpVal,
      Bit#(4)              qosId,
      Bool                 acqRel) if (fsm == 0);
    reqW.send;
    Bool isWrite = exclusive || (amo != AmoNone && amo != AmoLr) || (cmo == CmoInval) || (cmo == CmoFlush);
    Bit#(masters) reqMask = 1 << mid;
    DirStepOut#(masters) step = isWrite
      ? cohAcquireExclusive(dirSt[setIdx], sharers[setIdx], reqMask)
      : cohAcquireShared(dirSt[setIdx], sharers[setIdx], reqMask);

    curMid  <= mid;
    curSet  <= setIdx;
    curExcl <= isWrite;
    curAmo  <= amo;
    curCmo  <= cmo;
    curOp   <= operand;
    curCmp  <= cmpVal;
    wdogCnt <= 0;
    wdogErr <= False;
    icInvR  <= (cmo == CmoIcacheInval);

    // If no peers need probing, resolve ECC + LR/SC + AMO immediately.
    if (step.probeMask == 0) begin
      match { .oldD, .ce, .ue } = eccDecode64(dataEcc[setIdx]);
      if (ce) ceCntR <= ceCntR + 1;
      if (ue) ueR <= True;
      Bool scHit = (amo == AmoSc) && resValid[mid] && (resSet[mid] == setIdx);
      Bit#(64) newD = oldD;
      if (amo == AmoSc) begin
        if (scHit) newD = operand;
        resValid[mid] <= False;
      end else if (amo == AmoLr) begin
        resValid[mid] <= True;
        resSet[mid]   <= setIdx;
      end else if (amo != AmoNone) begin
        newD = applyAmoOp(amo, oldD, operand, cmpVal);
      end
      if (isWrite) begin
        for (Integer i = 0; i < valueOf(masters); i = i + 1) begin
          if (fromInteger(i) != mid && resSet[i] == setIdx)
            resValid[i] <= False;
        end
      end
      if (newD != oldD || ce)
        dataEcc[setIdx] <= eccEncode64(newD);
      dirSt[setIdx]   <= (cmo == CmoInval || cmo == CmoFlush) ? DirInvalid : step.nextState;
      sharers[setIdx] <= (cmo == CmoInval || cmo == CmoFlush) ? 0 : step.nextSharers;
      gDataR <= oldD;
      gScOkR <= scHit;
      gErrR  <= ue;
      fsm    <= 2;
    end else begin
      gErrR    <= False;
      pendMask <= step.probeMask;
      fsm      <= 1;
    end
    return True;
  endmethod

  method Bool probeValid = (fsm == 1);
  method Bit#(masters) probeMask = pendMask;
  method Bit#(TLog#(sets)) probeSet = curSet;

  method Action probeAck(Bit#(TLog#(masters)) mid, Bool hasData, Bit#(64) dirtyData);
    if (fsm == 1 && pendMask[mid] == 1'b1) begin
      ackW.send;
      Bit#(masters) nextPm = pendMask & ~(1 << mid);
      Bit#(64) curPlain = hasData ? dirtyData : tpl_1(eccDecode64(dataEcc[curSet]));
      pendMask <= nextPm;
      if (nextPm == 0) begin
        match { .oldD, .ce, .ue } = hasData ? tuple3(dirtyData, False, False) : eccDecode64(dataEcc[curSet]);
        if (ce) ceCntR <= ceCntR + 1;
        if (ue) ueR <= True;
        Bit#(64) newD = oldD;
        Bool scHit = (curAmo == AmoSc) && resValid[curMid] && (resSet[curMid] == curSet);
        if (curAmo == AmoSc) begin
          if (scHit) newD = curOp;
        end else if (curAmo != AmoLr && curAmo != AmoNone) begin
          newD = applyAmoOp(curAmo, oldD, curOp, curCmp);
        end
        for (Integer i = 0; i < valueOf(masters); i = i + 1) begin
          if (fromInteger(i) == curMid) begin
            if (curAmo == AmoSc) resValid[i] <= False;
            else if (curAmo == AmoLr) begin resValid[i] <= True; resSet[i] <= curSet; end
          end else if (curExcl && fromInteger(i) == mid) begin
            resValid[i] <= False;
          end
        end
        dataEcc[curSet] <= eccEncode64(newD);
        Bit#(masters) reqMask = 1 << curMid;
        dirSt[curSet]   <= (curCmo == CmoInval || curCmo == CmoFlush) ? DirInvalid
                           : (curExcl ? DirModified : DirShared);
        sharers[curSet] <= (curCmo == CmoInval || curCmo == CmoFlush) ? 0
                           : (curExcl ? reqMask : (sharers[curSet] | reqMask));
        gDataR <= curPlain;
        gScOkR <= scHit;
        gErrR  <= ue;
        fsm    <= 2;
      end else begin
        if (hasData) dataEcc[curSet] <= eccEncode64(dirtyData);
        if (curExcl) resValid[mid] <= False;
      end
    end
  endmethod

  method Bool grantValid = (fsm == 2);
  method Bit#(TLog#(masters)) grantMaster = curMid;
  method Bit#(64) grantData = gDataR;
  method Bool grantScOk = gScOkR;
  method Bool grantErr = gErrR;

  method Action grantAck;
    if (fsm == 2) begin
      gntW.send;
      fsm <= 0;
    end
  endmethod

  method Bool icacheInvalPulse = icInvR;

  method Bool swmrOk;
    Bool ok = True;
    for (Integer s = 0; s < valueOf(sets); s = s + 1)
      ok = ok && dirSwmrOk(dirSt[s], sharers[s]);
    return ok;
  endmethod

  method Bool eccUncorrectable = ueR;
  method Bit#(16) eccCorrectedCount = ceCntR;
  method Bool snoopTimeout = wdogErr;
  method Bit#(64) peekLine(Bit#(TLog#(sets)) setIdx) = tpl_1(eccDecode64(dataEcc[setIdx]));

  method Action injectEccFlip(Bit#(TLog#(sets)) setIdx, Bit#(72) flipMask);
    dataEcc[setIdx] <= dataEcc[setIdx] ^ flipMask;
  endmethod

  method Action seedLine(Bit#(TLog#(sets)) setIdx, Bit#(64) val);
    dataEcc[setIdx] <= eccEncode64(val);
    dirSt[setIdx]   <= DirInvalid;
    sharers[setIdx] <= 0;
  endmethod
endmodule

endpackage
