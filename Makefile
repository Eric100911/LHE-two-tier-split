# Makefile for the LHE Event Splitting Workflow

# --- User Configuration ---
# Your EOS base directory for this project
EOS_BASE_DIR := /eos/user/c/chiw/JpsiJpsiUps/MC_samples/LHE/SPS-Y/filter_PtMin6p0/

# The name of your large, original LHE file on EOS
SOURCE_LHE_NAME := nonBatch_SPS_Y_HO_PtMin6p0_YAbsMax3p0_167_27725701Evts.lhe

# Parameters for the split
# Step 1: Number of intermediate files to create from the large source file.
NUM_INTERMEDIATE_CHUNKS := 100

# Step 2: Number of final files to create from EACH intermediate chunk.
NUM_FINAL_SPLITS_PER_CHUNK := 100

# Total files = NUM_INTERMEDIATE_CHUNKS * NUM_FINAL_SPLITS_PER_CHUNK
# (e.g., 100 * 100 = 10000)

# --- Derived Variables ---
# Local paths
BUILD_DIR := build
EXECUTABLE := $(BUILD_DIR)/event_splitter
LOG_DIR := logs

# EOS paths
SOURCE_LHE_PATH := $(EOS_BASE_DIR)/$(SOURCE_LHE_NAME)
INTERMEDIATE_DIR := $(EOS_BASE_DIR)/intermediate_chunks
FINAL_DIR := $(EOS_BASE_DIR)/final_events

# Compiler
CXX := g++
CXXFLAGS := -std=c++11 -O3 -Wall -g

# --- Targets ---
.PHONY: all compile run_step1 submit_step2 clean setup

# Default target
all: compile run_step1
	@echo "------------------------------------------------------------------"
	@echo "Compilation and Step 1 (initial split) are complete."
	@echo "Intermediate chunks are in: $(INTERMEDIATE_DIR)"
	@echo "Next, run 'make submit_step2' to parallelize the second split."
	@echo "------------------------------------------------------------------"

# Setup required directories
setup:
	@echo "--> Setting up EOS and local directories..."
	mkdir -p $(BUILD_DIR) $(LOG_DIR)
	mkdir -p $(INTERMEDIATE_DIR) $(FINAL_DIR)
	@echo "--> Done."

# Compile the C++ splitter
compile: setup $(EXECUTABLE)

$(EXECUTABLE): event_splitter.cpp
	@echo "--> Compiling event_splitter.cpp..."
	$(CXX) $(CXXFLAGS) -o $@ $<
	@echo "--> Done."

# Step 1: Split the large source file into intermediate chunks locally
# This assumes you are running 'make' on a machine with EOS mounted (like lxplus).
run_step1: compile
	@echo "--> Starting Step 1: Splitting $(SOURCE_LHE_PATH) into $(NUM_INTERMEDIATE_CHUNKS) chunks..."
	$(EXECUTABLE) \
		--input "$(SOURCE_LHE_PATH)" \
		--output-dir "$(INTERMEDIATE_DIR)" \
		--num-files "$(NUM_INTERMEDIATE_CHUNKS)" \
		--file-prefix "chunk_" \
		--file-offset 0
	@echo "--> Step 1 complete."

# Step 2: Submit the parallel jobs to HTCondor
submit_step2:
	@echo "--> Submitting $(NUM_INTERMEDIATE_CHUNKS) jobs to HTCondor for Step 2..."
	@chmod +x run_split_job.sh
	condor_submit splitter.sub
	@echo "--> Jobs submitted. Monitor with 'condor_q'."

# Clean up all generated files
clean:
	@echo "--> Cleaning up project..."
	rm -rf $(BUILD_DIR) $(LOG_DIR)
	@read -p "This will remove all generated files on EOS. Are you sure? (y/N) " choice; \
	if [ "$$choice" = "y" ] || [ "$$choice" = "Y" ]; then \
		echo "--> Removing EOS directories: $(INTERMEDIATE_DIR) and $(FINAL_DIR)"; \
		rm -r $(INTERMEDIATE_DIR); \
		rm -r $(FINAL_DIR); \
	else \
		echo "--> EOS cleanup skipped."; \
	fi
	@echo "--> Done."