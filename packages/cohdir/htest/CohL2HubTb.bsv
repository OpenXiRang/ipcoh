package CohL2HubTb;
import CohIf::*;
import CohL2Hub::*;

(* synthesize *)
module mkCohL2HubTb(Empty);
  CohL2HubIfc#(4, 8) hub <- mkCohL2Hub(16);
  Reg#(Bit#(8)) ph <- mkReg(0);

  rule chk_swmr (!hub.swmrOk);
    $display("FAIL SWMR violation");
    $finish(1);
  endrule

  rule p0 (ph == 0);
    hub.seedLine(0, 64'd100);
    ph <= 1;
  endrule

  rule p1 (ph == 1);
    let _ <- hub.submitReq(0, 0, True, AmoLr, CmoNone, 0, 0, 4'd8, True);
    ph <= 2;
  endrule

  rule p2 (ph == 2);
    if (!hub.grantValid || hub.grantData != 64'd100) begin $display("FAIL ph2"); $finish(1); end
    hub.grantAck;
    ph <= 3;
  endrule

  rule p3 (ph == 3);
    let _ <- hub.submitReq(1, 0, True, AmoCas, CmoNone, 64'd200, 64'd150, 4'd12, True);
    ph <= 4;
  endrule

  rule p4 (ph == 4);
    if (!hub.probeValid || hub.probeMask != 4'b0001) begin $display("FAIL ph4"); $finish(1); end
    hub.probeAck(0, True, 64'd150);
    ph <= 5;
  endrule

  rule p5 (ph == 5);
    if (!hub.grantValid || hub.grantData != 64'd150 || hub.peekLine(0) != 64'd200) begin
      $display("FAIL ph5 g=%0d l=%0d", hub.grantData, hub.peekLine(0)); $finish(1);
    end
    hub.grantAck;
    ph <= 6;
  endrule

  rule p6 (ph == 6);
    let _ <- hub.submitReq(0, 0, True, AmoSc, CmoNone, 64'd999, 0, 4'd4, True);
    ph <= 7;
  endrule

  rule p7 (ph == 7);
    if (!hub.probeValid) begin $display("FAIL ph7"); $finish(1); end
    hub.probeAck(1, True, 64'd200);
    ph <= 8;
  endrule

  rule p8 (ph == 8);
    if (!hub.grantValid || hub.grantScOk || hub.peekLine(0) != 64'd200) begin
      $display("FAIL ph8 sc=%b l=%0d", hub.grantScOk, hub.peekLine(0)); $finish(1);
    end
    hub.grantAck;
    ph <= 9;
  endrule

  rule p9 (ph == 9);
    hub.injectEccFlip(0, 72'd1);
    ph <= 10;
  endrule

  rule p10 (ph == 10);
    let _ <- hub.submitReq(2, 0, False, AmoNone, CmoIcacheInval, 0, 0, 4'd1, False);
    ph <= 11;
  endrule

  rule p11 (ph == 11);
    if (!hub.icacheInvalPulse || !hub.probeValid) begin $display("FAIL ph11"); $finish(1); end
    hub.probeAck(0, False, 0);
    ph <= 12;
  endrule

  rule p12 (ph == 12);
    if (!hub.grantValid || hub.grantData != 64'd200 || hub.eccCorrectedCount == 0 || hub.eccUncorrectable) begin
      $display("FAIL ph12 d=%0d ce=%0d ue=%b", hub.grantData, hub.eccCorrectedCount, hub.eccUncorrectable); $finish(1);
    end
    hub.grantAck;
    ph <= 13;
  endrule

  rule done (ph == 13);
    $display("PASS CohL2HubTb: 4-master MESI, dirty ProbeAckData, Zacas AMOCAS, LR/SC inval, Ziccid, SECDED ECC");
    $finish(0);
  endrule
endmodule
endpackage
