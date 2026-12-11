package CohDir;

import Vector::*;
import CohIf::*;
import CohFsm::*;

typedef enum { OpAcqShared = 0, OpAcqExcl = 1, OpRelease = 2 } CohDirOp
  deriving (Bits, Eq, FShow);

interface CohDirIfc#(numeric type sets, numeric type sharers);
  method ActionValue#(DirStepOut#(sharers)) access(
      Bit#(TLog#(sets)) setIdx, CohDirOp op, Bit#(TLog#(sharers)) sharerId);
  (* always_ready *) method DirState         stateOf(Bit#(TLog#(sets)) setIdx);
  (* always_ready *) method Bit#(sharers)    sharersOf(Bit#(TLog#(sets)) setIdx);
  (* always_ready *) method CohPerm          permOf(Bit#(TLog#(sets)) setIdx, Bit#(TLog#(sharers)) sharerId);
  (* always_ready *) method Bool             swmrOk;
endinterface

module mkCohDir(CohDirIfc#(sets, sharers))
    provisos (Add#(1, _s, sets), Add#(1, _n, sharers));
  Vector#(sets, Reg#(DirState))       states <- replicateM(mkReg(DirInvalid));
  Vector#(sets, Reg#(Bit#(sharers)))  masks  <- replicateM(mkReg(0));

  method ActionValue#(DirStepOut#(sharers)) access(
      Bit#(TLog#(sets)) setIdx, CohDirOp op, Bit#(TLog#(sharers)) sharerId);
    DirState curSt = states[setIdx];
    Bit#(sharers) curSh = masks[setIdx];
    Bit#(sharers) reqMask = 1 << sharerId;

    DirStepOut#(sharers) out = case (op)
      OpAcqShared: cohAcquireShared(curSt, curSh, reqMask);
      OpAcqExcl:   cohAcquireExclusive(curSt, curSh, reqMask);
      default:     cohRelease(curSt, curSh, reqMask);
    endcase;

    states[setIdx] <= out.nextState;
    masks[setIdx]  <= out.nextSharers;
    return out;
  endmethod

  method DirState stateOf(Bit#(TLog#(sets)) setIdx) = states[setIdx];
  method Bit#(sharers) sharersOf(Bit#(TLog#(sets)) setIdx) = masks[setIdx];

  method CohPerm permOf(Bit#(TLog#(sets)) setIdx, Bit#(TLog#(sharers)) sharerId);
    if (masks[setIdx][sharerId] == 0)
      return PermNone;
    else if (states[setIdx] == DirModified)
      return PermTip;
    else
      return PermBranch;
  endmethod

  method Bool swmrOk;
    Bool ok = True;
    for (Integer i = 0; i < valueOf(sets); i = i + 1)
      ok = ok && dirSwmrOk(states[i], masks[i]);
    return ok;
  endmethod
endmodule

endpackage
