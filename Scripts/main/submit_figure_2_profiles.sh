#!/bin/bash
#SBATCH --job-name=fig2_profiles
#SBATCH --account=pi_olizardo
#SBATCH --qos=campus24
#SBATCH --cpus-per-task=4
#SBATCH --mem=48G
#SBATCH --time=02:00:00
#SBATCH --output=fig2_profiles_job.log

# Genre profiles figure: loads the imputed M1 fit on the cluster (14 GB
# machine cannot hold a 445 MB brmsfit).
# draws. Loads one fit.

module load intel/2026.2.0 R/4.6.1
export R_LIBS_USER=$HOME/R/x86_64-pc-linux-gnu-library/4.5
export cmdstanr_no_ver_check=TRUE

Rscript Scripts/main/figure_2_profiles.R
