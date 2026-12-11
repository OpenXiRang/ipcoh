package CohDirTb;

import CohdirCfg::*;
import CohIf::*;
import CohFsm::*;
import CohDir::*;

(* synthesize *)
module mkCohDirTb(Empty);
  CohDirIfc#(SETS, SHARERS) dir <- mkCohDir;

  Reg#(Bit#(8)) ph  <- mkReg(0);
  Reg#(Bool)    bad <- mkReg(False);

  rule step;
    Bool err = !dir.swmrOk;
    case (ph)
      0: action
           let o <- dir.access(0, OpAcqShared, 0);
           if (o.probeMask != 0 || o.grantMod) err = True;
           ph <= 1;
         endaction
      1: action
           if (dir.stateOf(0) != DirShared || dir.permOf(0, 0) != PermBranch) err = True;
           let o <- dir.access(0, OpAcqShared, 1);
           if (o.probeMask != 0 || o.nextSharers != 'b0011) err = True;
           ph <= 2;
         endaction
      2: action
           let o <- dir.access(0, OpAcqExcl, 2);
           // Exclusive acquire by sharer 2 must probe both sharers 0 and 1
           if (!o.grantMod || o.probeMask != 'b0011 || o.nextSharers != 'b0100) err = True;
           ph <= 3;
         endaction
      3: action
           if (dir.stateOf(0) != DirModified || dir.permOf(0, 2) != PermTip || dir.permOf(0, 0) != PermNone) err = True;
           let o <- dir.access(0, OpAcqShared, 3);
           // Shared acquire downgrades Modified owner 2 via probeMask
           if (o.grantMod || o.probeMask != 'b0100 || o.nextSharers != 'b1100) err = True;
           ph <= 4;
         endaction
      4: action
           let o <- dir.access(0, OpRelease, 2);
           if (o.nextState != DirShared || o.nextSharers != 'b1000) err = True;
           ph <= 5;
         endaction
      5: action
           let o <- dir.access(0, OpRelease, 3);
           if (o.nextState != DirInvalid || o.nextSharers != 0) err = True;
           ph <= 6;
         endaction
      default: action
                 if (dir.stateOf(0) != DirInvalid || !dir.swmrOk || bad) begin
                   $display("FAILED CohDirTb");
                   $finish(1);
                 end else begin
                   $display("PASS CohDirTb: MSI directory transitions, probe masks, and SWMR verified");
                   $finish(0);
                 end
               endaction
    endcase
    if (err) bad <= True;
  endrule
endmodule

endpackage
