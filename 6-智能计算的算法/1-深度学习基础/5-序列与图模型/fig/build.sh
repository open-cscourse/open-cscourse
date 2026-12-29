#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
R=$(git rev-parse --show-toplevel)
for f in rnn_bptt lstm_cell seq2seq_attn graph_csr_mpnn gcn_oversmoothing gnn_sampling_cache recsys_twotower; do
  typst compile --root "$R" --font-path "$R/.fonts" "$f.typ" "$f.svg"
done
