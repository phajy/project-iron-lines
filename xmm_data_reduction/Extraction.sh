#!/bin/bash

# ==========================================================================================
# Usage function
# ==========================================================================================

function usage() {
    cat <<USAGE

    Usage: $0 [-o OBS_ID] [-i INSTRUMENT]

    Options:
        -o, --obs-id:       Observation ID
        -i, --instrument:   Instrument
        --fix-pileup:       Pass this if you want to remove a circle from the centre of the source to reduce pileup

    Options for pn:
        --source-max:       Maximum radius of source region
        --m1, --margin1:    Margin from primary flare of PSF
        --m2, --margin2:    Margin from edge of window

    Options for mos:
        --back-mode:        Mode to select the background region (m/a)
        --source-mode:      Mode to select the source region (m/a)
        --target-mode:      Mode to select the detected target (m/a)
        --source-radius:    Radius for the source region
        --back-radius:      Radius for the background region


USAGE
    exit 1
}

# ==========================================================================================
# User input
# ==========================================================================================

# Checking for empty input
if [ $# -eq 0 ]; then
    usage
    exit 1
fi

# Finding the directory of this script
DIR="$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Default parameter arguments
OBS_ID=""
INSTRUMENT="pn"
FIX_PILEUP=0

# pn parameters
SOURCE_MAX=1000
MARGIN1=5
MARGIN2=1

# mos parameters
SOURCE_MODE="a"
BACK_MODE="m"
TARGET_MODE="a"
SRC_RAD=30
BGD_RAD=15

# Reading inputs
while [ "$1" != "" ]; do
    case $1 in
    -o | --obs-id)
        shift
        OBS_ID=$1
        ;;
    -i | --instrument)
        shift
        INSTRUMENT=$1
        ;;
    --source-max)
        shift
        SOURCE_MAX=$1
        ;;
    --m1 | --margin1)
        shift
        MARGIN1=$1
        ;;
    --m2 | --margin2)
        shift
        MARGIN2=$1
        ;;
    --back-mode)
        shift
        BACK_MODE=$1
        ;;
    --source-mode)
        shift
        SOURCE_MODE=$1
        ;;
    --target-mode)
        shift
        TARGET_MODE=$1
        ;;
    --source-radius)
        shift
        SRC_RAD=$1
        ;;
    --back-radius)
        shift
        BGD_RAD=$1
        ;;
    --fix-pileup)
        shift
        FIX_PILEUP=1
        ;;
    -h | --help)
        usage # run usage function
        ;;
    *)
        echo "Unknown option $1"
        usage
        exit 1
        ;;
    esac
    shift
done

# Setting Environment Variables
cd ../ODF
export SAS_ODFPATH="$(pwd)"
export SAS_CCFPATH="/opt/local/XMM/ccf/"
export SAS_CCF="$SAS_ODFPATH/ccf.cif"
export SAS_ODF="$SAS_ODFPATH/$(ls *SUM.SAS)"
cd ../PROC

# ==========================================================================================
# GTI Filtering
# ==========================================================================================

mapfile -t GTIFilters < GTIFilters.txt

# Selecting the correct filtering expression
if [ "$INSTRUMENT" == "pn" ]; then
    export GTIExpression="${GTIFilters[0]}"
elif [ "$INSTRUMENT" == "mos1" ]; then
    export GTIExpression="${GTIFilters[1]}"
else
    export GTIExpression="${GTIFilters[2]}"
fi
    
# Creating the GTI (Good Time Interval) file for time filtering
tabgtigen table="$INSTRUMENT"_ltcrv.fits gtiset=gtiset.fits expression=$GTIExpression > "$INSTRUMENT"_GTI.log

# Filtering the events file using the GTI
evselect table="$INSTRUMENT"_filt.fits filtertype=expression filteredset="$INSTRUMENT"_filt_time.fits expression='GTI(gtiset.fits,TIME)' >> "$INSTRUMENT"_GTI.log

# ==========================================================================================
# Image Generation
# ==========================================================================================

# Creating an attitude file
atthkgen atthkset=attitude.fits > atthkgen.log

if [ $INSTRUMENT == "pn" ]; then
    export BINSIZE=82
else
    export BINSIZE=22
fi

# Creating an image for soft X-ray detections
evselect table="$INSTRUMENT"_filt_time.fits withimageset=yes imageset="$INSTRUMENT"-s.fits imagebinning=binSize xcolumn=X ximagebinsize=$BINSIZE ycolumn=Y yimagebinsize=$BINSIZE filtertype=expression expression='(FLAG == 0)&&(PI in [300:2000])' > "$INSTRUMENT"_image.log

# Creating an image for hard X-ray detections
evselect table="$INSTRUMENT"_filt_time.fits withimageset=yes imageset="$INSTRUMENT"-h.fits imagebinning=binSize xcolumn=X ximagebinsize=$BINSIZE ycolumn=Y yimagebinsize=$BINSIZE filtertype=expression expression='(FLAG == 0)&&(PI in [2000:10000])' >> "$INSTRUMENT"_image.log

# Creating an image for all X-ray detections
evselect table="$INSTRUMENT"_filt_time.fits withimageset=yes imageset="$INSTRUMENT"-all.fits imagebinning=binSize xcolumn=X ximagebinsize=$BINSIZE ycolumn=Y yimagebinsize=$BINSIZE filtertype=expression expression='(FLAG == 0)&&(PI in [300:10000])' >> "$INSTRUMENT"_image.log

# Creating an exposure map
eexpmap imageset="$INSTRUMENT"-h.fits attitudeset=attitude.fits eventset="$INSTRUMENT"_filt_time.fits expimageset="$INSTRUMENT"_expmap_2-10keV.fits pimin=2000 pimax=10000 > "$INSTRUMENT"_exposure map.log

# ==========================================================================================
# Source Finding
# ==========================================================================================

# Finding the source and background regions
if [ $INSTRUMENT == "pn" ]; then
    python $DIR/pn_region_select.py $MARGIN1 $MARGIN2 $SOURCE_MAX > pn_region_select.log
else
    python $DIR/mos_region_select.py --not-interactive -i "$INSTRUMENT"-all.fits -e ""$INSTRUMENT"_expmap_2-10keV.fits" --source-radius $SRC_RAD --instrument $INSTRUMENT --target-mode $TARGET_MODE --back-mode $BACK_MODE --source-mode $SOURCE_MODE --back-radius $BGD_RAD "$INSTRUMENT"_region_select.log
fi

mapfile -t SRC_REGFILE < "$INSTRUMENT"_source.reg
mapfile -t BGD_REGFILE < "$INSTRUMENT"_background.reg

# Set region expressions as variables, replacing X, Y and R
export SRC_REGION="((X,Y) in "${SRC_REGFILE[2]}")"
export BGD_REGION=""

for line in "${BGD_REGFILE[@]:2}"; do
    BGD_REGION="$BGD_REGION""((X,Y) in "$line")||"
done
BGD_REGION=${BGD_REGION::-2}

if [ $FIX_PILEUP -eq 1 ]; then
    echo "Fixing pileup..."
    python $DIR/fix_pileup.py $SRC_REGION
    mapfile -t PILEUP_REGFILE < "$INSTRUMENT"_fix_pileup.reg

    SRC_REGION=""$SRC_REGION"!&&"${PILEUP_REGFILE[2]}""
fi

# ==========================================================================================
# Spectrum Extraction
# ==========================================================================================

if [ $INSTRUMENT == "pn" ]; then
    # Extract the Source Spectrum
    evselect table=pn_filt_time.fits energycolumn="PI" filteredset="pn_filtered.fits" filtertype="expression" expression="$SRC_REGION""&&(FLAG==0)&&(PATTERN<=4)" spectrumset="pn_pi.fits" spectralbinsize=5 withspecranges=yes specchannelmin=0 specchannelmax=20479 > "$INSTRUMENT"_spec_log.txt

    # Extract the Background Spectrum
    evselect table=pn_filt_time.fits energycolumn="PI" filteredset="bkg_filtered.fits" filtertype="expression" spectrumset="bkg_pi.fits" spectralbinsize=5 expression="$BGD_REGION""&&(FLAG==0)&&(PATTERN<=4)" withspecranges=yes specchannelmin=0 specchannelmax=20479 >> "$INSTRUMENT"_spec_log.txt
else
    # Extract the Source Spectrum
    evselect table="$INSTRUMENT"_filt_time.fits energycolumn="PI" filteredset=""$INSTRUMENT"_filtered.fits" filtertype="expression" expression="$SRC_REGION" spectrumset=""$INSTRUMENT"_pi.fits" spectralbinsize=5 withspecranges=yes specchannelmin=0 specchannelmax=11999 > "$INSTRUMENT"_spec_log.txt

    # Extract the Background Spectrum
    evselect table="$INSTRUMENT"_filt_time.fits energycolumn="PI" filteredset="bkg_filtered.fits" filtertype="expression" spectrumset="bkg_pi.fits" spectralbinsize=5 expression="$BGD_REGION" withspecranges=yes specchannelmin=0 specchannelmax=11999 >> "$INSTRUMENT"_spec_log.txt
fi

# ==========================================================================================
# Pileup
# ==========================================================================================

# Check for Pileup
epatplot set="$INSTRUMENT"_filtered.fits plotfile="$INSTRUMENT"_epat.ps useplotfile=yes withbackgroundset=yes backgroundset=bkg_filtered.fits > "$INSTRUMENT"_epatplot_log.txt

# ==========================================================================================
# Response
# ==========================================================================================

# Find the source and background region areas for the ancillary file
backscale spectrumset="$INSTRUMENT"_pi.fits badpixlocation="$INSTRUMENT"_filt_time.fits > "$INSTRUMENT"_backscale_log.txt
backscale spectrumset=bkg_pi.fits badpixlocation="$INSTRUMENT"_filt_time.fits >> "$INSTRUMENT"_backscale_log.txt

# Generate the Photon Redistribution Matrix
rmfgen rmfset="$INSTRUMENT"_rmf.fits spectrumset="$INSTRUMENT"_pi.fits > "$INSTRUMENT"_rmflog.txt

# Generate the Ancillary File
arfgen arfset="$INSTRUMENT"_arf.fits spectrumset="$INSTRUMENT"_pi.fits withrmfset=yes rmfset="$INSTRUMENT"_rmf.fits withbadpixcorr=yes badpixlocation="$INSTRUMENT"_filt_time.fits > "$INSTRUMENT"_arflog.txt

# ==========================================================================================
# Cleanup
# ==========================================================================================

mkdir ../DIAGNOSTICS

cp GTIFilters.txt ../DIAGNOSTICS/"$OBS_ID"_GTIFilters.txt
cp "$INSTRUMENT"_epat.ps ../DIAGNOSTICS/"$OBS_ID"_"$INSTRUMENT"_epat.ps
cp "$INSTRUMENT"_gti_filter.png ../DIAGNOSTICS/"$OBS_ID"_"$INSTRUMENT"_gti_filter.png
cp "$INSTRUMENT"-regions.png ../DIAGNOSTICS/"$OBS_ID"_"$INSTRUMENT"-regions.png
cp "$INSTRUMENT"_source.reg ../DIAGNOSTICS/"$OBS_ID"_"$INSTRUMENT"_source.reg
cp "$INSTRUMENT"_background.reg ../DIAGNOSTICS/"$OBS_ID"_"$INSTRUMENT"_background.reg

# Making a folder for the products
mkdir ../PRODUCTS

# Moving and renaming the product files
cp "$INSTRUMENT"_pi.fits ../PRODUCTS/"$OBS_ID"_"$INSTRUMENT"_pi.fits
cp bkg_pi.fits ../PRODUCTS/"$OBS_ID"_"$INSTRUMENT"_bkg_pi.fits
cp "$INSTRUMENT"_rmf.fits ../PRODUCTS/"$OBS_ID"_"$INSTRUMENT"_rmf.fits
cp "$INSTRUMENT"_arf.fits ../PRODUCTS/"$OBS_ID"_"$INSTRUMENT"_arf.fits
cp "$INSTRUMENT"_expmap_2-10keV.fits ../PRODUCTS/"$INSTRUMENT"_expmap_2-10keV.fits

# Making a folder for the logs
mkdir ../LOGS

# Copying over log files
cp *.log ../LOGS/

# Enter the products directory
cd ../PRODUCTS

# Group the files
specgroup spectrumset="$OBS_ID"_"$INSTRUMENT"_pi.fits mincounts=20 addfilenames=yes arfset="$OBS_ID"_"$INSTRUMENT"_arf.fits rmfset="$OBS_ID"_"$INSTRUMENT"_rmf.fits backgndset="$OBS_ID"_"$INSTRUMENT"_bkg_pi.fits
