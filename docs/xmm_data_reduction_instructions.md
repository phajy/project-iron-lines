# How to use the XMM-Newton Pipeline

## Preface

In the `xmm_data_reduction` directory there are 7 files for reducing data from the XMM-Newton observatory. The code is currently only targeted at data taken in small window mode with a single source. The function of these is laid out in the following structure

```
XMM_Pipeline.sh
    ├── Pipelines.sh
    |   └── GTIFilter.py
    └── Extraction.sh
        ├── pn_region_select.py
        ├── mos_region_select.py
        └──fix_pileup.py
```

where 

```
a
└── b
```

means that file `a` calls file `b`. Each file completes the following task(s):

1. `XMM_Pipeline.sh`
    - The main script
    - Calls all of the other files
    - Must be run within the `ODF` directory
2. `Pipelines.sh`
    - Runs all of the XMM-SAS pipeline scripts
    - Calls `GTIFilter.py`
3. `GTIFilter.py`
    - Determines the GTI filtering expression (output as a `.txt` file)
4. `Extraction.sh` 
    - Handles the generation of images, spectra, and response files
    - Calls `pn_region_select.py` or `mos_region_select.py` depending on what instrument is being processed
    - Optionally calls `fix_pileup.py` to cut out the core of the source to reduce photon pileup
5. `pn_region_select.py`
    - Determines the source/background regions
    - The algorithm for the region selection for the pn instruments is described [here](https://bradadday.github.io/ProjectIronLine_Labbook/Week8.html).

## Usage

All of the scripts produce assume access to a HEASoft installation for the data reduction, as well as a python installation containing the necessary dependencies. The python dependencies can be installed with pip.

```
pip install astropy numpy matplotlib photutils
```

The main pipeline script can be run as follows. Note that it must be ran in the ODF directory of the XMM data.

```
Usage: XMM_Pipeline.sh [-o OBS_ID] [-i INSTRUMENT]

Arguments:
    -o, --obs-id:       Observation ID
    -i, --instrument:   Instrument

Options:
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
```

The mandatory arguments are:

- Observation ID (`-o` or `--obs-id`)
    - The observation ID of the data
- Instrument (`-i` or `--instrument`)
    - The instrument to process
    - Can be `pn`, `mos1`, `mos2`, or `all`

The optional arguments are

- GTI standard deviation (`-s`)
    - The number of standard deviations of RATE to accept the GTI within
    - Default is 1.5
- `--fix-pileup`
    - Pass this to remove the core of the source during spectrum extraction

There are also optional arguments that pertain to a specific instrument, for pn these are

- Source max (`--source-max`)
    - Maximum radius of source region
    - Default is 1000
- Margin 1 (`--m1`, `--margin1`)
    - Margin from primary flare of PSF
    - Default is 5
- Margin 2 (`--m2`, `--margin2`)
    - Margin from edge of window
    - Default is 1

and for mos1 and mos2 these are

- Background mode(`--back-mode`)
    - Mode to select the background region (manual/automatic passed as m/a)
    - Default is manual
- Source mode (`--source-mode`)
    - Mode to select the source region (m/a)
    - Default is a
- Target mode (`--target-mode`)
    - Mode to select the detected target from DAOStarFinder (m/a)
    - Default is a
- Source radius (`--source-radius`)
    - Radius for the source region
    - Default is 30
- Background radius (`--back-radius`)
    - Radius for the background region
    - Default is 15

This runs all of the data reduction for a single, or all instruments. To process another instrument, or to reprocess any instrument, you can enter the `PROC` directory produced by the main pipeline (it will be in the same directory as the `ODF` directory) and run the `Extraction.sh` script as follows.

```
Usage: Extraction.sh [-o OBS_ID] [-i INSTRUMENT]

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
```

