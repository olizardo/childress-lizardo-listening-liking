#!/bin/bash
#SBATCH --job-name=imp_fit
#SBATCH --account=pi_olizardo
#SBATCH --qos=campus24
#SBATCH --cpus-per-task=16
#SBATCH --mem=48G
#SBATCH --time=12:00:00
#SBATCH --output=imp_fit_%j.log
#
# Refit one of the four paper models on the single-draw imputation input
# (dta/analysis_model_input_imputed.dta, N = 1,645 respondents, 32,431 dyads;
# race recode plus one-draw imputation of income and parental education).
#
# Usage: sbatch --job-name=<label> Scripts/main/submit_fit_imputed.sh <m1|m4|m11|m19>
#
# The fit scripts take the input path from PA_INPUT and the output names from
# PA_OUT_STEM, so the complete-case artifacts in rds/ and cache/ are untouched.
set -euo pipefail

MODEL=${1:?usage: submit_fit_imputed.sh <m1|m4|m11|m19>}

module load intel/2026.2.0 R/4.6.1
export R_LIBS_USER=$HOME/R/x86_64-pc-linux-gnu-library/4.5
export PA_INPUT=dta/analysis_model_input_imputed.dta
export PA_CACHE_SUFFIX=_imp

case "$MODEL" in
  m1)  SCRIPT=Scripts/main/fit_m1_baseline.R;                      STEM=m1_corrected_v2_imp ;;
  m4)  SCRIPT=Scripts/main/fit_m4_slopes_like_both.R;              STEM=m4_corrected_imp ;;
  m11) SCRIPT=Scripts/main/fit_m11_education_arts_liking_slopes.R; STEM=m11_educarts_liking_imp ;;
  m19) SCRIPT=Scripts/main/fit_m19_poparts_eduprestige.R;          STEM=m19_poparts_eduprestige_imp ;;
  *) echo "unknown model: $MODEL" >&2; exit 1 ;;
esac

export PA_OUT_STEM=$STEM
echo "Model $MODEL | input $PA_INPUT | output stem $STEM"
Rscript "$SCRIPT"
