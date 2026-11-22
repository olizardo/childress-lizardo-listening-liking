#!/bin/bash
#SBATCH --job-name=m19_mode
#SBATCH --account=pi_olizardo
#SBATCH --qos=campus24
#SBATCH --cpus-per-task=16
#SBATCH --mem=48G
#SBATCH --time=12:00:00
#SBATCH --output=m19_mode_%j.log
#
# Model 19 augmented with the recall-mode interaction tiers
# (Free Recall vs. assisted recall: iTunes/Spotify/Winamp pooled).
# Balance pre-check: Scripts/main/check_recall_mode_balance.R ->
# cache/balance_recall_mode.csv (child_arts -0.40 SMD, age 0.68).
#
# Defaults to the imputed paper input; outputs a dedicated stem, so the
# paper fits in rds/ are untouched.
set -euo pipefail

module load intel/2026.2.0 R/4.6.1
export R_LIBS_USER=$HOME/R/x86_64-pc-linux-gnu-library/4.5
export PA_INPUT=dta/analysis_model_input_imputed.dta
export PA_OUT_STEM=m19_mode_interaction

echo "Model 19 + mode interactions | input $PA_INPUT | stem $PA_OUT_STEM"
Rscript Scripts/main/fit_m19_mode_interaction.R
