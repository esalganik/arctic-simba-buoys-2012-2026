# SIMBA buoy analysis, 2012–2026

## Abstract

Snow and sea-ice thickness can be followed using closely spaced temperature sensors deployed through air, snow, ice, and upper ocean. Snow and Ice Mass Balance Array (SIMBA) buoys measure environmental temperature (SIMBA-ET) and the temperature response to brief sensor heating (SIMBA-HT); the instrument is described by [Jackson et al. (2013)](https://doi.org/10.1175/JTECH-D-13-00058.1). This repository provides a MATLAB workflow and reviewed interface picks for 73 Arctic SIMBA buoys observed from August 2012 to December 2026. Deployment reports establish the initial geometry. Temperature profiles, their vertical gradients, and 30 s heating-response displays support manual identification of the air–snow, snow–ice, and ice–water interfaces. The reviewed picks are interpolated on each measurement time axis to estimate snow depth and sea-ice thickness. Per-buoy NetCDF files preserve the temperature and heating measurements, interface positions, thicknesses, manual picks, and screened GPS positions. Depth zero is fixed at the initial snow–ice interface.

The 73 per-buoy NetCDF files, reviewed interface picks, deployment metadata, a dataset-wide summary figure, and one example buoy overview are included in this repository. Source CSV/PDF files, generated MAT files, and other per-buoy figures remain outside Git. The included NetCDF files can be used directly for plotting and compared with a fresh export after rerunning the analysis.

## Input locations

The **raw dataset** on the current computer is:

```text
C:\Users\evsalg001\Documents\MATLAB\datasets\Sea_ice_portal_SIMBA
```

These raw buoy files were downloaded from the [Sea Ice Portal thermistor-chain buoy page](https://data.meereisportal.de/relaunch/buoy.php?buoytype=TB&region=n&buoystate=all&expedition=all&submit1=To+sue&active-tab1=method&ice-type=buoy&lang=de&timeline=buoy&active-tab2=buoy&showMaps=y&dateRepeat=n). The local dataset contains `<buoyID>_data` folders with TEMP, HEAT030, HEAT120, and TS CSV files and deployment PDFs. Stage 1 defaults to `../datasets/Sea_ice_portal_SIMBA` relative to this repository. For another location, pass `sourceRoot` or set the `SIMBA_SOURCE_ROOT` environment variable. The scripts do not change the raw files.

The **previously exported NetCDF reference files** on this computer are in `C:\Users\evsalg001\Documents\MATLAB\SIMBA_2024-25\export_netcdf`. They are validation inputs, not part of this repository. `SOURCE_MANIFEST.csv` lists 825 raw files with relative path, size, and SHA-256 checksum. New or changed source files can produce different outputs.

## Run the four stages

Use MATLAB R2024b or a compatible version. The map figure requires Mapping Toolbox. The included cmocean function and Scientific Colour Maps are used by the plotting and interactive review scripts.

```matlab
repo = 'C:\Users\evsalg001\Documents\MATLAB\SIMBA 2012-2026';
sourceRoot = 'C:\Users\evsalg001\Documents\MATLAB\datasets\Sea_ice_portal_SIMBA';
addpath(repo)

% 1. Read deployment reports and import raw measurements.
S01a_read_deployment_PDFs(sourceRoot)
S01b_import_SIMBA(sourceRoot)

% 2. Manual review, only for new buoys or intentional edits.
A02_select_SIMBA_interfaces
A03_edit_SIMBA_interfaces

% 3. Export accepted buoys. Existing files are skipped unless overwrite is true.
S03_export_SIMBA_netcdf('',true)

% 4. Plot from NetCDF files alone.
S04a_plot_SIMBA_netcdf
S04b_plot_SIMBA_map_and_thickness
```

For an unattended rebuild of the existing buoy set, use stages **1, 3, and 4**. Stage 2 requires clicks and its reviewed results are already in `manual_interfaces/*.csv`. A02 and A03 keep their existing interactive controls for newly added buoys. `deployment_metadata.csv` holds reviewed initial values; the PDF reader fills missing fields but does not replace existing entries. `exclude_buoys.txt` controls which buoys are skipped. The importer skips existing processed MAT files by default; set `reimportExistingBuoys=true` in `S01b_import_SIMBA.m` when raw measurements must be refreshed.

The exporter writes the versioned dataset to `export_netcdf/<buoyID>.nc`. The four-panel plotter writes `plots/netcdf_interface_overviews/`; the map and seasonal snow/ice thickness plotter writes to `plots/`. Both plotters use the included NetCDF files without importing raw data. They also accept a different NetCDF directory as an argument for comparison with the previous exports:

Stage 1b creates processed MAT files and an import summary; it does not make figures. The NetCDF-based map and seasonal thickness figure and an example four-panel overview for buoy 2012T29 are versioned in `figures/`. Stage 4 regenerates these figures in `plots/`; copy a PNG to `figures/` when intentionally updating a README preview. Other per-buoy overviews are generated on demand and are not versioned.

![Buoy tracks and seasonal snow and ice thickness](figures/SIMBA_map_and_seasonal_thickness.png)

Example NetCDF-based overview for buoy **2012T29**, showing measured temperature, vertical temperature gradient, 30 s heating response, and its time derivative with manual and interpolated interface positions:

![Four-panel NetCDF overview for buoy 2012T29](figures/2012T29_netcdf_interfaces.png)

```matlab
ncDir = 'C:\Users\evsalg001\Documents\MATLAB\SIMBA_2024-25\export_netcdf';
S04a_plot_SIMBA_netcdf('2012T29',ncDir)
S04b_plot_SIMBA_map_and_thickness(ncDir)
```

## NetCDF contents

Each buoy file has the following variables (41 in the inspected `2012T29.nc` file):

| Group | Variables | Meaning |
| --- | --- | --- |
| Coordinates | `depth`, `time_temperature`, `time_heating030`, `time_heating120`, `time_manual` | Depth in metres, positive downward from the **initial snow–ice interface**; time in days since 1970-01-01 UTC. Measurement streams have separate time axes. |
| Measurements | `temperature`, `temperature_change_30s`, `temperature_change_120s` | Time × depth arrays, in °C. These are the processed measurements. |
| GPS, for each `temperature`, `heating030`, `heating120` suffix | `latitude_<suffix>`, `longitude_<suffix>`, `latitude_<suffix>_raw`, `longitude_<suffix>_raw`, `geolocation_flag_<suffix>` | Quality-screened TS GPS, original CSV GPS, and a flag identifying TS observation, interpolated TS, or unavailable position. |
| Interfaces and thickness, for each measurement suffix | `air_snow_interface_<suffix>`, `snow_ice_interface_<suffix>`, `ice_water_interface_<suffix>`, `snow_thickness_<suffix>`, `ice_thickness_<suffix>` | Interpolated interface depths and resulting snow/ice thickness in metres, sampled on that stream’s time axis. Missing estimates are NaN. |
| Manual provenance | `manual_air_snow_interface_depth`, `manual_snow_ice_interface_depth`, `manual_ice_water_interface_depth` | Saved contour picks on `time_manual`; absent picks are NaN. |

Global attributes include buoy ID, creator and institution, interface and GPS methods, depth-reference source, 0.02 m thermistor spacing, and available deployment snow depth, ice thickness, freeboard, and sensor IDs. **Temperature gradient and heating time derivative are computed for figures and are not saved in NetCDF.**

## Reproducibility and validation

The depth reference is fixed at the initial snow–ice interface. The exporter interpolates reviewed picks, limits endpoint extrapolation, and prevents negative snow thickness by keeping air–snow no deeper than snow–ice. It uses screened TS GPS when available and retains raw coordinates separately.

Run the validator to compare newly exported files with the existing reference folder variable by variable and global attribute by global attribute:

```matlab
addpath(fullfile(repo,'validation'))
referenceDir = 'C:\Users\evsalg001\Documents\MATLAB\SIMBA_2024-25\export_netcdf';
report = validate_SIMBA_netcdf(fullfile(repo,'export_netcdf'),referenceDir);
report(report.status~="equal",:)
```

The report is saved as `validation_report.csv` outside Git. Review differences before replacing the included NetCDF files. Interactive stage 2 cannot be reproduced from raw measurements alone; the reviewed CSV picks are therefore versioned. The old time-recovery scripts and audit files are not needed to rerun the corrected picks and are not included.

## Source attribution and interpretation

The [Sea Ice Portal thermistor-chain buoy guide](https://data.meereisportal.de/data/datenportal/bojen/doc/new/README_ThermistorChainBuoy.pdf) describes the instrument and its measurements: environmental temperature and the response to cyclic sensor heating. It asks users to cite [Grosfeld et al. (2016)](https://doi.org/10.2312/polfor.2016.011), acknowledge the portal and REKLIM-2013-04, and cite individual buoy data DOIs where available. For this snapshot, the 73 exported buoy records span **11 August 2012 to 23 December 2026** on the temperature time axis. A suggested acknowledgment, adapted to this analysis, is: “Autonomous sea-ice temperature and heating-response measurements from 11 August 2012 to 23 December 2026 were obtained from the Sea Ice Portal (www.meereisportal.de; REKLIM-2013-04).” Check the final observation period if the buoy collection changes.

The temperature gradient and heating response aid visual classification, but this workflow does not calculate the heating-rise ratio or assign a thickness uncertainty from another processing method. The NetCDF thickness series are not smoothed with a three-day running mean. Exported snow thickness is constrained to be nonnegative; negative snow depth therefore cannot be used here as a surface-melt indicator. The individual sensor resolution described by Jackson et al. is 0.0625 °C, which should not be interpreted as the accuracy of this derived thickness product.

The raw CSV and PDF inputs belong to their original providers and are not redistributed here. This repository includes the derived NetCDF dataset in `export_netcdf/`. See `CITATION.cff`, `LICENSE`, and `THIRD_PARTY.md` for software citation and licensing information.
