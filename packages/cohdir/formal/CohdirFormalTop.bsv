package CohdirFormalTop;

import CohIf::*;
import CohFsm::*;
import CohDir::*;

interface CohdirFormalIfc;
  method ActionValue#(DirStepOut#(4)) access(Bit#(2) setIdx, Bit#(2) op, Bit#(2) sharerId);
  (* always_ready *) method DirState stateOf(Bit#(2) setIdx);
  (* always_ready *) method Bit#(4)  sharersOf(Bit#(2) setIdx);
  (* always_ready *) method CohPerm  permOf(Bit#(2) setIdx, Bit#(2) sharerId);
  (* always_ready *) method Bool     swmrOk;
endinterface

(* synthesize *)
module mkCohdirFormalTop(CohdirFormalIfc);
  CohDirIfc#(4, 4) dir <- mkCohDir;

  method ActionValue#(DirStepOut#(4)) access(Bit#(2) setIdx, Bit#(2) op, Bit#(2) sharerId) =
    dir.access(setIdx, unpack(op), sharerId);
  method DirState stateOf(Bit#(2) setIdx) = dir.stateOf(setIdx);
  method Bit#(4)  sharersOf(Bit#(2) setIdx) = dir.sharersOf(setIdx);
  method CohPerm  permOf(Bit#(2) setIdx, Bit#(2) sharerId) = dir.permOf(setIdx, sharerId);
  method Bool     swmrOk = dir.swmrOk;
endmodule

endpackage
