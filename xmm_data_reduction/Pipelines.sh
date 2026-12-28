#!/bin/bash

DIR="$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ==========================================================================================
# Pipelines
# ==========================================================================================

# Unzip and cleanup
gzip -d *.gz
rm ccf.cif
rm *SUM.SAS

# Set environment variables and build cif file
export SAS_ODFPATH="$(pwd)"
export SAS_ODF="$(pwd)"
export SAS_CCFPATH="/opt/local/XMM/ccf/"
cifbuild > cifbuild.log

# Storing the ccf file and running odfingest
export SAS_CCF="$SAS_ODFPATH/ccf.cif"
odfingest > odfingest.log

# Storing the odf file as an environment variable
export SAS_ODF="$SAS_ODFPATH/$(ls *SUM.SAS)"

# Make and enter processing directory
mkdir ../PROC
cd ../PROC

# Reprocessing pipelines
echo "Running emproc"
emproc > emproc.log
echo "Running epproc"
epproc > epproc.log

export mos1=$(ls *_EMOS1_*ImagingEvts.ds)
export mos2=$(ls *_EMOS2_*ImagingEvts.ds)
export pn=$(ls *_EPN_*ImagingEvts.ds)

# ==========================================================================================
# Apply standard filters
# ==========================================================================================

evselect table=$mos1 filtertype=expression filteredset=mos1_filt.fits expression='(PATTERN <= 12) && (PI in [200:12000]) && #XMMEA_EM' > filter.log
evselect table=$mos2 filtertype=expression filteredset=mos2_filt.fits expression='(PATTERN <= 12) && (PI in [200:12000]) && #XMMEA_EM' >> filter.log
evselect table=$pn filtertype=expression filteredset=pn_filt.fits expression='(PATTERN <= 4)&&(PI in [200:15000])&&#XMMEA_EP&&(FLAG == 0)' >> filter.log

# ==========================================================================================
# Make light curves and select GTI filters
# ==========================================================================================

evselect table=mos1_filt.fits withrateset=Y rateset=mos1_ltcrv.fits maketimecolumn=Y timebinsize=100 makeratecolumn=yes > lightcurve.log
evselect table=mos2_filt.fits withrateset=Y rateset=mos2_ltcrv.fits maketimecolumn=Y timebinsize=100 makeratecolumn=yes >> lightcurve.log
evselect table=pn_filt.fits withrateset=Y rateset=pn_ltcrv.fits maketimecolumn=Y timebinsize=100 makeratecolumn=yes >> lightcurve.log