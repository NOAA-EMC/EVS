#!/bin/ksh
#######################################################################################
# Purposes: 
#   1. Retrive/regrid analysis/observations (to 1 degree and to 1.5 degree for WMO)
#   2. Retrive required fields from large operational global ensemble forecast member
#      files (grib2 GEFS, CMCE, and grib1 ECME) and form smaller member files
#   3. Regrid the smaller files to required grid (1x1 degree) for GEFS and CMCE.
#      But the retrived grib1 ECME files are still kept in original grid since wgrib
#      has limited regrid capability for grib1 files. The regrid for ECME will be done
#      by METplus during the verification processes
#   4. For CMCE grib2 files, reverse North-South direction (by wgrib2) since the CMCE
#      grib2 files have reversed North-South direction to GEFS member files
#   5. Store the well-formed analysis/observations or smaller ensemble member files
#      in the evs prep sub-directory /prep/global_ens/atmos.YYYYMMDD
#
# Updated: 12/17/2026 by Mallory Row (mallory.row@noaa.gov)
#          10/27/2026 by Jun Du, Introduced a parameter Wholedata to deal with the
#                     completeness of gefs data. Wholedata=YES if both pgrb2a and
#                     and pgrb2b exist; otherwise Wholedata=NO to avoid running METplus
#                     with incomplete/partial data in the stats step
#          05/20/2025 by L. Gwen Chen (lichuan.chen@noaa.gov)
#          11/15/2023 by Binbin Zhou, Lynker@EMC/NCEP
#######################################################################################
set -x

modnam=$1
gens_ihour=$2
fhr_beg=$3
fhr_end=$4

export vday=${INITDATE:-$PDYm2}    #for ensemble, use past-2 day as validation day
export vdate=${vdate:-$vday$ihour}

if [ -z "$gens_ihour" ] ; then
  export WORKtask=$WORK/get_${modnam}
else
  export WORKtask=$WORK/get_${modnam}_${gens_ihour}z_f${fhr_beg}_to_f${fhr_end}
fi

mkdir -p $WORKtask
cd $WORKtask

#################################################################################
# Get GFS analysis grib2 data in GRID#3 (1-degree global) and WMO 1.5 deg for 00Z
# NOTE: There are no U10, V10 in GFS analysis, so use GFS*f000 as an alternative
#################################################################################
if [ $modnam = gfsanl ]; then
  for ihour in 00 06 12 18 ; do
    if [ ! -s $COMINgfs/gfs.$vday/${ihour}/atmos/gfs.t${ihour}z.pgrb2.1p00.anl ] ; then
      echo "WARNING: $COMINgfs/gfs.$vday/${ihour}/atmos/gfs.t${ihour}z.pgrb2.1p00.anl is not available" 
      if [ $SENDMAIL = YES ]; then
        export subject="GFS Analysis Data Missing for EVS ${COMPONENT}"
        echo "Warning: No GFS analysis available for ${vday}${ihour}" > mailmsg
        echo "Missing file is $COMINgfs/gfs.$vday/${ihour}/atmos/gfs.t${ihour}z.pgrb2.1p00.anl" >> mailmsg
        echo "Job ID: $jobid" >> mailmsg
        cat mailmsg | mail -s "$subject" $MAILTO
      fi
    else
      cp -v $COMINgfs/gfs.$vday/${ihour}/atmos/gfs.t${ihour}z.pgrb2.1p00.anl $WORKtask/gfsanl.t${ihour}z.grid3.f000.grib2
    fi
    if [ ! -s $COMINgfs/gfs.$vday/${ihour}/atmos/gfs.t${ihour}z.pgrb2.1p00.f000 ]; then
      echo "WARNING: $COMINgfs/gfs.$vday/${ihour}/atmos/gfs.t${ihour}z.pgrb2.1p00.f000 is not available"
      if [ $SENDMAIL = YES ]; then
        export subject="GFS F000 Data Missing for EVS ${COMPONENT}"
        echo "Warning: No GFS F000 available for ${vday}${ihour}" > mailmsg
        echo "Missing file is $COMINgfs/gfs.$vday/${ihour}/atmos/gfs.t${ihour}z.pgrb2.1p00.f000" >> mailmsg
        echo "Job ID: $jobid" >> mailmsg
        cat mailmsg | mail -s "$subject" $MAILTO
      fi
    else
      GFSf000=$COMINgfs/gfs.$vday/${ihour}/atmos/gfs.t${ihour}z.pgrb2.1p00.f000
      $WGRIB2 $GFSf000 | grep "UGRD:10 m above ground" | $WGRIB2 -i $GFSf000 -grib $WORKtask/U10_f000.${ihour}
      cat $WORKtask/U10_f000.${ihour} >> $WORKtask/gfsanl.t${ihour}z.grid3.f000.grib2
      $WGRIB2 $GFSf000 | grep "VGRD:10 m above ground" | $WGRIB2 -i $GFSf000 -grib $WORKtask/V10_f000.${ihour}
      cat $WORKtask/V10_f000.${ihour} >> $WORKtask/gfsanl.t${ihour}z.grid3.f000.grib2
    fi
    if [ $SENDCOM = "YES" ] ; then
        if [ -s $WORKtask/gfsanl.t${ihour}z.grid3.f000.grib2 ]; then
            cp -v $WORKtask/gfsanl.t${ihour}z.grid3.f000.grib2 $COMOUTgefs/gfsanl.t${ihour}z.grid3.f000.grib2
        fi
    fi
  done

  if [ -s $COMOUTgefs/gfsanl.t00z.grid3.f000.grib2 ]; then
    $WGRIB2 $COMOUTgefs/gfsanl.t00z.grid3.f000.grib2 -set_grib_type same -new_grid_winds earth -new_grid latlon 0:240:1.5 -90:121:1.5 $WORKtask/gfsanl.t00z.deg1.5.f000.grib2
    if [ $SENDCOM = "YES" ] ; then
      if [ -s $WORKtask/gfsanl.t00z.deg1.5.f000.grib2 ]; then
        cp -v $WORKtask/gfsanl.t00z.deg1.5.f000.grib2 $COMOUTgefs/gfsanl.t00z.deg1.5.f000.grib2
      fi
    fi
  fi
fi

#################################################################################
# Get CMC analysis grib2 data in GRID#3 (1-degree global) and WMO 1.5 deg for 00Z
# NOTE: CMCE does not have DPT
#################################################################################
if [ $modnam = cmcanl ]; then

  pat=pattern.$modnam
  # Create a file of patterns to use with grep. This way we only need one grep
  if [ -e ${pat} ]; then rm ${pat}; fi
  >${pat}
  # Upper air
  for level in 10 50 100 200 250 300 400 500 700 850 925 1000 ; do
    echo "UGRD:$level mb" >> ${pat}
    echo "VGRD:$level mb" >> ${pat}
  done
  echo "HGT:" >> ${pat}
  echo "TMP:" >> ${pat}
  echo "UGRD:10 m above ground" >> ${pat}
  echo "VGRD:10 m above ground" >> ${pat}
  # Surface
  echo "PRMSL:" >> ${pat}
  echo "RH:" >> ${pat}

  for ihour in 00 12; do
    origin=$COMINcmce/cmce.$vday/$ihour/pgrb2ap5
    if [ -s $COMINcmce/cmce.$vday/$ihour/pgrb2ap5/cmc_gec00.t${ihour}z.pgrb2a.0p50.anl ] ; then
      cmcanl=$origin/cmc_gec00.t${ihour}z.pgrb2a.0p50.anl
    elif [ -s $COMINcmce/cmce.$vday/$ihour/pgrb2ap5/cmc_gec00.t${ihour}z.pgrb2a.0p50.f000 ] ; then
      cmcanl=$origin/cmc_gec00.t${ihour}z.pgrb2a.0p50.f000	
      echo "WARNING: $COMINcmce/cmce.$vday/$ihour/pgrb2ap5/cmc_gec00.t${ihour}z.pgrb2a.0p50.anl does not exist. Use $origin/cmc_gec00.t${ihour}z.pgrb2a.0p50.f000 instead"
    else
      echo "WARNING: No $COMINcmce/cmce.$vday/$ihour/pgrb2ap5/cmc_gec00.t${ihour}z.pgrb2a.0p50.anl or $origin/cmc_gec00.t${ihour}z.pgrb2a.0p50.f000 file available"
    fi

    if [ ! -z $cmcanl ]; then
      if [ ! -s $cmcanl ] ; then
        echo "WARNING: $cmcanl is not available"
        if [ $SENDMAIL = YES ]; then
          export subject="CMC Analysis Data Missing for EVS ${COMPONENT}"
          echo "Warning: No CMC analysis available for ${vday}${ihour}" > mailmsg
          echo "Missing file is $cmcanl" >> mailmsg
          echo "Job ID: $jobid" >> mailmsg
          cat mailmsg | mail -s "$subject" $MAILTO
        fi
      else
        >$WORKtask/cmce.upper.${ihour}.gec00.anl
        >$WORKtask/cmce.sfc.${ihour}.gec00.anl

        $WGRIB2 $cmcanl | grep --file=${pat} | grep "anl:ENS=low-res" | $WGRIB2 -i $cmcanl -grib $WORKtask/grabcmcanl.${ihour}
        $WGRIB2 $WORKtask/grabcmcanl.${ihour} -set_grib_type same -new_grid_winds earth -new_grid ncep grid 003 $WORKtask/cmcanl.t${ihour}z.grid3.f000.grib2 
        if [ $SENDCOM = "YES" ] ; then
          if [ -s $WORKtask/cmcanl.t${ihour}z.grid3.f000.grib2 ]; then	
            cp -v $WORKtask/cmcanl.t${ihour}z.grid3.f000.grib2 $COMOUTcmce/cmcanl.t${ihour}z.grid3.f000.grib2
          fi
        fi
      fi
    fi    
  done

  for ihour in 00 12; do
    if [ -f $WORKtask/grabcmcanl.${ihour} ]; then
      rm $WORKtask/grabcmcanl.${ihour}
    fi
  done
  rm ${pat}

  if [ -s $COMOUTcmce/cmcanl.t00z.grid3.f000.grib2 ]; then
    $WGRIB2 $COMOUTcmce/cmcanl.t00z.grid3.f000.grib2 -set_grib_type same -new_grid_winds earth -new_grid latlon 0:240:1.5 -90:121:1.5 $WORKtask/cmcanl.t00z.deg1.5.f000.grib2
    if [ $SENDCOM = "YES" ] ; then
      if [ -s $WORKtask/cmcanl.t00z.deg1.5.f000.grib2 ]; then
        cp -v $WORKtask/cmcanl.t00z.deg1.5.f000.grib2 $COMOUTcmce/cmcanl.t00z.deg1.5.f000.grib2
      fi
    fi
  fi
fi

#################################################################################
# Get ECMWF analysis grib1 data in GRID#3 (1-degree global)
################################################################################
if [ $modnam = ecmanl ] ; then
  # Combined analysis pattern (DCD)
  pat0=$WORKtask/pattern.file0.${ihour}
cat > ${pat0} << 'EOF'
:10U:
:10V:
:U:kpds5=131:kpds6=100:kpds7=850:
:V:kpds5=132:kpds6=100:kpds7=850:
:U:kpds5=131:kpds6=100:kpds7=250:
:V:kpds5=132:kpds6=100:kpds7=250:
:GH:kpds5=156:kpds6=100:kpds7=500:
:GH:kpds5=156:kpds6=100:kpds7=700:
:GH:kpds5=156:kpds6=100:kpds7=1000:
:T:kpds5=130:kpds6=100:kpds7=500:
:T:kpds5=130:kpds6=100:kpds7=850:
:2T:
:TCC:
:MSL:
:2D:
EOF
  for ihour in 00 12; do
    mm=${vday:4:2}
    dd=${vday:6:2}
    ymdh=${vday}${ihour}
    vmdh=${mm}${dd}${ihour}
    DCD=${DCOMINecmwf}/$vday/wgrbbul/ecmwf/DCD${vmdh}00${vmdh}00${ECMWF_FILE_EXT}
    if [ -s $DCD ] ; then
      >$WORKtask/ecmanl.t${ihour}z.grid3.f000.grib1
      chmod 640 $WORKtask/ecmanl.t${ihour}z.grid3.f000.grib1
      chgrp rstprod $WORKtask/ecmanl.t${ihour}z.grid3.f000.grib1
      $WGRIB $DCD | grep --file=${pat0} | $WGRIB -i -grib $DCD -o x
      chmod 640 x
      chgrp rstprod x
      if [ -s x ]; then
        cat x >> $WORKtask/ecmanl.t${ihour}z.grid3.f000.grib1
      fi
      if [ $SENDCOM = "YES" ]; then
        if [ -s $WORKtask/ecmanl.t${ihour}z.grid3.f000.grib1 ]; then
          cp -v $WORKtask/ecmanl.t${ihour}z.grid3.f000.grib1 $COMOUTecme/ecmanl.t${ihour}z.grid3.f000.grib1
          chmod 640 $COMOUTecme/ecmanl.t${ihour}z.grid3.f000.grib1
          chgrp rstprod $COMOUTecme/ecmanl.t${ihour}z.grid3.f000.grib1
        fi
      fi
    else
      echo "WARNING: $DCD is not available"
      if [ $SENDMAIL = YES ]; then
        export subject="ECME Data Missing for EVS ${COMPONENT}"
        echo "Warning: No ECME data for ${ymdh}" > mailmsg
        echo "Missing file is $DCD" >> mailmsg
        echo "Job ID: $jobid" >> mailmsg
        cat mailmsg | mail -s "$subject" $MAILTO
      fi
    fi
  done
fi

############################################################
# Get GEFS member grib2 files in GRID#3 
# Note: for GEFS get data at 4 cycles 00, 06, 12 and 18Z
#       specified by $gens_ihour
############################################################
if [ $modnam = gefs ] ; then
  total=30

  if [ ! -s $WORKtask/gefs.ens30.t12z.grid3.f384.grib2 ] ; then
    tmpDir=$WORKtask/${modnam}.${fhr_beg}
    mkdir -p $tmpDir

    # Create a file of patterns to use with grep. This way we only need one grep
    pat0=${tmpDir}/pattern0.${modnam}.${gens_ihour}.${fhr_beg}
    pat1=${tmpDir}/pattern1.${modnam}.${gens_ihour}.${fhr_beg}

    if [ -e ${pat0} ]; then rm ${pat0}; fi
    >${pat0}

    for level in 10 50 100 200 250 300 400 500 700 850 925 1000 ; do
      echo "UGRD:$level mb" >> ${pat0}
      echo "VGRD:$level mb" >> ${pat0}
    done
    # Upper air
    echo "HGT:" >> ${pat0}
    echo "TMP:" >> ${pat0} 
    echo "UGRD:10 m above ground" >> ${pat0}
    echo "VGRD:10 m above ground" >> ${pat0}
    echo "RH:" >> ${pat0}
    # Surface
    echo "TCDC:" >> ${pat0}
    echo "APCP:" >> ${pat0}
    echo "WEASD:" >> ${pat0}
    echo "SNOD:" >> ${pat0}
    echo "PRMSL:" >> ${pat0}

    # Upper from CVC
    if [ -e ${pat1} ]; then rm ${pat1}; fi
    >${pat1}
    echo "DPT:2 m above ground" >> ${pat1}
    echo "VIS:surface" >> ${pat1}
    echo "CAPE:surface" >> ${pat1}
    echo "HGT:cloud ceiling" >> ${pat1}
    echo "ICEC:surface" >> ${pat1}
    echo "TMP:surface" >> ${pat1}

    for ihour in $gens_ihour ; do
    origin=$COMINgefs/gefs.$vday/$ihour/atmos/pgrb2ap5
    origin_cvc=$COMINgefs/gefs.$vday/$ihour/atmos/pgrb2bp5
    mbr=1
    while [ $mbr -le $total ] ; do
      mb=$mbr
      typeset -Z2 mb
      nfhrs=$fhr_beg
      while [ $nfhrs -le $fhr_end ] ; do
        Wholedata=YES
        hhh=$nfhrs
        typeset -Z3 hhh
        gefs=$origin/gep${mb}.t${ihour}z.pgrb2a.0p50.f${hhh}
        gefs_cvc=$origin_cvc/gep${mb}.t${ihour}z.pgrb2b.0p50.f${hhh} 
        if [ -s $gefs ]; then
          grabgefs=${tmpDir}/grabgefs.${ihour}.${mb}.${hhh}
          x=${tmpDir}/x.${ihour}.${mb}.${hhh}
          $WGRIB2 $gefs | grep --file=${pat0} | $WGRIB2 -i $gefs -grib ${grabgefs}
        else
          echo "WARNING: $gefs is not available"
          echo "grid3 file should not be created to avoid METplus failure in stats step"
          Wholedata=NO
          if [ $SENDMAIL = YES ]; then
            export subject="GEFS Member ${mb} F${hhh} Data Missing for EVS ${COMPONENT}"
            echo "Warning: No GEFS Member ${mb} F${hhh} available for ${vday}${ihour}" > mailmsg
            echo "Missing file is $gefs" >> mailmsg
            echo "Job ID: $jobid" >> mailmsg
            cat mailmsg | mail -s "$subject" $MAILTO
          fi
        fi
        if [ -s $gefs_cvc ]; then
          [[ -z $grabgefs ]] && grabgefs=${tmpDir}/grabgefs.${ihour}.${mb}.${hhh}
          [[ -z $x ]] && x=${tmpDir}/x.${ihour}.${mb}.${hhh}
          $WGRIB2 $gefs_cvc | grep --file=${pat1} | $WGRIB2 -i $gefs_cvc -grib ${x}
          cat ${x} >> ${grabgefs}
        else
          echo "WARNING: $gefs_cvc is not available"
          echo "grid3 file should not be created to avoid METplus failure in stats step"
          Wholedata=NO
          if [ $SENDMAIL = YES ]; then
            export subject="GEFS Member ${mb} F${hhh} Data Missing for EVS ${COMPONENT}"
            echo "Warning: No GEFS Member ${mb} F${hhh} available for ${vday}${ihour}" > mailmsg
            echo "Missing file is $gefs_cvc" >> mailmsg
            echo "Job ID: $jobid" >> mailmsg
            cat mailmsg | mail -s "$subject" $MAILTO
          fi
        fi

        if [ $Wholedata = YES ]; then
         if [ ! -z $grabgefs ]; then
          if [ -s $grabgefs ]; then
            $WGRIB2 ${grabgefs} -set_grib_type same -new_grid_winds earth -new_grid ncep grid 003 $WORKtask/gefs.ens${mb}.t${ihour}z.grid3.f${hhh}.grib2
          fi
          if [ $SENDCOM = "YES" ] ; then
            if [ -s $WORKtask/gefs.ens${mb}.t${ihour}z.grid3.f${hhh}.grib2 ]; then 
              cp -v $WORKtask/gefs.ens${mb}.t${ihour}z.grid3.f${hhh}.grib2 $COMOUTgefs/gefs.ens${mb}.t${ihour}z.grid3.f${hhh}.grib2
            fi
          fi
         fi
        fi

        nfhrs=`expr $nfhrs + 6`
      done # forecast hour

      for hhh in $(seq --format=%03g $fhr_beg 6 $fhr_end ); do
        if [ -f ${tmpDir}/grabgefs.${ihour}.${mb}.${hhh} ]; then
          rm ${tmpDir}/grabgefs.${ihour}.${mb}.${hhh}
        fi
      done

      mbr=`expr $mbr + 1`
    done # member
    done # ihour

    if [ -f ${pat0} -a ${pat1} ]; then
      rm ${pat0} ${pat1}
    fi
  fi # check if file exists
fi

############################################################
# Get CMCE member grib2 files in GRID#3 
# Note: for CMCE, get data at 2 cycles 00 and 12Z
#       specified by $gens_ihour
############################################################
if [ $modnam = cmce ] ; then
  total=20

  tmpDir=$WORKtask/${modnam}
  mkdir -p ${tmpDir}

  # Create a file of patterns to use with grep. This way we only need one grep
  pat=${tmpDir}/pattern.${gens_ihour}.${fhr_beg}
  if [ -e ${pat} ]; then rm ${pat}; fi
  >${pat}
  for level in 10 50 100 200 250 300 400 500 700 850 925 1000 ; do
    echo "UGRD:$level mb" >> ${pat}
    echo "VGRD:$level mb" >> ${pat}
  done
  # Upper air
  echo "HGT:" >> ${pat}
  echo "TMP:" >> ${pat}
  echo "UGRD:10 m above ground" >> ${pat}
  echo "VGRD:10 m above ground" >> ${pat}
  echo "RH:" >> ${pat}
  # Surface
  echo "TCDC:local level" >> ${pat}
  echo "APCP:" >> ${pat}
  echo "WEASD:" >> ${pat}
  echo "SNOD:" >> ${pat}
  echo "PRMSL:" >> ${pat}
  echo "CAPE:atmos col" >> ${pat}

  for ihour in $gens_ihour ; do
    origin=$COMINcmce/cmce.$vday/$ihour/pgrb2ap5
    mbr=1
    while [ $mbr -le $total ] ; do
      mb=$mbr
      typeset -Z2 mb
      nfhrs=$fhr_beg
      while [ $nfhrs -le $fhr_end ] ; do
        h3=$nfhrs
        typeset -Z3 h3
        cmce=$origin/cmc_gep${mb}.t${ihour}z.pgrb2a.0p50.f${h3}
        if [ ! -s $cmce ]; then
          echo "WARNING: $cmce is not available"
          if [ $SENDMAIL = YES ]; then
            export subject="CMCE Member ${mb} F${h3} Data Missing for EVS ${COMPONENT}"
            echo "Warning: No CMCE Member ${mb} F${h3} available for ${vday}${ihour}" > mailmsg
            echo "Missing file is $cmce" >> mailmsg
            echo "Job ID: $jobid" >> mailmsg
            cat mailmsg | mail -s "$subject" $MAILTO
          fi
        else
	  grabcmce=${tmpDir}/grabcmce.${ihour}.${mb}.${h3}
	  $WGRIB2 $cmce | grep --file=${pat} | $WGRIB2 -i $cmce -grib ${grabcmce}

          # Use WGRIB2 to reverse N-S grid direction and convert 0.5x0.5 deg to 1x1 deg
          $WGRIB2 ${grabcmce} -set_grib_type same -new_grid_winds earth -new_grid ncep grid 003 $WORKtask/cmce.ens${mb}.t${ihour}z.grid3.f${h3}.grib2
          if [ $SENDCOM = "YES" ] ; then
            if [ -s $WORKtask/cmce.ens${mb}.t${ihour}z.grid3.f${h3}.grib2 ]; then
              cp -v $WORKtask/cmce.ens${mb}.t${ihour}z.grid3.f${h3}.grib2 $COMOUTcmce/cmce.ens${mb}.t${ihour}z.grid3.f${h3}.grib2
            fi
          fi
        fi 
        nfhrs=`expr $nfhrs + 12`
      done # forecast hour

      for h3 in $(seq --format=%03g $fhr_beg 12 $fhr_end ); do
        if [ -f ${tmpDir}/grabcmce.${ihour}.${mb}.${h3} ]; then
          rm ${tmpDir}/grabcmce.${ihour}.${mb}.${h3}
        fi
      done

      mbr=`expr $mbr + 1`
    done # member
  done # ihour

  if [ -f ${pat} ]; then
    rm ${pat}
  fi
fi

############################################
# Get ECME members
# NOTE: all files are in ECMWF GRIB1 format
############################################
if [ $modnam = ecme ] ; then
  echo "getting ECMWF ensemble member files ...."
  tmpDir=$WORKtask/ecmetmp
  mkdir -p ${tmpDir}
  # Combined surface + upper-air pattern for E1E -> grid4
  pat_atmos=${tmpDir}/pattern.atmos.${ihour}
  printf '%s\n' ':10U:' ':10V:' ':2T:' ':TCC:' ':MSL:' ':2D:' > ${pat_atmos}
  for var in ':U:kpds5=131:kpds6=100' ':V:kpds5=132:kpds6=100' ':GH:kpds5=156:kpds6=100' ':T:kpds5=130:kpds6=100' ':R:kpds5=157:kpds6=100' ; do
    for level in 50 100 200 300 400 500 700 850 925 1000 ; do
      echo "${var}:kpds7=${level}" >> ${pat_atmos}
    done
  done
  # Combined APCP + Snow pattern for E1E -> grid4_apcp
  pat_apcp=${tmpDir}/pattern.apcp.${ihour}
  printf '%s\n' ':TP:' ':SF:' > ${pat_apcp}

  yyyymmdd=$vday
  mm=${vday:4:2}
  dd=${vday:6:2}
  for ihour in $gens_ihour ; do
      ymdh=${yyyymmdd}${ihour}
      imdh=${mm}${dd}${ihour}
      hourinc=$fhr_beg
      while [ ${hourinc} -le ${fhr_end} ] ; do
        vymdh=$(${NDATE} ${hourinc} ${ymdh})
        vmdh=${vymdh:4:6}
        h3=${hourinc}
        typeset -Z3 h3
        
        # Single-pass E1E inventory -> extract atmos + apcp subsets for 50 mbrs
        E1E=${DCOMINecmwf}/$yyyymmdd/wgrbbul/ecmwf/E1E${imdh}00${vmdh}00${ECMWF_FILE_EXT}
        if [ ! -s $E1E ] ; then
          echo "WARNING: $E1E is not available"
          if [ "$SENDMAIL" = "YES" ] ; then
            export subject="ECME Data Missing for EVS ${COMPONENT}"
            echo "Warning: No ECME data for ${ymdh}" > mailmsg
            echo "Missing files are in $E1E" >> mailmsg
            echo "Job ID: $jobid" >> mailmsg
            cat mailmsg | mail -s "$subject" $MAILTO
          fi
        else
          inv_e1e=${tmpDir}/E1E.${hourinc}.inv
          $WGRIB $E1E > ${inv_e1e}
          grep -F -f ${pat_atmos} ${inv_e1e} | $WGRIB -i -grib $E1E -o ${tmpDir}/E1E_atmos.${hourinc}
          grep -F -f ${pat_apcp}  ${inv_e1e} | $WGRIB -i -grib $E1E -o ${tmpDir}/E1E_apcp.${hourinc}
          chmod 640 ${tmpDir}/E1E_atmos.${hourinc} ${tmpDir}/E1E_apcp.${hourinc}
          chgrp rstprod ${tmpDir}/E1E_atmos.${hourinc} ${tmpDir}/E1E_apcp.${hourinc}

          # Cache subset inventories once instead of re-scanning 50x per file
          $WGRIB ${tmpDir}/E1E_atmos.${hourinc} > ${tmpDir}/E1E_atmos.${hourinc}.inv
          $WGRIB ${tmpDir}/E1E_apcp.${hourinc}  > ${tmpDir}/E1E_apcp.${hourinc}.inv

          mbr=1
          while [ ${mbr} -le 50 ] ; do
            m2=$mbr
            typeset -Z2 m2

            out_atmos=$WORKtask/ecme.ens${m2}.t${ihour}z.grid4.f${h3}.grib1
            out_apcp=$WORKtask/ecme.ens${m2}.t${ihour}z.grid4_apcp.f${h3}.grib1

            grep -F "forecast ${mbr}:" ${tmpDir}/E1E_atmos.${hourinc}.inv | $WGRIB -i -grib ${tmpDir}/E1E_atmos.${hourinc} -o ${out_atmos}
            grep -F "forecast ${mbr}:" ${tmpDir}/E1E_apcp.${hourinc}.inv  | $WGRIB -i -grib ${tmpDir}/E1E_apcp.${hourinc}  -o ${out_apcp}
            chmod 640 ${out_atmos} ${out_apcp}
            chgrp rstprod ${out_atmos} ${out_apcp}

            if [ "$SENDCOM" = "YES" ] ; then
              if [ -s ${out_atmos} ] ; then
                cp -v ${out_atmos} $COMOUTecme/ecme.ens${m2}.t${ihour}z.grid4.f${h3}.grib1
                chmod 640 $COMOUTecme/ecme.ens${m2}.t${ihour}z.grid4.f${h3}.grib1
                chgrp rstprod $COMOUTecme/ecme.ens${m2}.t${ihour}z.grid4.f${h3}.grib1
              fi
              if [ -s ${out_apcp} ] ; then
                cp -v ${out_apcp} $COMOUTecme/ecme.ens${m2}.t${ihour}z.grid4_apcp.f${h3}.grib1
                chmod 640 $COMOUTecme/ecme.ens${m2}.t${ihour}z.grid4_apcp.f${h3}.grib1
                chgrp rstprod $COMOUTecme/ecme.ens${m2}.t${ihour}z.grid4_apcp.f${h3}.grib1
              fi
            fi
            mbr=$((mbr + 1))
          done
        fi
        hourinc=$((hourinc + 12))
      done
  done 
fi

#############################################################
# Run GDAS prepbufr files through PB2NC
#############################################################
if [ $modnam = prepbufr ] ; then
   > run_pb2nc.sh
   for ihour in 00 06 12 18 ; do
      > run_pb2nc.${ihour}.sh
      echo "export bufrpath=$WORKtask" >> run_pb2nc.${ihour}.sh
      echo "export output_base=$WORKtask/pb2nc" >> run_pb2nc.${ihour}.sh
      echo "export vbeg=${ihour}" >> run_pb2nc.${ihour}.sh
      echo "export vend=${ihour}" >> run_pb2nc.${ihour}.sh
      if [ -s $COMINobsproc/gdas.${vday}/${ihour}/atmos/gdas.t${ihour}z.prepbufr ] ; then
        # Split the prepbufr data file by message types to reduce walltime
	echo "mkdir -p $WORKtask/prepbufr.${vday}" >> run_pb2nc.${ihour}.sh
        echo ">$WORKtask/prepbufr.${vday}/gdas.t${ihour}z.prepbufr" >> run_pb2nc.${ihour}.sh
	echo "split_by_subset $COMINobsproc/gdas.${vday}/${ihour}/atmos/gdas.t${ihour}z.prepbufr" >> run_pb2nc.${ihour}.sh
	echo "cat $WORKtask/ADPUPA $WORKtask/ADPSFC $WORKtask/SFCSHP >> $WORKtask/prepbufr.${vday}/gdas.t${ihour}z.prepbufr" >> run_pb2nc.${ihour}.sh
      	echo "${METPLUS_PATH}/ush/run_metplus.py -c ${PARMevs}/metplus_config/machine.conf -c ${GRID2OBS_CONF}/Pb2nc_obsGFS_Prepbufr.conf" >> run_pb2nc.${ihour}.sh  
        echo "${METPLUS_PATH}/ush/run_metplus.py -c ${PARMevs}/metplus_config/machine.conf -c ${GRID2OBS_CONF}/Pb2nc_obsGFS_Prepbufr_Profile.conf" >> run_pb2nc.${ihour}.sh  
      else
        echo "WARNING: $COMINobsproc/gdas.${vday}/${ihour}/atmos/gdas.t${ihour}z.prepbufr is not available"
	if [ $SENDMAIL = YES ]; then
          export subject="Prepbufr Data Missing for EVS ${COMPONENT}"
          echo "Warning: No prepbufr analysis available for ${vday}${ihour}" > mailmsg
          echo "Missing file is $COMINobsproc/gdas.${vday}/${ihour}/atmos/gdas.t${ihour}z.prepbufr"  >> mailmsg
          echo "Job ID: $jobid" >> mailmsg
          cat mailmsg | mail -s "$subject" $MAILTO
	fi
      fi 
      chmod +x run_pb2nc.${ihour}.sh
      echo "$WORKtask/run_pb2nc.${ihour}.sh" >> run_pb2nc.sh
   done
   echo "for FILE in $WORKtask/pb2nc/prepbufr_nc/*.nc ; do" >> run_pb2nc.sh
   echo "  if [ -s \$FILE ]; then" >> run_pb2nc.sh
   echo "      chmod 640 $WORKtask/pb2nc/prepbufr_nc/*prepbufr*.nc" >> run_pb2nc.sh
   echo "      chgrp rstprod $WORKtask/pb2nc/prepbufr_nc/*prepbufr*.nc" >> run_pb2nc.sh
   echo "      cp -v \$FILE $COMOUTgefs" >> run_pb2nc.sh
   echo "      chmod 640 $COMOUTgefs/*prepbufr*.nc" >> run_pb2nc.sh
   echo "      chgrp rstprod $COMOUTgefs/*prepbufr*.nc" >> run_pb2nc.sh
   echo "  fi" >> run_pb2nc.sh
   echo "done" >> run_pb2nc.sh
   chmod +x run_pb2nc.sh
   $WORKtask/run_pb2nc.sh
fi

############################################################
# Get CCPA 6 hour accumulation and run PCPCombine to get
#         24 hour accumulation
############################################################
if [ $modnam = ccpa ] ; then
  day1=$($NDATE -24 ${vday}12)
  export vday_1=${day1:0:8}
  for ihour in 00 06 12 18 ; do
    if [ -s $COMINccpa/ccpa.${vday}/$ihour/ccpa.t${ihour}z.06h.1p0.conus.gb2 ] ; then
      $WGRIB2 $COMINccpa/ccpa.${vday}/$ihour/ccpa.t${ihour}z.06h.1p0.conus.gb2 -set_grib_type same -new_grid_winds earth -new_grid ncep grid 003 $WORKtask/ccpa.t${ihour}z.grid3.06h.f00.grib2
      if [ $SENDCOM = "YES" ] ; then
        if [ -s $WORKtask/ccpa.t${ihour}z.grid3.06h.f00.grib2 ]; then
          cp -v $WORKtask/ccpa.t${ihour}z.grid3.06h.f00.grib2 ${COMOUTgefs}/ccpa.t${ihour}z.grid3.06h.f00.grib2
        fi
      fi
    else
      echo "WARNING: $COMINccpa/ccpa.${vday}/$ihour/ccpa.t${ihour}z.06h.1p0.conus.gb2 is not available" 
      if [ $SENDMAIL = YES ]; then
        export subject="CCPA Data Missing for EVS ${COMPONENT}"
        echo "Warning: No CCPA analysis available for ${vday}${ihour}" > mailmsg
        echo "Missing file is $COMINccpa/ccpa.${vday}/$ihour/ccpa.t${ihour}z.06h.1p0.conus.gb2"  >> mailmsg
        echo "Job ID: $jobid" >> mailmsg
        cat mailmsg | mail -s "$subject" $MAILTO
      fi
    fi 
  done
  export output_base=${WORKtask}/precip
  export ccpa24=${WORKtask}/ccpa24
  mkdir -p $ccpa24
  for ihour in 12 ; do
    nccpa_file=1
    while [ $nccpa_file -le 4 ]; do
      if [ $nccpa_file -eq 1 ]; then
        source_ccpa_file=${COMIN}/$STEP/${COMPONENT}/atmos.${vday}/gefs/ccpa.t12z.grid3.06h.f00.grib2
      elif [ $nccpa_file -eq 2 ]; then
        source_ccpa_file=${COMIN}/$STEP/${COMPONENT}/atmos.${vday}/gefs/ccpa.t06z.grid3.06h.f00.grib2
      elif [ $nccpa_file -eq 3 ]; then
        source_ccpa_file=${COMIN}/$STEP/${COMPONENT}/atmos.${vday}/gefs/ccpa.t00z.grid3.06h.f00.grib2
      elif [ $nccpa_file -eq 4 ]; then
        source_ccpa_file=${COMIN}/$STEP/${COMPONENT}/atmos.${vday_1}/gefs/ccpa.t18z.grid3.06h.f00.grib2
      fi
      if [ -s $source_ccpa_file ]; then
        cp -v $source_ccpa_file ${WORKtask}/ccpa24/ccpa${nccpa_file}
      else
        echo "WARNING: $source_ccpa_file is not available"
        if [ $SENDMAIL = YES ]; then
          export subject="06h CCPA Data Missing for 24h CCPA generation"
          echo "Warning: A 06h CCPA file is missing for 24h CCPA generation at ${vday}${ihour}" > mailmsg
          echo "Missing file is $source_ccpa_file" >> mailmsg
          echo "Job ID: $jobid" >> mailmsg
          cat mailmsg | mail -s "$subject" $MAILTO
        fi
      fi
      nccpa_file=`expr $nccpa_file + 1`
    done

    if [ -s ${WORKtask}/ccpa24/ccpa1 ] && [ -s ${WORKtask}/ccpa24/ccpa2 ] && [ -s ${WORKtask}/ccpa24/ccpa3 ] && [ -s ${WORKtask}/ccpa24/ccpa4 ] ; then
      ${METPLUS_PATH}/ush/run_metplus.py -c ${PARMevs}/metplus_config/machine.conf -c ${CONF_PREP}/PcpCombine_obsCCPA24h.conf
      if [ $SENDCOM = "YES" ] ; then
        if [ -s $output_base/ccpa.t12z.grid3.24h.f00.nc ]; then
          cp -v $output_base/ccpa.t12z.grid3.24h.f00.nc $COMOUTgefs/.
        fi
      fi
    fi  
  done
fi

############################################
# Get GEFS members APCP 6 hour accumulation
############################################
if [ $modnam = gefs_apcp06h ] ; then
   for ihour in $gens_ihour ; do
     for mb in 01 02 03 04 05 06 07 08 09 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 ; do
       typeset -Z3 hhh
       fhr=06
       while [ $fhr -le 384 ] ; do
         hhh=$fhr
         if [ -s $COMINgefs/gefs.$vday/$ihour/atmos/pgrb2ap5/gep${mb}.t${ihour}z.pgrb2a.0p50.f${hhh} ] ; then
           gefs=$COMINgefs/gefs.$vday/$ihour/atmos/pgrb2ap5/gep${mb}.t${ihour}z.pgrb2a.0p50.f${hhh}
           $WGRIB2 -match "APCP" $gefs | $WGRIB2 -i $gefs -grib $WORKtask/gefs.ens${mb}.t${ihour}z.grid4.06h.f${hhh}.grib2
           $WGRIB2 $WORKtask/gefs.ens${mb}.t${ihour}z.grid4.06h.f${hhh}.grib2 -set_grib_type same -new_grid_winds earth -new_grid ncep grid 003 $WORKtask/gefs.ens${mb}.t${ihour}z.grid3.06h.f${hhh}.grib2 
         else
           echo "WARNING: $COMINgefs/gefs.$vday/$ihour/atmos/pgrb2ap5/gep${mb}.t${ihour}z.pgrb2a.0p50.f${hhh} does not exist. Use $COMOUTgefs/gefs.ens${mb}.t${ihour}z.grid3.f${hhh}.grib2 instead"
           gefs=$COMOUTgefs/gefs.ens${mb}.t${ihour}z.grid3.f${hhh}.grib2
           if [ -s $gefs ]; then
             $WGRIB2 -match "APCP" $gefs | $WGRIB2 -i $gefs -grib $WORKtask/gefs.ens${mb}.t${ihour}z.grid3.06h.f${hhh}.grib2
           else
             echo "WARNING: $gefs does not exist"
           fi
         fi
         if [ $SENDCOM = "YES" ] ; then
           if [ -s $WORKtask/gefs.ens${mb}.t${ihour}z.grid3.06h.f${hhh}.grib2 ]; then
             cp -v $WORKtask/gefs.ens${mb}.t${ihour}z.grid3.06h.f${hhh}.grib2 $COMOUTgefs/gefs.ens${mb}.t${ihour}z.grid3.06h.f${hhh}.grib2
           fi
         fi
         fhr=$((fhr+6))
       done
     done
   done
fi

################################################################
# Get GEFS members APCP 24 hour accumulation through PcpCombine
################################################################
if [ $modnam = gefs_apcp24h ] ; then
    export output_base=${WORKtask}/precip/gefs_apcp24h
    export model=gefs
    export modelpath=$COMOUTgefs
    export ihour
    export mb
    export lead
    for ihour in $gens_ihour ; do
      if [ $ihour = 00 ]; then
        lead_chk_list="036 060 084 108 132 156 180 204 228 252 276 300 324 348 372"
      elif [ $ihour = 12 ]; then
        lead_chk_list="024 048 072 096 120 144 168 192 216 240 264 288 312 336 360 384"
      fi
      for mb in 01 02 03 04 05 06 07 08 09 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 ; do
        typeset -a lead_arr
        for lead_chk in $lead_chk_list; do
          file1=gefs.ens${mb}.t${ihour}z.grid3.f${lead_chk}.grib2
          if [ $lead_chk -ge 108 ]; then
             file2=gefs.ens${mb}.t${ihour}z.grid3.f$(printf '%03d' $((lead_chk-6))).grib2
             file3=gefs.ens${mb}.t${ihour}z.grid3.f$(printf '%03d' $((lead_chk-12))).grib2
             file4=gefs.ens${mb}.t${ihour}z.grid3.f$(printf '%03d' $((lead_chk-18))).grib2
          else
             strip_lead_chk=$(echo $lead_chk | sed 's/^0*//')
             file2=gefs.ens${mb}.t${ihour}z.grid3.f$(printf '%03d' $((strip_lead_chk-6))).grib2
             file3=gefs.ens${mb}.t${ihour}z.grid3.f$(printf '%03d' $((strip_lead_chk-12))).grib2
             file4=gefs.ens${mb}.t${ihour}z.grid3.f$(printf '%03d' $((strip_lead_chk-18))).grib2
          fi 
          if [ -s $COMOUTgefs/$file1 -a\
               -s $COMOUTgefs/$file2 -a\
               -s $COMOUTgefs/$file3 -a\
               -s $COMOUTgefs/$file4 ] ; then	
             lead_arr[${#lead_arr[*]}+1]=${lead_chk}
          else
             echo "WARNING: $COMOUTgefs/gefs.ens${mb}.t${ihour}z.grid3.f*.grib2 does not exist"
	  fi
        done
        lead=$(echo $(echo ${lead_arr[@]}) | tr ' ' ',')
        if [ ! -z $lead ]; then
          ${METPLUS_PATH}/ush/run_metplus.py -c ${PARMevs}/metplus_config/machine.conf -c ${CONF_PREP}/PcpCombine_fcstGEFS_APCP24h.conf
        fi  
        unset lead_arr
      done
    done

    if [ $SENDCOM = "YES" ] ; then
      for FILE in ${output_base}/*.nc ; do
        if [ -s $FILE ]; then
          cp -v $FILE $COMOUTgefs/.
        fi
      done
    fi
fi

############################################
# Get CMCE members APCP 6 hour accumulation
############################################
if [ $modnam = cmce_apcp06h ] ; then
   for ihour in $gens_ihour ; do
     for mb in 01 02 03 04 05 06 07 08 09 10 11 12 13 14 15 16 17 18 19 20 ; do
       typeset -Z3 hhh
       fhr=06
       while [ $fhr -le 384 ] ; do
         hhh=$fhr
         cmce=$COMINcmce/cmce.$vday/$ihour/pgrb2ap5/cmc_gep${mb}.t${ihour}z.pgrb2a.0p50.f${hhh}
         if [ -s $cmce ]; then
           $WGRIB2 -match "APCP" $cmce | $WGRIB2 -i $cmce -grib $WORKtask/cmce.ens${mb}.t${ihour}z.grid4.06h.f${hhh}.grib2
	   $WGRIB2 $WORKtask/cmce.ens${mb}.t${ihour}z.grid4.06h.f${hhh}.grib2 -set_grib_type same -new_grid_winds earth -new_grid ncep grid 003 $WORKtask/cmce.ens${mb}.t${ihour}z.grid3.06h.f${hhh}.grib2
           if [ $SENDCOM = "YES" ] ; then
             if [ -s $WORKtask/cmce.ens${mb}.t${ihour}z.grid3.06h.f${hhh}.grib2 ]; then  
               cp -v $WORKtask/cmce.ens${mb}.t${ihour}z.grid3.06h.f${hhh}.grib2 $COMOUTcmce/cmce.ens${mb}.t${ihour}z.grid3.06h.f${hhh}.grib2
             fi
           fi
         else
           echo "WARNING: $cmce does not exist"
         fi
         fhr=$((fhr+6))
       done
     done
   done
fi

################################################################
# Get CMCE members APCP 24 hour accumulation through PcpCombine
################################################################
if [ $modnam = cmce_apcp24h ] ; then
    export output_base=${WORKtask}/precip/cmce_apcp24h
    export model=cmce
    export modelpath=$COMOUTcmce
    export lead 
    export ihour
    export mb
    for ihour in $gens_ihour ; do
      if [ $ihour = 00 ]; then
        lead_chk_list="036 060 084 108 132 156 180 204 228 252 276 300 324 348 372"
      elif [ $ihour = 12 ]; then
        lead_chk_list="024 048 072 096 120 144 168 192 216 240 264 288 312 336 360 384"
      fi
      for mb in 01 02 03 04 05 06 07 08 09 10 11 12 13 14 15 16 17 18 19 20 ; do
         typeset -a lead_arr
         for lead_chk in $lead_chk_list; do
           file1=cmce.ens${mb}.t${ihour}z.grid3.06h.f${lead_chk}.grib2
           if [ $lead_chk -ge 108 ]; then
             file2=cmce.ens${mb}.t${ihour}z.grid3.06h.f$(printf '%03d' $((lead_chk-6))).grib2
             file3=cmce.ens${mb}.t${ihour}z.grid3.06h.f$(printf '%03d' $((lead_chk-12))).grib2
             file4=cmce.ens${mb}.t${ihour}z.grid3.06h.f$(printf '%03d' $((lead_chk-18))).grib2
           else
             strip_lead_chk=$(echo $lead_chk | sed 's/^0*//')
             file2=cmce.ens${mb}.t${ihour}z.grid3.06h.f$(printf '%03d' $((strip_lead_chk-6))).grib2
             file3=cmce.ens${mb}.t${ihour}z.grid3.06h.f$(printf '%03d' $((strip_lead_chk-12))).grib2
             file4=cmce.ens${mb}.t${ihour}z.grid3.06h.f$(printf '%03d' $((strip_lead_chk-18))).grib2
           fi 
           if [ -s $COMOUTcmce/$file1 -a\
                -s $COMOUTcmce/$file2 -a\
                -s $COMOUTcmce/$file3 -a\
                -s $COMOUTcmce/$file4 ] ; then
             lead_arr[${#lead_arr[*]}+1]=${lead_chk}
           else
             echo "WARNING: $COMOUTcmce/cmce.ens${mb}.t${ihour}z.grid3.06h.f*.grib2 does not exist"
	   fi
         done
         lead=$(echo $(echo ${lead_arr[@]}) | tr ' ' ',')
         if [ ! -z $lead ]; then
           ${METPLUS_PATH}/ush/run_metplus.py -c ${PARMevs}/metplus_config/machine.conf -c ${CONF_PREP}/PcpCombine_fcstCMCE_APCP24h.conf
         fi  
         unset lead_arr
      done
    done
    if [ $SENDCOM = "YES" ] ; then
      for FILE in ${output_base}/*.nc ; do
        if [ -s $FILE ]; then  
          cp -v $FILE $COMOUTcmce/.
        fi
      done
    fi
fi

############################################
# Get CMCE members APCP 6 hour accumulation
############################################
if [ $modnam = cmce_apcp06h ] ; then
   for ihour in $gens_ihour ; do
     for mb in 01 02 03 04 05 06 07 08 09 10 11 12 13 14 15 16 17 18 19 20 ; do
       typeset -Z3 hhh
       fhr=$fhr_beg
       while [ $fhr -le $fhr_end ] ; do
         hhh=$fhr
         cmce=$COMINcmce/cmce.$vday/$ihour/pgrb2ap5/cmc_gep${mb}.t${ihour}z.pgrb2a.0p50.f${hhh}
         if [ -s $cmce ]; then
           $WGRIB2 -match "APCP" $cmce | $WGRIB2 -i $cmce -grib $WORKtask/cmce.ens${mb}.t${ihour}z.grid4.06h.f${hhh}.grib2
	   $WGRIB2 $WORKtask/cmce.ens${mb}.t${ihour}z.grid4.06h.f${hhh}.grib2 -set_grib_type same -new_grid_winds earth -new_grid ncep grid 003 $WORKtask/cmce.ens${mb}.t${ihour}z.grid3.06h.f${hhh}.grib2
           if [ $SENDCOM="YES" ] ; then
             if [ -s $WORKtask/cmce.ens${mb}.t${ihour}z.grid3.06h.f${hhh}.grib2 ]; then
               cp -v $WORKtask/cmce.ens${mb}.t${ihour}z.grid3.06h.f${hhh}.grib2 $COMOUTcmce/cmce.ens${mb}.t${ihour}z.grid3.06h.f${hhh}.grib2
             fi
           fi
         else
           echo "WARNING: $cmce does not exist"
         fi
         fhr=$((fhr+6))
       done
     done
   done
fi

################################################################
# Get ECME members APCP 24 hour accumulation through PcpCombine
################################################################
if [ $modnam = ecme_apcp24h ] ; then
  export lead
  export ihour
  export mb
  export modelpath=$COMOUTecme
  for ihour in $gens_ihour ; do
     if [ $ihour = 00 ]; then
       lead_chk_list="036 060 084 108 132 156 180 204 228 252 276 300 324 348 372"
     elif [ $ihour = 12 ]; then
       lead_chk_list="024 048 072 096 120 144 168 192 216 240 264 288 312 336 360"
     fi
     export output_base=${WORKtask}/precip/ecme_apcp24h.${ihour}
     for mb in 01 02 03 04 05 06 07 08 09 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31 32 33 34 35 36 37 38 39 40 41 42 43 44 45 46 47 48 49 50 ; do
       typeset -a lead_arr
       for lead_chk in $lead_chk_list; do
         file1=ecme.ens${mb}.t${ihour}z.grid4_apcp.f${lead_chk}.grib1
         if [ $lead_chk -ge 108 ]; then
           file2=ecme.ens${mb}.t${ihour}z.grid4_apcp.f$(printf '%03d' $((lead_chk-24))).grib1
         else
           strip_lead_chk=$(echo $lead_chk | sed 's/^0*//')
           file2=ecme.ens${mb}.t${ihour}z.grid4_apcp.f$(printf '%03d' $((strip_lead_chk-24))).grib1
         fi
         if [ -s $COMOUTecme/$file1 -a -s $COMOUTecme/$file2 ] ; then
           lead_arr[${#lead_arr[*]}+1]=${lead_chk} 
         else
           echo "WARNING: $COMOUTecme/ecme.ens${mb}.t${ihour}z.grid4_apcp.f*.grib1 does not exist"
         fi
       done
       lead=$(echo $(echo ${lead_arr[@]}) | tr ' ' ',')
       if [ ! -z $lead ]; then
         ${METPLUS_PATH}/ush/run_metplus.py -c ${PARMevs}/metplus_config/machine.conf -c ${CONF_PREP}/PcpCombine_fcstECME_APCP24h.conf
       fi   
       unset lead_arr
     done
     if [ $SENDCOM = "YES" ] ; then
       for FILE in ${output_base}/*.nc ; do
         if [ -s $FILE ]; then
           cp -v $FILE $COMOUTecme/.
         fi
       done
     fi
  done
fi

############################################################
# Get 24 hour NOHRSC snowfall data
############################################################
if [ $modnam = nohrsc24h ] ; then
  for ihour in 00 12 ; do
    snowfall=$DCOMINnohrsc/${vday}/wgrbbul/nohrsc_snowfall/sfav2_CONUS_24h_${vday}${ihour}_grid184.grb2
    if [ -s $snowfall ] ; then
      cp -v $snowfall $WORKtask/nohrsc.t${ihour}z.grid184.grb2
      if [ $SENDCOM = "YES" ] ; then
        if [ -s $WORKtask/nohrsc.t${ihour}z.grid184.grb2 ]; then
          cp -v $WORKtask/nohrsc.t${ihour}z.grid184.grb2 $COMOUTgefs/nohrsc.t${ihour}z.grid184.grb2
        fi
      fi
    else
      echo "WARNING: $snowfall is not available"
      if [ $SENDMAIL = YES ]; then
        export subject="NOHRSC Data Missing for EVS ${COMPONENT}"
        echo "Warning: No NOHRSC analysis available for ${vday}${ihour}" > mailmsg
        echo "Missing file is $snowfall" >> mailmsg
        echo "Job ID: $jobid" >> mailmsg
        cat mailmsg | mail -s "$subject" $MAILTO
      fi
    fi
  done
fi

################################################################################
# Get GFS members WEASD & SNOD 24 hour snowfall accumulation through PcpCombine
################################################################################
if [ $modnam = gefs_snow24h ] ; then
   export output_base=${WORKtask}/snow/gefs_snow24h.${gens_ihour}
   export lead
   export ihour
   export mb
   export model=gefs
   export modelpath=$COMOUTgefs
   export snow
   for ihour in $gens_ihour ; do
     if [ $ihour = 00 ]; then
       lead_chk_list="036 060 084 108 132 156 180 204 228 252 276 300 324 348 372" 
     elif [ $ihour = 12 ]; then
       lead_chk_list="024 048 072 096 120 144 168 192 216 240 264 288 312 336 360 384"
     fi
     for mb in 01 02 03 04 05 06 07 08 09 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 ; do
       typeset -a lead_arr
       for lead_chk in $lead_chk_list; do
         file1=gefs.ens${mb}.t${ihour}z.grid3.f${lead_chk}.grib2
         if [ $lead_chk -ge 108 ]; then
           file2=gefs.ens${mb}.t${ihour}z.grid3.f$(printf '%03d' $((lead_chk-24))).grib2
         else
           strip_lead_chk=$(echo $lead_chk | sed 's/^0*//')
           file2=gefs.ens${mb}.t${ihour}z.grid3.f$(printf '%03d' $((strip_lead_chk-24))).grib2
         fi              
         if [ -s $COMOUTgefs/$file1 -a -s $COMOUTgefs/$file2 ] ; then    
           lead_arr[${#lead_arr[*]}+1]=${lead_chk}
         else
           echo "WARNING: $COMOUTgefs/gefs.ens${mb}.t${ihour}z.grid3.f*.grib2 does not exist"
         fi
       done
       lead=$(echo $(echo ${lead_arr[@]}) | tr ' ' ',')
       if [ ! -z $lead ]; then
         for snow in WEASD SNOD ; do
           ${METPLUS_PATH}/ush/run_metplus.py -c ${PARMevs}/metplus_config/machine.conf -c ${CONF_PREP}/PcpCombine_fcstGEFS_SNOW24h.conf  
         done
       fi
       unset lead_arr
     done
     if [ $SENDCOM = "YES" ] ; then
       for FILE in $output_base/*.nc ; do
         if [ -s $FILE ]; then 
           cp -v $FILE $COMOUTgefs/.
         fi
       done
     fi
   done
fi

#################################################################################
# Get CMCE members WEASD & SNOD 24 hour snowfall accumulation through PcpCombine
#################################################################################
if [ $modnam = cmce_snow24h ] ; then
  export output_base=${WORKtask}/snow/cmce_snow24h.${gens_ihour}
  export ihour
  export mb
  export model=cmce
  export modelpath=$COMOUTcmce
  export snow
  export lead
  for ihour in $gens_ihour ; do
     if [ $ihour = 00 ]; then
       lead_chk_list="036 060 084 108 132 156 180 204 228 252 276 300 324 348 372"
     elif [ $ihour = 12 ]; then
       lead_chk_list="024 048 072 096 120 144 168 192 216 240 264 288 312 336 360 384"
     fi
     for mb in 01 02 03 04 05 06 07 08 09 10 11 12 13 14 15 16 17 18 19 20 ; do
       typeset -a lead_arr
       for lead_chk in $lead_chk_list; do
         file1=cmce.ens${mb}.t${ihour}z.grid3.f${lead_chk}.grib2
         if [ $lead_chk -ge 108 ]; then
           file2=cmce.ens${mb}.t${ihour}z.grid3.f$(printf '%03d' $((lead_chk-24))).grib2
         else
           strip_lead_chk=$(echo $lead_chk | sed 's/^0*//')
           file2=cmce.ens${mb}.t${ihour}z.grid3.f$(printf '%03d' $((strip_lead_chk-24))).grib2
         fi
         if [ -s $COMOUTcmce/$file1 -a -s $COMOUTcmce/$file2 ] ; then
           lead_arr[${#lead_arr[*]}+1]=${lead_chk}
         else
           echo "WARNING: $COMOUTcmce/cmce.ens${mb}.t${ihour}z.grid3.f*.grib2 does not exist"
         fi
       done
       lead=$(echo $(echo ${lead_arr[@]}) | tr ' ' ',')
       if [ ! -z $lead ]; then
         for snow in WEASD SNOD ; do
           ${METPLUS_PATH}/ush/run_metplus.py -c ${PARMevs}/metplus_config/machine.conf -c ${CONF_PREP}/PcpCombine_fcstGEFS_SNOW24h.conf  
         done
       fi
       unset lead_arr
     done
     if [ $SENDCOM = "YES" ] ; then
       for FILE in $output_base/*.nc ; do
         if [ -s $FILE ]; then
           cp -v $FILE $COMOUTcmce/.
         fi
       done
     fi     
  done
fi

####################################################################
# Get ECME members 24 hour snowfall accumulation through PcpCombine
####################################################################
if [ $modnam = ecme_snow24h ] ; then
   export ihour
   export mb
   export model=ecme
   export modelpath=$COMOUTecme
   export lead
   for ihour in $gens_ihour ; do
     if [ $ihour = 00 ]; then
       lead_chk_list="036 060 084 108 132 156 180 204 228 252 276 300 324 348 372"
     elif [ $ihour = 12 ]; then
       lead_chk_list="024 048 072 096 120 144 168 192 216 240 264 288 312 336 360"
     fi
     export output_base=${WORKtask}/snow/ecme_snow24h.${ihour}
     for mb in 01 02 03 04 05 06 07 08 09 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31 32 33 34 35 36 37 38 39 40 41 42 43 44 45 46 47 48 49 50 ; do
       typeset -a lead_arr
       for lead_chk in $lead_chk_list; do
         file1=ecme.ens${mb}.t${ihour}z.grid4_apcp.f${lead_chk}.grib1
         if [ $lead_chk -ge 108 ]; then
           file2=ecme.ens${mb}.t${ihour}z.grid4_apcp.f$(printf '%03d' $((lead_chk-24))).grib1
         else
           strip_lead_chk=$(echo $lead_chk | sed 's/^0*//')
           file2=ecme.ens${mb}.t${ihour}z.grid4_apcp.f$(printf '%03d' $((strip_lead_chk-24))).grib1
         fi
         if [ -s $COMOUTecme/$file1 -a -s $COMOUTecme/$file2 ] ; then
           lead_arr[${#lead_arr[*]}+1]=${lead_chk}
         else
           echo "WARNING: $COMOUTecme/ecme.ens${mb}.t${ihour}z.grid4_apcp.f*.grib1 does not exist"
         fi
       done
       lead=$(echo $(echo ${lead_arr[@]}) | tr ' ' ',')
       if [ ! -z $lead ]; then
         ${METPLUS_PATH}/ush/run_metplus.py -c ${PARMevs}/metplus_config/machine.conf -c ${CONF_PREP}/PcpCombine_fcstECME_SNOW24h.conf
       fi  
       unset lead_arr
     done
     if [ $SENDCOM = "YES" ] ; then
       for FILE in $output_base/ecme*.nc ; do
         if [ -s $FILE ]; then
           cp -v $FILE $COMOUTecme
         fi
       done
     fi
   done
fi

#################################################################################
# Get GFS 00Z forecasts 500mb Geopotential Heights for headline score comparison
#################################################################################
if [ $modnam = gfs ] ; then
  for ihour in $gens_ihour ; do
    hhh=$fhr_beg
    while [ $hhh -le $fhr_end ]; do
      typeset -Z3 hhh
      gfs=$COMINgfs/gfs.$vday/${ihour}/atmos/gfs.t${ihour}z.pgrb2.1p00.f${hhh}
      if [ ! -s $gfs ]; then
        echo "WARNING: $gfs is not available"
        if [ $SENDMAIL = YES ]; then
          export subject="GFS F${hhh} Data Missing for EVS ${COMPONENT}"
          echo "Warning: No GFS F${hhh} available for ${vday}${ihour}" > mailmsg
          echo "Missing file is $gfs" >> mailmsg
          echo "Job ID: $jobid" >> mailmsg
          cat mailmsg | mail -s "$subject" $MAILTO
        fi
      else
        $WGRIB2 $gfs | grep "HGT:500 mb" | $WGRIB2 -i $gfs -grib $WORKtask/gfs.t${ihour}z.grid3.f${hhh}.grib2
        if [ $SENDCOM = "YES" ] ; then
          if [ -s $WORKtask/gfs.t${ihour}z.grid3.f${hhh}.grib2 ]; then
            cp -v $WORKtask/gfs.t${ihour}z.grid3.f${hhh}.grib2 $COMOUTgefs/gfs.t${ihour}z.grid3.f${hhh}.grib2
          fi
        fi
      fi
      hhh=$(expr $hhh + 24)
    done
  done
fi

############################################################
# Process OSI-SAF ice data (using Mallory's python scripts)
############################################################
if [ $modnam = osi_saf ] ; then
  INITDATEm1=$($NDATE -24 ${INITDATE}00 | cut -c1-8)
  osisaf_comout_file=${COMOUTosi_saf}/osi_saf.amsr3.${INITDATEm1}00to${INITDATE}00_G004.nc
  if [ -s $osisaf_comout_file ]; then
    echo "${osisaf_comout_file} exists"
  else
    osi_nh=$DCOMINosi_saf/$INITDATEm1/seaice/osisaf/ice_conc_nh_polstere-100_amsr3_${INITDATEm1}1200.nc
    osi_sh=$DCOMINosi_saf/$INITDATEm1/seaice/osisaf/ice_conc_sh_polstere-100_amsr3_${INITDATEm1}1200.nc
    if [ ! -s $osi_nh ]; then
      echo "WARNING: $osi_nh is not available" 
      if [ $SENDMAIL = YES ]; then
        export subject="OSI_SAF NH Data Missing for EVS ${COMPONENT}"
        echo "Warning: No OSI_SAF NH data available for ${INITDATE}" > mailmsg
        echo "Missing file is $osi_nh" >> mailmsg
        echo "Job ID: $jobid" >> mailmsg
        cat mailmsg | mail -s "$subject" $MAILTO
      fi 
    elif [ ! -s $osi_sh ]; then
      echo "WARNING: $osi_sh is not available" 
      export subject="OSI_SAF SH Data Missing for EVS ${COMPONENT}"
      echo "Warning: No OSI_SAF SH data available for ${INITDATE}" > mailmsg
      echo "Missing file is $osi_sh" >> mailmsg
      echo "Job ID: $jobid" >> mailmsg
      cat mailmsg | mail -s "$subject" $MAILTO
    else
      echo "OSI_SAF NH and SH datasets exist" 
      python ${USHevs}/global_ens/global_ens_sea_ice_prep.py
      if [ $SENDCOM = "YES" ] ; then
        for FILE in $WORKtask/atmos.${INITDATE}/osi_saf/*.nc ; do
          if [ -s $FILE ]; then
            cp -v $FILE $COMOUTosi_saf/.
          fi
        done
      fi    
    fi
  fi
fi

############################################################################
# Get GEFS members sea-ice concentration daily average through PcpCombine
# NOTE: Ice concentration starts from f000. There is amount of ice at
#       beginning. So, for f024 ice concentration, it should be averaged of
#       f000, f006, f012, f018, and f024. 
############################################################################
if [ $modnam = gefs_icec24h ] ; then
   export output_base=${WORKtask}/gefs_icec24h
   export model=gefs
   export modelpath=$COMOUTgefs
   export ihour
   export mb
   export accum=24
   export lead
   for ihour in 00 ; do
     for mb in 01 02 03 04 05 06 07 08 09 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 ; do
       typeset -a lead_arr
       for lead_chk in 024 048 072 096 120 144 168 192 216 240 264 288 312 336 360 384; do
         file1=gefs.ens${mb}.t${ihour}z.grid3.f${lead_chk}.grib2
         if [ $lead_chk -ge 108 ]; then
           file2=gefs.ens${mb}.t${ihour}z.grid3.f$(printf '%03d' $((lead_chk-6))).grib2
           file3=gefs.ens${mb}.t${ihour}z.grid3.f$(printf '%03d' $((lead_chk-12))).grib2
           file4=gefs.ens${mb}.t${ihour}z.grid3.f$(printf '%03d' $((lead_chk-18))).grib2
         else
           strip_lead_chk=$(echo $lead_chk | sed 's/^0*//')
           file2=gefs.ens${mb}.t${ihour}z.grid3.f$(printf '%03d' $((strip_lead_chk-6))).grib2
           file3=gefs.ens${mb}.t${ihour}z.grid3.f$(printf '%03d' $((strip_lead_chk-12))).grib2
           file4=gefs.ens${mb}.t${ihour}z.grid3.f$(printf '%03d' $((strip_lead_chk-18))).grib2
         fi
         if [ -s $COMOUTgefs/$file1 -a\
              -s $COMOUTgefs/$file2 -a\
              -s $COMOUTgefs/$file3 -a\
              -s $COMOUTgefs/$file4 ] ; then
           lead_arr[${#lead_arr[*]}+1]=${lead_chk}
         else
           echo "WARNING: $COMOUTgefs/gefs.ens${mb}.t${ihour}z.grid3.f*.grib2 does not exist"
         fi
       done
       lead=$(echo $(echo ${lead_arr[@]}) | tr ' ' ',')
       if [ ! -z $lead ]; then
         ${METPLUS_PATH}/ush/run_metplus.py -c ${PARMevs}/metplus_config/machine.conf -c ${CONF_PREP}/PcpCombine_fcstGEFS_ICEC.conf
       fi  
       unset lead_arr
     done
   done
   if [ $SENDCOM = "YES" ] ; then
     for FILE in $output_base/gefs*icec*.nc ; do
       if [ -s $FILE ]; then
         cp -v $FILE $COMOUTgefs/.
       fi
     done
   fi
fi

########################################################
# Get GEFS members sst daily average through PcpCombine
########################################################
if [ $modnam = gefs_sst24h ] ; then
    export output_base=${WORKtask}/gefs_sst24h
    export model=gefs
    export modelpath=$COMOUTgefs
    export lead
    export ihour
    export mb
    export accum=24
    for ihour in $gens_ihour ; do
       for mb in 01 02 03 04 05 06 07 08 09 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 ; do
         if [ $ihour = 00 ] ; then
           export leads='024 048 072 096 120 144 168 192 216 240 264 288 312 336 360 384'
         elif [ $ihour = 12 ] ; then
           export leads='036 060 084 108 132 156 180 204 228 252 276 300 324 348 372'
         fi
         typeset -a lead_arr
         for lead_chk in $leads; do
           file1=gefs.ens${mb}.t${ihour}z.grid3.f${lead_chk}.grib2
           if [ $lead_chk -ge 108 ]; then
             file2=gefs.ens${mb}.t${ihour}z.grid3.f$(printf '%03d' $((lead_chk-6))).grib2
             file3=gefs.ens${mb}.t${ihour}z.grid3.f$(printf '%03d' $((lead_chk-12))).grib2
             file4=gefs.ens${mb}.t${ihour}z.grid3.f$(printf '%03d' $((lead_chk-18))).grib2
           else
             strip_lead_chk=$(echo $lead_chk | sed 's/^0*//')
             file2=gefs.ens${mb}.t${ihour}z.grid3.f$(printf '%03d' $((strip_lead_chk-6))).grib2
             file3=gefs.ens${mb}.t${ihour}z.grid3.f$(printf '%03d' $((strip_lead_chk-12))).grib2
             file4=gefs.ens${mb}.t${ihour}z.grid3.f$(printf '%03d' $((strip_lead_chk-18))).grib2
           fi
           if [ -s $COMOUTgefs/$file1 -a\
                -s $COMOUTgefs/$file2 -a\
                -s $COMOUTgefs/$file3 -a\
                -s $COMOUTgefs/$file4 ] ; then
             lead_arr[${#lead_arr[*]}+1]=${lead_chk}
           else
             echo "WARNING: $COMOUTgefs/gefs.ens${mb}.t${ihour}z.grid3.f*.grib2 does not exist"
	   fi
         done
         lead=$(echo $(echo ${lead_arr[@]}) | tr ' ' ',')
         if [ ! -z $lead ]; then 
           ${METPLUS_PATH}/ush/run_metplus.py -c ${PARMevs}/metplus_config/machine.conf -c ${CONF_PREP}/PcpCombine_fcstGEFS_SST24h.conf
         fi  
         unset lead_arr
       done
    done
    if [ $SENDCOM = "YES" ] ; then
       for FILE in $output_base/gefs*sst*.nc ; do
         if [ -s $FILE ]; then
           cp -v $FILE $COMOUTgefs
         fi
       done
    fi
fi
