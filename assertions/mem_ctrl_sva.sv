module mem_ctrl_sva #(
  parameter int DATA_W = 32
) (
  input logic              clk,
  input logic              rst_n,
  input logic              req_valid,
  input logic              req_ready,
  input logic              req_error_inject,
  input logic              rsp_valid,
  input logic [DATA_W-1:0] rsp_rdata,
  input logic              rsp_err
);

  // Every accepted request gets a response one clock later, with the correct
  // error flag. The scoreboard checks data correctness.
  property p_request_gets_one_response;
    @(posedge clk) disable iff (!rst_n)
      (req_valid && req_ready) |=> (rsp_valid && (rsp_err == $past(req_error_inject)));
  endproperty
  a_request_gets_one_response: assert property (p_request_gets_one_response)
    else $error("Accepted request did not receive correct one-cycle response");

  // Response cannot appear unless there was an accepted request last cycle.
  property p_no_spurious_response;
    @(posedge clk) disable iff (!rst_n)
      rsp_valid |-> $past(req_valid && req_ready);
  endproperty
  a_no_spurious_response: assert property (p_no_spurious_response)
    else $error("Spurious response detected");

  // This implementation permits only a one-cycle response.
  property p_response_one_cycle;
    @(posedge clk) disable iff (!rst_n)
      rsp_valid |=> !rsp_valid;
  endproperty
  a_response_one_cycle: assert property (p_response_one_cycle)
    else $error("Response stayed asserted for more than one cycle");

  // While reset is asserted, no request can be accepted and no response is valid.
  property p_reset_outputs;
    @(posedge clk) !rst_n |-> (!req_ready && !rsp_valid && !rsp_err && (rsp_rdata == '0));
  endproperty
  a_reset_outputs: assert property (p_reset_outputs)
    else $error("Reset output behavior violated");
endmodule
