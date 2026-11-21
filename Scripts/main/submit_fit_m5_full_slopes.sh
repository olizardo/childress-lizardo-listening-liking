#!/bin/bash
#SBATCH --job-name=m5_full_slopes
#SBATCH --account=pi_olizardo
#SBATCH --qos=campus24
#SBATCH --cpus-per-task=16
#SBATCH --mem=8G
#SBATCH --time=23:50:00
#SBATCH --output=m5_full_slopes_job.log

# Model-based genre popularity from the random-intercepts baseline: one minus the
# fitted Neither probability per genre, averaged over that genre's rows, 1,000
# draws. Loads one fit.

module load intel/2026.2.0 R/4.6.1
export R_LIBS_USER=$HOME/R/x86_64-pc-linux-gnu-library/4.5
export cmdstanr_no_ver_check=TRUE

Rscript Scripts/main/fit_m5_full_slopes.R
