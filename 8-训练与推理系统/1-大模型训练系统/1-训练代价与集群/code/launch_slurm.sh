#!/usr/bin/env bash
#SBATCH --nodes=8
#SBATCH --ntasks-per-node=1
#SBATCH --gpus-per-node=8

MASTER_ADDR=$(scontrol show hostnames "$SLURM_JOB_NODELIST" | head -n 1)
export MASTER_ADDR MASTER_PORT=29500 CUDA_DEVICE_MAX_CONNECTIONS=1

srun --ntasks-per-node=1 --container-mount=/scratch:/scratch \
     --container-image="nvcr.io/nvidia/pytorch:25.11-py3" \
  torchrun --nproc_per_node=8 --nnodes=8 --rdzv_backend=c10d \
           --rdzv_id="$SLURM_JOB_ID" --rdzv_endpoint="$MASTER_ADDR:$MASTER_PORT" \
           train.py --tp-size 8 --pp-size 4 --dp-size 2
