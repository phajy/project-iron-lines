#!/bin/bash

# ==========================================================================================
# Usage function
# ==========================================================================================

function usage() {
    cat <<USAGE

    Usage: $0 [-o OBS_ID] [-i INSTRUMENT] [-s SIGMA]

    Options:
        -o, --obs-id:       Observation ID
        -i, --instrument:   Instrument
        -s:                 GTI standard deviation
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

# Finding the Directory of this script
DIR="$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Default parameter arguments
OBS_ID=""
INSTRUMENT="all"
SIGMA=1.5

# pn parameters
SOURCE_MAX=1000
MARGIN1=5
MARGIN2=1

# mos parameters
SOURCE_MODE="a"
BACK_MODE="a"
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
    -s)
        shift
        SIGMA=$1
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

# Checking for empty OBS_ID
if [ "$OBS_ID" == "" ]; then
    echo "You must pass an observation ID"
    usage
    exit 1
fi

export FOLDER=$(echo -n $(pwd) | tail -c 3)

if [ "$FOLDER" != "ODF" ]; then
    echo "You must be in an ODF directory"
    usage
    exit 1
fi

# ==========================================================================================
# Running the code
# ==========================================================================================

# Running pipelines
mkdir ../PROC
bash $DIR/Pipelines.sh > ../PROC/pipeline.log

cd ../PROC

# Running the python script to determine GTI filters
python $DIR/GTIFilter.py $SIGMA

# Running image and spectrum extraction
if [ "$INSTRUMENT" == "pn" ]; then
    bash $DIR/Extraction.sh -o $OBS_ID -i "pn" --m1 $MARGIN1 --m2 $MARGIN2 --source-max $SOURCE_MAX > pn_extraction.log
elif [ "$INSTRUMENT" == "all" ]; then
    bash $DIR/Extraction.sh -o $OBS_ID -i "pn" --m1 $MARGIN1 --m2 $MARGIN2 --source-max $SOURCE_MAX > pn_extraction.log
    bash $DIR/Extraction.sh -o $OBS_ID -i "mos1" --back-mode $BACK_MODE --source-mode $SOURCE_MODE --target-mode $TARGET_MODE --source-radius $SRC_RAD --back-radius $BGD_RAD > mos1_extraction.log
    bash $DIR/Extraction.sh -o $OBS_ID -i "mos2" --back-mode $BACK_MODE --source-mode $SOURCE_MODE --target-mode $TARGET_MODE --source-radius $SRC_RAD --back-radius $BGD_RAD > mos2_extraction.log
else
    bash $DIR/Extraction.sh -o $OBS_ID -i $INSTRUMENT --back-mode $BACK_MODE --source-mode $SOURCE_MODE --target-mode $TARGET_MODE --source-radius $SRC_RAD --back-radius $BGD_RAD > "$INSTRUMENT"_extraction.log
fi

# Making a folder for the logs
mkdir ../LOGS

# Copying over log files
cp *.log ../LOGS/

date=$(date '+%Y-%m-%d')
mkdir ../$date
mv ../PRO* ../$date/
mv ../DIAGNOSTICS ../$date/
mv ../LOGS ../$date/
