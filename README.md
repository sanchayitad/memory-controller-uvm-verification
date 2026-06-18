# SystemVerilog/UVM Memory Controller Verification Environment

A portfolio-grade UVM environment that verifies a simplified synchronous single-port memory controller. It demonstrates transaction-level stimulus, reusable UVM architecture, reference-model checking, functional coverage, assertion-based verification, constrained-random testing, and Python-driven regression reporting.

> **Scope:** This is intentionally a small controller so that every line is explainable in an interview. The verification methodology—not design complexity—is the centerpiece.

## Design-under-test protocol

| Signal group | Meaning |
|---|---|
| `req_valid && req_ready` | A read/write request is accepted. |
| `req_write` | `1` = write, `0` = read. |
| `req_addr`, `req_wdata` | Address and write payload. |
| `req_error_inject` | Forces an error response and must not change memory. |
| `rsp_valid` | Response returns exactly one clock after acceptance. |
| `rsp_rdata`, `rsp_err` | Read data or response error. |

The DUT supports one outstanding transaction. It intentionally does **not** accept a new request while presenting a response.

## Verification architecture

```text
sequence -> sequencer -> driver -> interface -> DUT
                                      |
monitor ------------------------------+--> scoreboard (reference memory)
     |
     +------------------------------------> functional coverage

SVA module observes interface protocol behavior in parallel.
```

### Components

- **Transaction (`mem_txn`)**: request and response fields.
- **Sequencer/driver**: converts sequence items into pin-level requests.
- **Monitor**: passively reconstructs accepted requests and responses.
- **Scoreboard**: contains a reference memory model and response queue.
- **Coverage subscriber**: write/read, address-region, error-injection coverage and operation × error cross coverage.
- **Assertions**: response ordering, no spurious response, one-cycle response, reset output behavior.
- **Tests**: smoke, constrained-random, error injection, and reset recovery.
- **Python regression**: runs each test and writes CSV/Markdown summaries.

## Repository layout

```text
rtl/            RTL memory controller
assertions/     SVA protocol checks
tb/             Interface, UVM package, and top module
scripts/        File list and Python regression automation
logs/           Generated logs and summaries (not committed)
docs/           Screenshots, coverage reports, and design notes you add
```

## Simulator prerequisites

A full UVM simulator is required. The provided scripts target **Siemens Questa/ModelSim** and its `vlog` / `vsim` commands.

1. Install/open the Questa or ModelSim environment that includes SystemVerilog and UVM support.
2. Set `UVM_HOME` to the directory containing `src/uvm_pkg.sv`.
3. Confirm that `vlog` and `vsim` work from your terminal.

The official Accellera UVM reference implementation is an IEEE 1800.2-compatible SystemVerilog class library. Do not copy the entire UVM library into this repository; reference it via `UVM_HOME` instead.

## Run one test

### Windows PowerShell

```powershell
$env:UVM_HOME = "C:\path\to\uvm-1.2"
make run TEST=mem_smoke_test
```

### Windows Command Prompt / Questa prompt

```bat
set UVM_HOME=C:\path\to\uvm-1.2
vlog -sv -f scripts/filelist.f
vsim -c tb_top +UVM_TESTNAME=mem_smoke_test -do "run -all; quit -f"
```

## Run the full regression

```bat
python scripts/run_regression.py
```

Expected tests:

- `mem_smoke_test`
- `mem_random_test`
- `mem_error_test`
- `mem_reset_test`

The script creates `logs/regression_summary.csv` and `logs/regression_summary.md`.

## Portfolio evidence to add before publishing

1. A waveform screenshot showing a write followed by a read response.
2. One UVM report summary with zero errors for a passing test.
3. A functional coverage screenshot or text export.
4. A committed `docs/debug_note.md` describing one deliberately introduced bug, the failing assertion/scoreboard message, and the fix.
5. A screenshot of `logs/regression_summary.md` after all tests pass.

## Suggested extension milestones

1. Add a response-ready handshake and permit back-to-back requests.
2. Add transaction IDs and verify ordering with multiple outstanding requests.
3. Add read latency randomization and update SVA/scoreboard accordingly.
4. Add memory boundary, same-address collision, and high-volume random tests.
5. Add a GitHub Actions workflow only if you have a legal simulator license available to the runner.

## Resume wording after evidence exists

**SystemVerilog/UVM Memory Controller Verification Environment | Personal Project**
- Built a reusable UVM testbench for a synchronous memory controller with sequencer, driver, monitor, reference-model scoreboard, and functional coverage.
- Verified read/write, reset, and error-injection behavior using directed and constrained-random tests; debugged failures through waveform inspection and transaction-level checking.
- Added SystemVerilog assertions for request/response ordering, one-cycle response timing, and reset behavior; automated regressions and generated pass/fail summaries with Python.
