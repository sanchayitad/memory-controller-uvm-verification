# SystemVerilog/UVM Memory Controller Verification Environment

A SystemVerilog/UVM verification environment for a simplified synchronous single-port memory controller. The project demonstrates reusable UVM components, constrained-random stimulus, reference-model checking, assertion-based verification, functional coverage, and Python-based regression automation.

## Design Under Test Protocol

| Signal                   | Description                                                               |
| ------------------------ | ------------------------------------------------------------------------- |
| `req_valid && req_ready` | A memory request is accepted.                                             |
| `req_write`              | `1` indicates a write operation; `0` indicates a read operation.          |
| `req_addr`               | Address associated with the memory request.                               |
| `req_wdata`              | Write data for write operations.                                          |
| `req_error_inject`       | Forces an error response and prevents memory contents from being updated. |
| `rsp_valid`              | Indicates a valid response from the controller.                           |
| `rsp_rdata`              | Read data returned for a read request.                                    |
| `rsp_err`                | Indicates that the response contains an error.                            |

The controller supports one outstanding transaction at a time. A request is accepted when both `req_valid` and `req_ready` are asserted. The controller returns a response one clock cycle after request acceptance.

## Verification Architecture

```text
Sequence
   ↓
Sequencer
   ↓
Driver
   ↓
Memory Interface
   ↓
DUT
   ↓
Monitor
   ├── Scoreboard / Reference Model
   └── Functional Coverage

SystemVerilog Assertions monitor interface protocol behavior in parallel.
```

## UVM Components

* **Transaction (`mem_txn`)**
  Defines request and response fields used by the verification environment.

* **Sequencer**
  Sends transaction objects from sequences to the driver.

* **Driver**
  Converts sequence transactions into pin-level requests to the DUT.

* **Monitor**
  Observes request acceptance and response activity on the DUT interface.

* **Scoreboard**
  Maintains a reference memory model and compares expected responses against observed DUT responses.

* **Functional Coverage Subscriber**
  Tracks read/write operations, address regions, error injection, and operation-to-error cross coverage.

* **Assertions**
  Checks request-response ordering, response timing, reset behavior, and invalid response conditions.

* **Tests**
  Includes smoke, constrained-random, reset recovery, and error-injection scenarios.

* **Python Regression Script**
  Runs the regression suite and generates CSV and Markdown pass/fail summaries.

## Repository Layout

```text
rtl/            RTL implementation of the simplified memory controller
assertions/     SystemVerilog Assertions for protocol checks
tb/             Interface, UVM package, sequences, tests, and top module
scripts/        Simulator file list and Python regression automation
logs/           Generated simulator logs and regression summaries
docs/           Design notes and optional simulation artifacts
README.md       Project overview and execution instructions
Makefile        Make targets for running tests
```

## Verification Features

This project verifies:

* Basic read and write functionality
* Correct memory data retention after write operations
* Read response timing
* Reset recovery behavior
* Error-injection behavior
* Prevention of memory updates during injected write errors
* Request and response ordering
* No spurious response generation
* One-cycle response latency
* Constrained-random read/write traffic
* Functional coverage for transaction types and error conditions

## Available Tests

| Test Name         | Description                                                                                      |
| ----------------- | ------------------------------------------------------------------------------------------------ |
| `mem_smoke_test`  | Runs directed write and read transactions to verify basic functionality.                         |
| `mem_random_test` | Runs constrained-random read/write traffic with randomized addresses, data, and error injection. |
| `mem_error_test`  | Verifies error responses and confirms injected write errors do not update memory.                |
| `mem_reset_test`  | Verifies reset behavior and confirms normal operation resumes after reset release.               |

## Simulator Prerequisites

A SystemVerilog simulator with UVM support is required.

The provided scripts target Siemens Questa or ModelSim and use the following commands:

```text
vlog
vsim
```

Set the `UVM_HOME` environment variable to the UVM installation folder containing:

```text
src/uvm_pkg.sv
src/uvm_macros.svh
```

Example UVM installation path:

```text
C:\tools\uvm-1.2
```

## Run a Single Test

### Windows PowerShell

```powershell
$env:UVM_HOME = "C:\path\to\uvm-1.2"
make run TEST=mem_smoke_test
```

### Windows Command Prompt or Questa Prompt

```bat
set UVM_HOME=C:\path\to\uvm-1.2
vlog -sv -f scripts/filelist.f
vsim -c tb_top +UVM_TESTNAME=mem_smoke_test -do "run -all; quit -f"
```

## Run the Full Regression

Run the Python regression script:

```powershell
python scripts/run_regression.py
```

The regression runs:

```text
mem_smoke_test
mem_random_test
mem_error_test
mem_reset_test
```

After execution, the script generates:

```text
logs/regression_summary.csv
logs/regression_summary.md
```

## Assertions

The verification environment includes SystemVerilog Assertions for:

* Request-response ordering
* One-cycle response timing
* Prevention of spurious responses
* Reset output behavior
* Protocol correctness during normal operation

## Functional Coverage

The functional coverage model tracks:

* Read versus write operations
* Address regions
* Error-injection transactions
* Read/write and error-condition cross coverage

## Future Improvements

Possible enhancements include:

* Response-ready handshake support
* Back-to-back request support
* Multiple outstanding transactions
* Transaction IDs
* Randomized read latency
* Memory-boundary testing
* Same-address read/write collision testing
* Larger random regressions
* Coverage closure reporting
