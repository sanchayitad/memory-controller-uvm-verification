`timescale 1ns/1ps
module tb_top;
  import uvm_pkg::*;
  import mem_pkg::*;

  logic clk = 0;
  always #5 clk = ~clk;

  mem_if #(ADDR_W, DATA_W) vif(clk);

  mem_ctrl #(
    .ADDR_W(ADDR_W),
    .DATA_W(DATA_W),
    .DEPTH(DEPTH)
  ) dut (
    .clk              (clk),
    .rst_n            (vif.rst_n),
    .req_valid        (vif.req_valid),
    .req_write        (vif.req_write),
    .req_addr         (vif.req_addr),
    .req_wdata        (vif.req_wdata),
    .req_error_inject (vif.req_error_inject),
    .req_ready        (vif.req_ready),
    .rsp_valid        (vif.rsp_valid),
    .rsp_rdata        (vif.rsp_rdata),
    .rsp_err          (vif.rsp_err)
  );

  mem_ctrl_sva #(.DATA_W(DATA_W)) sva (
    .clk              (clk),
    .rst_n            (vif.rst_n),
    .req_valid        (vif.req_valid),
    .req_ready        (vif.req_ready),
    .req_error_inject (vif.req_error_inject),
    .rsp_valid        (vif.rsp_valid),
    .rsp_rdata        (vif.rsp_rdata),
    .rsp_err          (vif.rsp_err)
  );

  initial begin
    vif.rst_n            = 1'b0;
    vif.req_valid        = 1'b0;
    vif.req_write        = 1'b0;
    vif.req_addr         = '0;
    vif.req_wdata        = '0;
    vif.req_error_inject = 1'b0;
    uvm_config_db#(virtual mem_if #(ADDR_W, DATA_W))::set(null, "*", "vif", vif);
    run_test();
  end
endmodule
