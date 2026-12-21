#!/bin/ksh
#*****************************************************************************************
# Purposes: 1. Set up required environment parameters 
#           2. Run jevs_prep_global_ens_gefs_atmos job
#
# Notes: this job will:
#           1. Retrive/regrid analysis/observational data (1 degree and 1.5 degree for
#              WMO). 
#           2. Retrive required fields from large operational global ensemble forecast 
#              member files (grib2 GEFS, CMCE, and grib1 ECME) to form smaller member
#              files.
#           3. Regrid the smaller files to required grid (1x1 degree) for GEFS and CMCE,
#              but retrived grib1 ECME files are still kept in original grid since wgrib
#              has limited regrid capability for grib1 files. The regrid will be done
#              by METplus.
#           4. For CMCE grib2 files, reverse North-South direction (by wgrib2). 
#           5. Store the well-formed analysis/observation files and smaller ensemble
#              member files in the evs prep sub-directory prep/global_ens/atmos.YYYYMMDD. 
# 
# Updated: 12/17/2026 by Mallory Row (mallory.row@noaa.gov)
#          04/16/2025 by L. Gwen Chen (lichuan.chen@noaa.gov)
#          11/15/2023 by Binbin Zhou, Lynker@EMC/NCEP
#
#*****************************************************************************************

set -x

export WORK=$DATA

cd $WORK

#***********************************************************************
# Following parameters are for setting which get_data sub-tasks 
#           should be run
# Notes: 1. The big global_ens_gefs_atmos_prep job can be splitted to 
#           smaller jobs by re-setting these get_data parameters.
#           Current setting is for running one big prep job.
#        2. Specific get_data task(s) can be tested by setting all other
#           get_data parameters to "no".
#***********************************************************************
export get_anl=${get_anl:-'yes'}
export get_prepbufr=${get_prepbufr:-'yes'}
export get_ccpa=${get_ccpa:-'yes'}
export get_nohrsc24h=${get_nohrsc24h:-'yes'}
export get_ghrsst=${get_ghrsst:-'yes'}
export get_osi_saf=${get_osi_saf:-'yes'}
export get_gfs=${get_gfs:-'yes'}
export get_gefs=${get_gefs:-'yes'}
export get_gefs_apcp24h=${get_gefs_apcp24h:-'yes'}
export get_gefs_snow24h=${get_gefs_snow24h:-'yes'}
export get_gefs_icec24h=${get_gefs_icec24h:-'yes'}
export get_gefs_sst24h=${get_gefs_sst24h:-'yes'}
export get_cmce=${get_cmce:-'yes'}
export get_cmce_apcp06h=${get_cmce_apcp06h:-'yes'}
export get_cmce_apcp24h=${get_cmce_apcp24h:-'yes'}
export get_cmce_snow24h=${get_cmce_snow24h:-'yes'}
export get_ecme=${get_ecme:-'yes'}
export get_ecme_apcp24h=${get_ecme_apcp24h:-'yes'}
export get_ecme_snow24h=${get_ecme_snow24h:-'yes'}

export vday=$INITDATE

#************************************
# run_mpi=yes is for MPI parallel run
# otherwise run in sequence
#************************************
export run_mpi=${run_mpi:-'yes'}

export CLIMO=$FIXevs/climos/atmos
export MASKS=$FIXevs/mask

export GRID2GRID_CONF=$PARMevs/metplus_config/stats/${COMPONENT}/${RUN}_grid2grid
export GRID2OBS_CONF=$PARMevs/metplus_config/stats/${COMPONENT}/${RUN}_grid2obs
export ENS_LIST=$PARMevs/metplus_config/prep/${COMPONENT}/atmos_grid2grid
export CONF_PREP=$PARMevs/metplus_config/prep/${COMPONENT}/atmos_grid2grid

mkdir -p $WORK/completed
##############################################
# Work through observations
##############################################
if [ $get_anl = yes ] ; then
  # Check for restart: if this task has been completed in the previous run, then skip it
  if [ ! -e $COMOUTcompleted/get_anl_data.completed ] ; then
    $USHevs/${COMPONENT}/evs_get_gens_${RUN}_data.sh gfsanl
    export err=$?; err_chk
    $USHevs/${COMPONENT}/evs_get_gens_${RUN}_data.sh cmcanl
    export err=$?; err_chk
    $USHevs/${COMPONENT}/evs_get_gens_${RUN}_data.sh ecmanl
    export err=$?; err_chk

    # Indicate this task is completed for restart
    >$WORK/completed/get_anl_data.completed
    echo "get_anl_data task is completed" >> $WORK/completed/get_anl_data.completed
    if [ $SENDCOM = "YES" ] ; then
      cp -f $WORK/completed/get_anl_data.completed $COMOUTcompleted
    fi
  fi
fi

if [ $get_prepbufr = yes ] ; then
  # Check for restart: if this task has been completed in the previous run, then skip it
  if [ ! -e $COMOUTcompleted/get_prepbufr_data.completed ] ; then
    $USHevs/${COMPONENT}/evs_get_gens_${RUN}_data.sh prepbufr
    export err=$?; err_chk

    # Indicate this task is completed for restart
    >$WORK/completed/get_prepbufr_data.completed
    echo "get_prepbufr_data task is completed" >> $WORK/completed/get_prepbufr_data.completed
    if [ $SENDCOM = "YES" ] ; then
      cp -f $WORK/completed/get_prepbufr_data.completed $COMOUTcompleted
    fi
  fi
fi

if [ $get_ccpa = yes ] ; then
  # Check for restart: if this task has been completed in the previous run, then skip it
  if [ ! -e $COMOUTcompleted/get_ccpa_data.completed ] ; then
    $USHevs/${COMPONENT}/evs_get_gens_${RUN}_data.sh ccpa
    export err=$?; err_chk

    # Indicate this task is completed for restart
    >$WORK/completed/get_ccpa_data.completed
    echo "get_ccpa_data task is completed" >> $WORK/completed/get_ccpa_data.completed
    if [ $SENDCOM = "YES" ] ; then
      cp -f $WORK/completed/get_ccpa_data.completed $COMOUTcompleted
    fi
  fi
fi

if [ $get_nohrsc24h = yes ] ; then
  # Check for restart: if this task has been completed in the previous run, then skip it
  if [ ! -e $COMOUTcompleted/get_nohrsc24h_data.completed ] ; then
    $USHevs/${COMPONENT}/evs_get_gens_${RUN}_data.sh nohrsc24h
    export err=$?; err_chk

    # Indicate this task is completed for restart
    >$WORK/completed/get_nohrsc24h_data.completed
    echo "get_nohrsc24h_data task is completed" >> $WORK/completed/get_nohrsc24h_data.completed
    if [ $SENDCOM = "YES" ] ; then
      cp -f $WORK/completed/get_nohrsc24h_data.completed $COMOUTcompleted
    fi
  fi
fi

if [ $get_ghrsst = yes ] ; then
  # Check for restart: if this task has been completed in the previous run, then skip it
  if [ ! -e $COMOUTcompleted/get_ghrsst_data.completed ] ; then
    export vdaym1=$($NDATE -24 ${INITDATE}00 | cut -c1-8)
    mkdir -p $WORK/get_ghrsst
    if [ -s $DCOMINghrsst/$vdaym1/validation_data/marine/ghrsst/${vdaym1}_OSPO_L4_GHRSST.nc ] ; then
      python $USHevs/${COMPONENT}/global_ens_prep_ghrsst_obs.py
      export err=$?; err_chk
    else
      echo "WARNING: $DCOMINghrsst/$vdaym1/validation_data/marine/ghrsst/${vdaym1}_OSPO_L4_GHRSST.nc is not available"
      if [ $SENDMAIL = YES ]; then
        export subject="GHRSST OSPO Data Missing for EVS ${COMPONENT}"
        export MAILTO=${MAILTO:-'alicia.bentley@noaa.gov,lichuan.chen@noaa.gov'}
        echo "Warning: No GHRSST OSPO data was available for valid date ${vday}" > mailmsg
        echo Missing file is  $DCOMINghrsst/$vdaym1/validation_data/marine/ghrsst/${vdaym1}_OSPO_L4_GHRSST.nc >> mailmsg
        echo "Job ID: $jobid" >> mailmsg
        cat mailmsg | mail -s "$subject" $MAILTO
      fi 
    fi

    # Indicate this task is completed for restart
    >$WORK/completed/get_ghrsst_data.completed
    echo "get_ghrsst_data task is completed" >> $WORK/completed/get_ghrsst_data.completed
    if [ $SENDCOM = "YES" ] ; then
      cp -f $WORK/completed/get_ghrsst_data.completed $COMOUTcompleted
    fi
  fi
fi

if [ $get_osi_saf = yes ] ; then 
  # Check for restart: if this task has been completed in the previous run, then skip it
  if [ ! -e $COMOUTcompleted/get_osi_saf_data.completed ] ; then
    export OBSNAME="osi_saf"
    $USHevs/${COMPONENT}/evs_get_gens_${RUN}_data.sh osi_saf
    export err=$?; err_chk

    # Indicate this task is completed for restart
    >$WORK/completed/get_osi_saf_data.completed
    echo "get_osi_saf_data task is completed" >> $WORK/completed/get_osi_saf_data.completed
    if [ $SENDCOM = "YES" ] ; then
      cp -f $WORK/completed/get_osi_saf_data.completed $COMOUTcompleted
    fi
  fi
fi

##############################################
# Work through GFS forecasts
##############################################
if [ $get_gfs = yes ] ; then
  # Check for restart: if this task has been completed in the previous run, then skip it
  if [ ! -e $COMOUTcompleted/get_gfs_data.completed ] ; then
    $USHevs/${COMPONENT}/evs_get_gens_${RUN}_data.sh gfs
    export err=$?; err_chk

    # Indicate this task is completed for restart
    >$WORK/completed/get_gfs_data.completed
    echo "get_gfs_data task is completed" >> $WORK/completed/get_gfs_data.completed
    if [ $SENDCOM = "YES" ] ; then
      cp -f $WORK/completed/get_gfs_data.completed $COMOUTcompleted
    fi
  fi
fi


##############################################
# Work through ensemble forecasts
##############################################
#*************************************************************
# Build 6 poe scripts to collect their sub-tasks, respectively
#*************************************************************
>run_get_all_gens_atmos_poe.sh
>run_get_all_gens_derived_poe.sh
>run_get_all_gens_apcp24h_poe.sh
>run_get_all_gens_snow24h_poe.sh
>run_get_all_gens_icec24h_poe.sh
>run_get_all_gens_sst24h_poe.sh

#*******************************************
# Build sub-task scripts for GEFS atmosphere
#*******************************************
if [ $get_gefs = yes ] ; then
  for ihour in 00 06 12 18 ; do
    for i in {1..16}; do
      fhr_range="fhrrange${i}"
      fhr_end=$(( i * 24 ))
      if (( i == 1 )); then
        fhr_beg="00"
      else
        fhr_beg=$(( fhr_end - 18 ))
      fi
      >get_data_gefs_c${ihour}z_${fhr_range}.sh
      # Check for restart: if this task has been completed in the previous run, then skip it
      if [ ! -e $COMOUTcompleted/get_data_gefs_c${ihour}z_${fhr_range}.completed ] ; then
        echo "$USHevs/global_ens/evs_get_gens_atmos_data.sh gefs $ihour $fhr_beg $fhr_end" >> get_data_gefs_c${ihour}z_${fhr_range}.sh
        echo "export err=\$?; err_chk" >> get_data_gefs_c${ihour}z_${fhr_range}.sh
        # Indicate this task is completed for restart
        echo ">$WORK/completed/get_data_gefs_c${ihour}z_${fhr_range}.completed" >> get_data_gefs_c${ihour}z_${fhr_range}.sh
        echo "echo "get_data_gefs_c${ihour}z_${fhr_range} task is completed" >> $WORK/completed/get_data_gefs_c${ihour}z_${fhr_range}.completed" >> get_data_gefs_c${ihour}z_${fhr_range}.sh
        echo "if [ $SENDCOM = YES ] ; then" >> get_data_gefs_c${ihour}z_${fhr_range}.sh
        echo "  cp -f $WORK/completed/get_data_gefs_c${ihour}z_${fhr_range}.completed $COMOUTcompleted" >> get_data_gefs_c${ihour}z_${fhr_range}.sh
        echo "fi" >> get_data_gefs_c${ihour}z_${fhr_range}.sh
        chmod +x get_data_gefs_c${ihour}z_${fhr_range}.sh
        echo "${DATA}/get_data_gefs_c${ihour}z_${fhr_range}.sh" >> run_get_all_gens_atmos_poe.sh
      fi
    done
  done
fi

#*****************************************
# Build sub-task scripts for GEFS 24h APCP
#*****************************************
if [ $get_gefs_apcp24h = yes ] ; then
  for ihour in 00 12 ; do
    >get_data_gefs_apcp24h_c${ihour}z_fhrrange1.sh
    # Check for restart: if this task has been completed in the previous run, then skip it
    if [ ! -e $COMOUTcompleted/get_data_gefs_apcp24h_c${ihour}z_fhrrange1.completed ] ; then
        echo "$USHevs/global_ens/evs_get_gens_atmos_data.sh gefs_apcp24h $ihour 0 384" >> get_data_gefs_apcp24h_c${ihour}z_fhrrange1.sh
        echo "export err=\$?; err_chk" >> get_data_gefs_apcp24h_c${ihour}z_fhrrange1.sh
        # Indicate this task is completed for restart
        echo ">$WORK/completed/get_data_gefs_apcp24h_c${ihour}z_fhrrange1.completed" >> get_data_gefs_apcp24h_c${ihour}z_fhrrange1.sh
        echo "echo "get_data_gefs_apcp24h_c${ihour}z_fhrrange1 task is completed" >> $WORK/completed/get_data_gefs_apcp24h_c${ihour}z_fhrrange1.completed" >> get_data_gefs_apcp24h_c${ihour}z_fhrrange1.sh
        echo "if [ $SENDCOM = YES ] ; then" >> get_data_gefs_apcp24h_c${ihour}z_fhrrange1.sh
        echo "  cp -f $WORK/completed/get_data_gefs_apcp24h_c${ihour}z_fhrrange1.completed $COMOUTcompleted" >> get_data_gefs_apcp24h_c${ihour}z_fhrrange1.sh
        echo "fi" >> get_data_gefs_apcp24h_c${ihour}z_fhrrange1.sh
        chmod +x get_data_gefs_apcp24h_c${ihour}z_fhrrange1.sh
        echo "${DATA}/get_data_gefs_apcp24h_c${ihour}z_fhrrange1.sh" >> run_get_all_gens_apcp24h_poe.sh
    fi
  done
fi

#*********************************************
# Build sub-task scripts for GEFS 24h snowfall
#*********************************************
if [ $get_gefs_snow24h = yes ] ; then
  for ihour in 00 12 ; do
    >get_data_gefs_snow24h_c${ihour}z_fhrrange1.sh
    # Check for restart: if this task has been completed in the previous run, then skip it
    if [ ! -e $COMOUTcompleted/get_data_gefs_snow24h_c${ihour}z_fhrrange1.completed ] ; then
      echo "$USHevs/global_ens/evs_get_gens_atmos_data.sh gefs_snow24h $ihour 0 384" >> get_data_gefs_snow24h_c${ihour}z_fhrrange1.sh
      echo "export err=\$?; err_chk" >> get_data_gefs_snow24h_c${ihour}z_fhrrange1.sh
      # Indicate this task is completed for restart
      echo ">$WORK/completed/get_data_gefs_snow24h_c${ihour}z_fhrrange1.completed" >> get_data_gefs_snow24h_c${ihour}z_fhrrange1.sh
      echo "echo "get_data_gefs_snow24h_c${ihour}z_fhrrange1 task is completed" >> $WORK/completed/get_data_gefs_snow24h_c${ihour}z_fhrrange1.completed" >> get_data_gefs_snow24h_c${ihour}z_fhrrange1.sh
      echo "if [ $SENDCOM = YES ] ; then" >> get_data_gefs_snow24h_c${ihour}z_fhrrange1.sh
      echo "  cp -f $WORK/completed/get_data_gefs_snow24h_c${ihour}z_fhrrange1.completed $COMOUTcompleted" >> get_data_gefs_snow24h_c${ihour}z_fhrrange1.sh
      echo "fi" >> get_data_gefs_snow24h_c${ihour}z_fhrrange1.sh
      chmod +x get_data_gefs_snow24h_c${ihour}z_fhrrange1.sh
      echo "${DATA}/get_data_gefs_snow24h_c${ihour}z_fhrrange1.sh" >> run_get_all_gens_snow24h_poe.sh
    fi
  done
fi

#********************************************
# Build sub-task scripts for GEFS 24h sea ice
#********************************************
if [ $get_gefs_icec24h = yes ] ; then
  for ihour in 00; do
    >get_data_gefs_icec24h_c${ihour}z_fhrrange1.sh
    # Check for restart: if this task has been completed in the previous run, then skip it
    if [ ! -e $COMOUTcompleted/get_data_gefs_icec24h_c${ihour}z_fhrrange1.completed ] ; then
      echo "$USHevs/global_ens/evs_get_gens_atmos_data.sh gefs_icec24h $ihour 00 384" >> get_data_gefs_icec24h_c${ihour}z_fhrrange1.sh
      echo "export err=\$?; err_chk" >> get_data_gefs_icec24h_c${ihour}z_fhrrange1.sh
      # Indicate this task is completed for restart
      echo ">$WORK/completed/get_data_gefs_icec24h_c${ihour}z_fhrrange1.completed" >> get_data_gefs_icec24h_c${ihour}z_fhrrange1.sh
      echo "echo "get_data_gefs_icec24h_c${ihour}z_fhrrange1 task is completed" >> $WORK/completed/get_data_gefs_icec24h_c${ihour}z_fhrrange1.completed" >> get_data_gefs_icec24h_c${ihour}z_fhrrange1.sh
      echo "if [ $SENDCOM = YES ] ; then" >> get_data_gefs_icec24h_c${ihour}z_fhrrange1.sh
      echo "  cp -f $WORK/completed/get_data_gefs_icec24h_c${ihour}z_fhrrange1.completed $COMOUTcompleted" >> get_data_gefs_icec24h_c${ihour}z_fhrrange1.sh
      echo "fi" >> get_data_gefs_icec24h_c${ihour}z_fhrrange1.sh
      chmod +x get_data_gefs_icec24h_c${ihour}z_fhrrange1.sh
      echo "${DATA}/get_data_gefs_icec24h_c${ihour}z_fhrrange1.sh" >> run_get_all_gens_icec24h_poe.sh
    fi
  done
fi

#****************************************
# Build sub-task scripts for GEFS 24h SST
#****************************************
if [ $get_gefs_sst24h = yes ] ; then
  for ihour in 00 12; do
    >get_data_gefs_sst24h_c${ihour}z_fhrrange1.sh
    # Check for restart: if this task has been completed in the previous run, then skip it
    if [ ! -e $COMOUTcompleted/get_data_gefs_sst24h_c${ihour}z_fhrrange1.completed ] ; then
      echo "$USHevs/global_ens/evs_get_gens_atmos_data.sh gefs_sst24h $ihour 0 384" >> get_data_gefs_sst24h_c${ihour}z_fhrrange1.sh
      echo "export err=\$?; err_chk" >> get_data_gefs_sst24h_c${ihour}z_fhrrange1.sh
      # Indicate this task is completed for restart
      echo ">$WORK/completed/get_data_gefs_sst24h_c${ihour}z_fhrrange1.completed" >> get_data_gefs_sst24h_c${ihour}z_fhrrange1.sh
      echo "echo "get_data_gefs_sst24h_c${ihour}z_fhrrange1 task is completed" >> $WORK/completed/get_data_gefs_sst24h_c${ihour}z_fhrrange1.completed" >> get_data_gefs_sst24h_c${ihour}z_fhrrange1.sh
      echo "if [ $SENDCOM = YES ] ; then" >> get_data_gefs_sst24h_c${ihour}z_fhrrange1.sh
      echo "  cp -f $WORK/completed/get_data_gefs_sst24h_c${ihour}z_fhrrange1.completed $COMOUTcompleted" >> get_data_gefs_sst24h_c${ihour}z_fhrrange1.sh
      echo "fi" >> get_data_gefs_sst24h_c${ihour}z_fhrrange1.sh
      chmod +x get_data_gefs_sst24h_c${ihour}z_fhrrange1.sh
      echo "${DATA}/get_data_gefs_sst24h_c${ihour}z_fhrrange1.sh" >> run_get_all_gens_sst24h_poe.sh
  fi
  done
fi

#*******************************************
# Build sub-task scripts for CMCE atmosphere
#*******************************************
if [ $get_cmce = yes ] ; then
  for ihour in 00 12 ; do
    for i in {1..8}; do
      fhr_range="fhrrange${i}"
      fhr_end=$(( i * 48 ))
      if (( i == 1 )); then
          fhr_beg="00"
      else
          fhr_beg=$(( fhr_end - 36 ))
      fi
      >get_data_cmce_c${ihour}z_${fhr_range}.sh
      # Check for restart: if this task has been completed in the previous run, then skip it
      if [ ! -e $COMOUTcompleted/get_data_cmce_c${ihour}z_${fhr_range}.completed ] ; then
        echo "$USHevs/global_ens/evs_get_gens_atmos_data.sh cmce $ihour $fhr_beg $fhr_end" >> get_data_cmce_c${ihour}z_${fhr_range}.sh
        echo "export err=\$?; err_chk" >> get_data_cmce_c${ihour}z_${fhr_range}.sh
        # Indicate this task is completed for restart
        echo ">$WORK/completed/get_data_cmce_c${ihour}z_${fhr_range}.completed" >> get_data_cmce_c${ihour}z_${fhr_range}.sh
        echo "echo "get_data_cmce_c${ihour}z_${fhr_range} task is completed" >> $WORK/completed/get_data_cmce_c${ihour}z_${fhr_range}.completed" >> get_data_cmce_c${ihour}z_${fhr_range}.sh
        echo "if [ $SENDCOM = YES ] ; then" >> get_data_cmce_c${ihour}z_${fhr_range}.sh
        echo "  cp -f $WORK/completed/get_data_cmce_c${ihour}z_${fhr_range}.completed $COMOUTcompleted" >> get_data_cmce_c${ihour}z_${fhr_range}.sh
        echo "fi" >> get_data_cmce_c${ihour}z_${fhr_range}.sh
        chmod +x get_data_cmce_c${ihour}z_${fhr_range}.sh
        echo "${DATA}/get_data_cmce_c${ihour}z_${fhr_range}.sh" >> run_get_all_gens_atmos_poe.sh
      fi
    done
  done
fi

#****************************************
# Build sub-task scripts for CMCE 6h APCP
#****************************************
if [ $get_cmce_apcp06h = yes ] ; then
  for ihour in 00 12 ; do
    for i in {1..16}; do
      fhr_range="fhrrange${i}"
      fhr_end=$(( i * 24 ))
      if (( i == 1 )); then
        fhr_beg="06"
      else
        fhr_beg=$(( fhr_end - 18 ))
      fi
      >get_data_cmce_apcp06h_c${ihour}z_${fhr_range}.sh
      # Check for restart: if this task has been completed in the previous run, then skip it
      if [ ! -e $COMOUTcompleted/get_data_cmce_apcp06h_c${ihour}z_${fhr_range}.completed ] ; then
        echo "$USHevs/global_ens/evs_get_gens_atmos_data.sh cmce_apcp06h $ihour $fhr_beg $fhr_end" >> get_data_cmce_apcp06h_c${ihour}z_${fhr_range}.sh
        # Indicate this task is completed for restart
        echo ">$WORK/completed/get_data_cmce_apcp06h_c${ihour}z_${fhr_range}.completed" >> get_data_cmce_apcp06h_c${ihour}z_${fhr_range}.sh
        echo "echo "get_data_cmce_apcp06h_c${ihour}z_${fhr_range} task is completed" >> $WORK/completed/get_data_cmce_apcp06h_c${ihour}z_${fhr_range}.completed" >> get_data_cmce_apcp06h_c${ihour}z_${fhr_range}.sh
        echo "if [ $SENDCOM = YES ] ; then" >> get_data_cmce_apcp06h_c${ihour}z_${fhr_range}.sh
        echo "  cp -f $WORK/completed/get_data_cmce_apcp06h_c${ihour}z_${fhr_range}.completed $COMOUTcompleted" >> get_data_cmce_apcp06h_c${ihour}z_${fhr_range}.sh
        echo "fi" >> get_data_cmce_apcp06h_c${ihour}z_${fhr_range}.sh
        chmod +x get_data_cmce_apcp06h_c${ihour}z_${fhr_range}.sh
        echo "${DATA}/get_data_cmce_apcp06h_c${ihour}z_${fhr_range}.sh" >> run_get_all_gens_atmos_poe.sh
      fi
    done
  done
fi


#****************************************
# Build sub-task scripts for CMCE 24h APCP
#****************************************
if [ $get_cmce_apcp24h = yes ] ; then
  for ihour in 00 12 ; do
    >get_data_cmce_apcp24h_c${ihour}z_fhrrange1.sh
    # Check for restart: if this task has been completed in the previous run, then skip it
    if [ ! -e $COMOUTcompleted/get_data_cmce_apcp24h_c${ihour}z_fhrrange1.completed ] ; then
      echo "$USHevs/global_ens/evs_get_gens_atmos_data.sh cmce_apcp24h $ihour 0 384" >> get_data_cmce_apcp24h_c${ihour}z_fhrrange1.sh
      echo "export err=\$?; err_chk" >> get_data_cmce_apcp24h_c${ihour}z_fhrrange1.sh
      # Indicate this task is completed for restart
      echo ">$WORK/completed/get_data_cmce_apcp24h_c${ihour}z_fhrrange1.completed" >> get_data_cmce_apcp24h_c${ihour}z_fhrrange1.sh
      echo "echo "get_data_cmce_apcp24h_c${ihour}z_fhrrange1 task is completed" >> $WORK/completed/get_data_cmce_apcp24h_c${ihour}z_fhrrange1.completed" >> get_data_cmce_apcp24h_c${ihour}z_fhrrange1.sh
      echo "if [ $SENDCOM = YES ] ; then" >> get_data_cmce_apcp24h_c${ihour}z_fhrrange1.sh
      echo "  cp -f $WORK/completed/get_data_cmce_apcp24h_c${ihour}z_fhrrange1.completed $COMOUTcompleted" >> get_data_cmce_apcp24h_c${ihour}z_fhrrange1.sh
      echo "fi" >> get_data_cmce_apcp24h_c${ihour}z_fhrrange1.sh
      chmod +x get_data_cmce_apcp24h_c${ihour}z_fhrrange1.sh
      echo "${DATA}/get_data_cmce_apcp24h_c${ihour}z_fhrrange1.sh" >> run_get_all_gens_apcp24h_poe.sh
    fi
  done
fi

#*********************************************
# Build sub-task scripts for CMCE 24h snowfall
#*********************************************
if [ $get_cmce_snow24h = yes ] ; then
  for ihour in 00 12 ; do
    >get_data_cmce_snow24h_c${ihour}z_fhrrange1.sh
    # Check for restart: if this task has been completed in the previous run, then skip it
    if [ ! -e $COMOUTcompleted/get_data_cmce_snow24h_c${ihour}z_fhrrange1.completed ] ; then
      echo "$USHevs/global_ens/evs_get_gens_atmos_data.sh cmce_snow24h $ihour 0 384" >> get_data_cmce_snow24h_c${ihour}z_fhrrange1.sh
      echo "export err=\$?; err_chk" >> get_data_cmce_snow24h_c${ihour}z_fhrrange1.sh
      # Indicate this task is completed for restart
      echo ">$WORK/completed/get_data_cmce_snow24h_c${ihour}z_fhrrange1.completed" >> get_data_cmce_snow24h_c${ihour}z_fhrrange1.sh
      echo "echo "get_data_cmce_snow24h_c${ihour}z_fhrrange1 task is completed" >> $WORK/completed/get_data_cmce_snow24h_c${ihour}z_fhrrange1.completed" >> get_data_cmce_snow24h_c${ihour}z_fhrrange1.sh
      echo "if [ $SENDCOM = YES ] ; then" >> get_data_cmce_snow24h_c${ihour}z_fhrrange1.sh
      echo "  cp -f $WORK/completed/get_data_cmce_snow24h_c${ihour}z_fhrrange1.completed $COMOUTcompleted" >> get_data_cmce_snow24h_c${ihour}z_fhrrange1.sh
      echo "fi" >> get_data_cmce_snow24h_c${ihour}z_fhrrange1.sh
      chmod +x get_data_cmce_snow24h_c${ihour}z_fhrrange1.sh
      echo "${DATA}/get_data_cmce_snow24h_c${ihour}z_fhrrange1.sh" >> run_get_all_gens_snow24h_poe.sh
    fi
  done
fi

#*******************************************
# Build sub-task scripts for ECME atmosphere
#*******************************************
if [ $get_ecme = yes ] ; then
  for ihour in 00 12 ; do
    for i in {1..8}; do
      fhr_range="fhrrange${i}"
      fhr_end=$(( i * 48 ))
      if (( i == 1 )); then
          fhr_beg=0
      else
          fhr_beg=$(( fhr_end - 36 ))
      fi
      # Cap the final range at 360
      if (( fhr_end > 360 )); then
          fhr_end=360
      fi
      > get_data_ecme_c${ihour}z_${fhr_range}.sh
      if [ ! -e $COMOUTcompleted/get_data_ecme_c${ihour}z_${fhr_range}.completed ] ; then
        echo "$USHevs/global_ens/evs_get_gens_atmos_data.sh ecme $ihour $fhr_beg $fhr_end" >> get_data_ecme_c${ihour}z_${fhr_range}.sh
        echo "export err=\$?; err_chk" >> get_data_ecme_c${ihour}z_${fhr_range}.sh
        # Indicate this task is completed for restart
        echo ">$WORK/completed/get_data_ecme_c${ihour}z_${fhr_range}.completed" >> get_data_ecme_c${ihour}z_${fhr_range}.sh
        echo "echo "get_data_ecme_c${ihour}z_${fhr_range} task is completed" >> $WORK/completed/get_data_ecme_c${ihour}z_${fhr_range}.completed" >> get_data_ecme_c${ihour}z_${fhr_range}.sh
        echo "if [ $SENDCOM = YES ] ; then" >> get_data_ecme_c${ihour}z_${fhr_range}.sh
        echo " cp -f $WORK/completed/get_data_ecme_c${ihour}z_${fhr_range}.completed $COMOUTcompleted" >> get_data_ecme_c${ihour}z_${fhr_range}.sh
        echo "fi" >> get_data_ecme_c${ihour}z_${fhr_range}.sh
        chmod +x get_data_ecme_c${ihour}z_${fhr_range}.sh
        echo "${DATA}/get_data_ecme_c${ihour}z_${fhr_range}.sh" >> run_get_all_gens_atmos_poe.sh
      fi
    done
  done
fi

#*****************************************
# Build sub-task scripts for ECME 24h APCP
#*****************************************
if [ $get_ecme_apcp24h = yes ] ; then
  for ihour in 00 12 ; do
    >get_data_ecme_apcp24h_c${ihour}z_fhrrange1.sh
    # Check for restart: if this task has been completed in the previous run, then skip it
    if [ ! -e $COMOUTcompleted/get_data_ecme_apcp24h_c${ihour}z_fhrrange1.completed ] ; then
      echo "$USHevs/global_ens/evs_get_gens_atmos_data.sh ecme_apcp24h $ihour 0 360" >> get_data_ecme_apcp24h_c${ihour}z_fhrrange1.sh
      echo "export err=\$?; err_chk" >> get_data_ecme_apcp24h_c${ihour}z_fhrrange1.sh
      # Indicate this task is completed for restart
      echo ">$WORK/completed/get_data_ecme_apcp24h_c${ihour}z_fhrrange1.completed" >> get_data_ecme_apcp24h_c${ihour}z_fhrrange1.sh
      echo "echo "get_data_ecme_apcp24h_c${ihour}z_fhrrange1 task is completed" >> $WORK/completed/get_data_ecme_apcp24h_c${ihour}z_fhrrange1.completed" >> get_data_ecme_apcp24h_c${ihour}z_fhrrange1.sh
      echo "if [ $SENDCOM = YES ] ; then" >> get_data_ecme_apcp24h_c${ihour}z_fhrrange1.sh
      echo "  cp -f $WORK/completed/get_data_ecme_apcp24h_c${ihour}z_fhrrange1.completed $COMOUTcompleted" >> get_data_ecme_apcp24h_c${ihour}z_fhrrange1.sh
      echo "fi" >> get_data_ecme_apcp24h_c${ihour}z_fhrrange1.sh
      chmod +x get_data_ecme_apcp24h_c${ihour}z_fhrrange1.sh
      echo "${DATA}/get_data_ecme_apcp24h_c${ihour}z_fhrrange1.sh" >> run_get_all_gens_apcp24h_poe.sh
    fi
  done
fi

#*********************************************
# Build sub-task scripts for ECME 24h snowfall
#*********************************************
if [ $get_ecme_snow24h = yes ] ; then
  for ihour in 00 12 ; do
    >get_data_ecme_snow24h_c${ihour}z_fhrrange1.sh
    # Check for restart: if this task has been completed in the previous run, then skip it
    if [ ! -e $COMOUTcompleted/get_data_ecme_snow24h_c${ihour}z_fhrrange1.completed ] ; then
      echo "$USHevs/global_ens/evs_get_gens_atmos_data.sh ecme_snow24h $ihour 0 384" >> get_data_ecme_snow24h_c${ihour}z_fhrrange1.sh
      echo "export err=\$?; err_chk" >> get_data_ecme_snow24h_c${ihour}z_fhrrange1.sh
      # Indicate this task is completed for restart
      echo ">$WORK/completed/get_data_ecme_snow24h_c${ihour}z_fhrrange1.completed" >> get_data_ecme_snow24h_c${ihour}z_fhrrange1.sh
      echo "echo "get_data_ecme_snow24h_c${ihour}z_fhrrange1 task is completed" >> $WORK/completed/get_data_ecme_snow24h_c${ihour}z_fhrrange1.completed" >> get_data_ecme_snow24h_c${ihour}z_fhrrange1.sh
      echo "if [ $SENDCOM = YES ] ; then" >> get_data_ecme_snow24h_c${ihour}z_fhrrange1.sh
      echo "  cp -f $WORK/completed/get_data_ecme_snow24h_c${ihour}z_fhrrange1.completed $COMOUTcompleted" >> get_data_ecme_snow24h_c${ihour}z_fhrrange1.sh
      echo "fi" >> get_data_ecme_snow24h_c${ihour}z_fhrrange1.sh
      chmod +x get_data_ecme_snow24h_c${ihour}z_fhrrange1.sh
      echo "${DATA}/get_data_ecme_snow24h_c${ihour}z_fhrrange1.sh" >> run_get_all_gens_snow24h_poe.sh
    fi
  done
fi


#*************************************************
# Run 5 poe scripts in MPI parallel or in sequence
#*************************************************  
if [ $run_mpi = yes ] ; then

  # Run jobs for raw ensemble forecasts
  if [ -s run_get_all_gens_atmos_poe.sh ] ; then
    chmod +x run_get_all_gens_atmos_poe.sh 
    mpiexec -n 128 -ppn 128 --cpu-bind verbose,core cfp ${DATA}/run_get_all_gens_atmos_poe.sh
    export err=$?; err_chk
  fi

  # Run for derived output, use data from COMOUT
  if [ -s run_get_all_gens_apcp24h_poe.sh ] ; then
    cat run_get_all_gens_apcp24h_poe.sh >> run_get_all_gens_derived_poe.sh
  fi

  if [ -s run_get_all_gens_snow24h_poe.sh ] ; then
    cat run_get_all_gens_snow24h_poe.sh >> run_get_all_gens_derived_poe.sh
  fi

  if [ -s run_get_all_gens_icec24h_poe.sh ] ; then
    cat run_get_all_gens_icec24h_poe.sh >> run_get_all_gens_derived_poe.sh
  fi

  if [ -s run_get_all_gens_sst24h_poe.sh ] ; then
    cat run_get_all_gens_sst24h_poe.sh >> run_get_all_gens_derived_poe.sh
  fi

  if [ -s run_get_all_gens_derived_poe.sh ] ; then
    chmod +x run_get_all_gens_derived_poe.sh
    ntasks=$(wc -l < run_get_all_gens_derived_poe.sh)
    mpiexec -n ${ntasks} -ppn ${ntasks} --cpu-bind verbose,core cfp ${DATA}/run_get_all_gens_derived_poe.sh
    export err=$?; err_chk
  fi

else

  if [ -s run_get_all_gens_atmos_poe.sh ] ; then
    chmod +x run_get_all_gens_atmos_poe.sh 
    ${DATA}/run_get_all_gens_atmos_poe.sh
    export err=$?; err_chk
  fi

  if [ -s run_get_all_gens_apcp24h_poe.sh ] ; then
    chmod +x run_get_all_gens_apcp24h_poe.sh
    ${DATA}/run_get_all_gens_apcp24h_poe.sh
    export err=$?; err_chk
  fi

  if [ -s run_get_all_gens_snow24h_poe.sh ] ; then
    chmod +x run_get_all_gens_snow24h_poe.sh
    ${DATA}/run_get_all_gens_snow24h_poe.sh
    export err=$?; err_chk
  fi

  if [ -s run_get_all_gens_icec24h_poe.sh ] ; then
    chmod +x run_get_all_gens_icec24h_poe.sh
    ${DATA}/run_get_all_gens_icec24h_poe.sh
    export err=$?; err_chk
  fi

  if [ -s run_get_all_gens_sst24h_poe.sh ] ; then
    chmod +x run_get_all_gens_sst24h_poe.sh
    ${DATA}/run_get_all_gens_sst24h_poe.sh
    export err=$?; err_chk
  fi

fi
