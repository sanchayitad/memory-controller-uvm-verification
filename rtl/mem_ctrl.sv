// Simplified synchronous single-port memory controller.
// A request is accepted when req_valid && req_ready.
// Every accepted request produces exactly one response on the next cycle.
module mem_ctrl #(
  parameter int ADDR_W = 8,
  parameter int DATA_W = 32,
  parameter int DEPTH  = (1 << ADDR_W)
) (
  input  logic              clk,
  input  logic              rst_n,
  input  logic              req_valid,
  input  logic              req_write,
  input  logic [ADDR_W-1:0] req_addr,
  input  logic [DATA_W-1:0] req_wdata,
  input  logic              req_error_inject,
  output logic              req_ready,
  output logic              rsp_valid,
  output logic [DATA_W-1:0] rsp_rdata,
  output logic              rsp_err
);

  logic [DATA_W-1:0] mem [0:DEPTH-1];
  integer i;

  // No back-to-back requests are allowed because this small controller has
  // one response slot and no response-ready handshake.
  assign req_ready = rst_n && !rsp_valid;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      rsp_valid <= 1'b0;
      rsp_rdata <= '0;
      rsp_err   <= 1'b0;
      for (i = 0; i < DEPTH; i++) begin
        mem[i] <= '0;
      end
    end else begin
      // Default: a response lasts one cycle.
      rsp_valid <= 1'b0;
      rsp_err   <= 1'b0;
      rsp_rdata <= '0;

      if (req_valid && req_ready) begin
        rsp_valid <= 1'b1;
        rsp_err   <= req_error_inject;

        // Injected errors report an error and leave memory unchanged.
        if (!req_error_inject) begin
          if (req_write) begin
            mem[req_addr] <= req_wdata;
          end else begin
            rsp_rdata <= mem[req_addr];
          end
        end
      end
    end
  end
endmodule
