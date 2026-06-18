# Requires Questa/ModelSim in PATH and UVM_HOME set to the UVM source directory.
TEST ?= mem_smoke_test

compile:
	@if not exist work vlib work
	vlog -sv -f scripts/filelist.f

run: compile
	vsim -c tb_top +UVM_TESTNAME=$(TEST) -do "run -all; quit -f"

regress:
	python scripts/run_regression.py

clean:
	rm -rf work transcript vsim.wlf logs/*.log logs/*.csv logs/*.md
