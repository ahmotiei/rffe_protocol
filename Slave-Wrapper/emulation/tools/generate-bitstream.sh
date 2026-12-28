#!/bin/bash
set -eu

CURRENT_FILE_DIR=$(realpath $(dirname "${BASH_SOURCE[0]}"))
source $CURRENT_FILE_DIR/.env
source $VIVADO_DIR/settings64.sh

DIR_BASE=$(realpath $CURRENT_FILE_DIR/..)

export VIVADO_PROJECT_NAME="tester_base"
VIVADO_PROJECT_WORKSPACE="$DIR_BASE/$BOARD_TYPE/workspace"
export VIVADO_PROJECT_DIR="$VIVADO_PROJECT_WORKSPACE/$VIVADO_PROJECT_NAME"

export ASIC_VERILOG_DIR=$(realpath $DIR_BASE/../verilog/design)
export MODEL_VERILOG_DIR=$(realpath $DIR_BASE/../models)
export VERILOG_DIR=$(realpath $DIR_BASE/verilog/design)
export TESTBENCH_DIR=$(realpath $DIR_BASE/verilog/tbench)
export SCRIPTS_DIR=$(realpath $DIR_BASE/$BOARD_TYPE/scripts)
export IP_DIR=$(realpath $DIR_BASE/$BOARD_TYPE/ip_repo)

rm -rf $VIVADO_PROJECT_DIR
mkdir -p $VIVADO_PROJECT_WORKSPACE
cd $VIVADO_PROJECT_WORKSPACE

SCRIPT_PATH="$SCRIPTS_DIR/tester_base_test.tcl"
vivado -source $SCRIPT_PATH -mode batch
