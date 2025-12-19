#!/bin/bash

# --- HTCondor Wrapper for Event Splitting ---
# This script handles file staging for a single parallel splitting job.

# Exit on any error
set -e

# --- Configuration ---
# Arguments passed from the HTCondor submit file
PROCESS_ID=$1
EOS_BASE_DIR=$2
NUM_FINAL_SPLITS_PER_CHUNK=$3

# --- Setup Environment ---
echo "--- Job starting on $(hostname) at $(date) ---"
echo "Process ID: ${PROCESS_ID}"
echo "EOS Base Directory: ${EOS_BASE_DIR}"

# The local directory on the worker node
SCRATCH_DIR=$(pwd)
echo "Working in scratch directory: ${SCRATCH_DIR}"

# Define file and directory names
CHUNK_NUM=$(printf "%05d" ${PROCESS_ID})
INPUT_CHUNK_NAME="chunk_${CHUNK_NUM}.lhe"
INPUT_CHUNK_EOS_PATH="${EOS_BASE_DIR}/intermediate_chunks/${INPUT_CHUNK_NAME}"

LOCAL_INPUT_PATH="${SCRATCH_DIR}/${INPUT_CHUNK_NAME}"
LOCAL_OUTPUT_DIR="${SCRATCH_DIR}/output/"


FINAL_OUTPUT_EOS_DIR="${EOS_BASE_DIR}/final_events"

# Create necessary local directories
mkdir -p "${LOCAL_OUTPUT_DIR}" "${LOCAL_OUTPUT_DIR}/$(printf "%05d" ${PROCESS_ID})/" "${FINAL_OUTPUT_EOS_DIR}"

# --- 1. Stage-in: Copy input chunk from EOS ---
echo "Staging in: Copying ${INPUT_CHUNK_EOS_PATH} to local disk..."
cp "${INPUT_CHUNK_EOS_PATH}" "${LOCAL_INPUT_PATH}"
echo "Stage-in complete."

# --- 2. Execute the splitter ---
# The splitter executable should be transferred by HTCondor
echo "Running the event splitter..."
FILE_OFFSET=$((PROCESS_ID * NUM_FINAL_SPLITS_PER_CHUNK))

./event_splitter \
    --input "${LOCAL_INPUT_PATH}" \
    --output-dir "${LOCAL_OUTPUT_DIR}" \
    --num-files "${NUM_FINAL_SPLITS_PER_CHUNK}" \
    --file-prefix "event_file_" \
    --file-offset "${FILE_OFFSET}" \
    --subdirs

echo "Splitter finished."

# --- 3. Stage-out: Copy results back to EOS ---
# We need to create the corresponding subdirectory structure on EOS
echo "Staging out: Copying results to ${FINAL_OUTPUT_EOS_DIR}..."
# Use rsync for efficient transfer of directory contents
# The source path must end with a '/'
rsync -avz --relative "${LOCAL_OUTPUT_DIR}/./" "${FINAL_OUTPUT_EOS_DIR}/"
echo "Stage-out complete."

# --- 4. Cleanup (optional but good practice) ---
echo "Cleaning up local scratch directory..."
rm -rf "${LOCAL_INPUT_PATH}" "${LOCAL_OUTPUT_DIR}"
echo "--- Job finished at $(date) ---"
