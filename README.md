# Arctic SIMBA buoy data, 2012–2026

This repository contains measurements and derived snow and ice thickness for 73 Arctic Snow and Ice Mass Balance Array (SIMBA) buoys. Each buoy has environmental temperature, temperature changes after 30 and 120 seconds of heating, reviewed air–snow, snow–ice, and ice–water interfaces, and GPS positions. The instrument is described by [Jackson et al. (2013)](https://doi.org/10.1175/JTECH-D-13-00058.1).

The raw buoy CSVs and deployment PDFs were downloaded from the [Sea Ice Portal](https://data.meereisportal.de/relaunch/buoy.php?buoytype=TB&region=n&buoystate=all&expedition=all&submit1=To+sue&active-tab1=method&ice-type=buoy&lang=de&timeline=buoy&active-tab2=buoy&showMaps=y&dateRepeat=n); see [Grosfeld et al. (2016)](https://doi.org/10.2312/polfor.2016.011). Raw files are not included in this repository.

## Contents

| Path | Contents |
| --- | --- |
| `export_netcdf/*.nc` | 73 buoy datasets, including snow and ice thickness |
| `manual_interfaces/*.csv` | Reviewed interface picks |
| `deployment_metadata.csv` | Initial snow depth, ice thickness, and interface references |
| `buoy_source_dois.csv` | Original-measurement DOIs linked by the Sea Ice Portal, where available |
| `figures/` | Map and seasonal thickness figure; example buoy overview |
| `S01*`, `A02*`, `A03*`, `S03*`, `S04*` | Import, manual selection, export, and plotting scripts |

## NetCDF contents and depth convention

**Snow and ice thickness are stored directly in each NetCDF file.** There is one series per measurement time axis:

| Time axis | Measurements | Thickness and interface suffix |
| --- | --- | --- |
| `time_temperature` | `temperature` | `_temperature` |
| `time_heating030` | `temperature_change_30s` | `_heating030` |
| `time_heating120` | `temperature_change_120s` | `_heating120` |

For each suffix, the file contains `air_snow_interface_*`, `snow_ice_interface_*`, `ice_water_interface_*`, `snow_thickness_*`, and `ice_thickness_*`. The `*` is the suffix in the table; for example, `snow_thickness_temperature` and `ice_thickness_heating030`.

Depth is in metres, positive downward, with **zero at the initial snow–ice interface**. If the deployment report does not locate this interface, the first reviewed snow–ice pick sets the reference. At a given time, thickness can also be calculated from the stored interface depths:

```text
snow thickness = snow–ice depth − air–snow depth
ice thickness  = ice–water depth − snow–ice depth
```

The interfaces are interpolated from reviewed picks on each stream's actual observation times. Snow thickness is constrained to be nonnegative; unavailable estimates are NaN. The files also contain the original manual picks on `time_manual`, screened GPS positions from the buoy TS files, original CSV GPS positions, and deployment metadata as global attributes. Time is in days since 1970-01-01 UTC. Temperature gradient and heating time derivative are calculated for figures and are not saved in NetCDF. The exported thickness series are not smoothed.

Temperature and heating measurements are stored as 32-bit floats with lossless NetCDF-4 compression; interface depths and thicknesses remain 64-bit floats.

Where the Sea Ice Portal links a PANGAEA record for the original buoy measurements, its DOI is stored as the NetCDF global attribute `source_measurements_doi`. These source records are separate from the interfaces picked for this repository. Running `S03_export_SIMBA_netcdf` without overwrite also adds missing source DOIs to existing NetCDF files.

## Plot the included data

In MATLAB, change to this repository folder, then run:

```matlab
addpath(pwd)
S04a_plot_SIMBA_netcdf              % Four-panel overview for each buoy
S04b_plot_SIMBA_map_and_thickness   % Buoy tracks and seasonal thickness
```

The map requires Mapping Toolbox. Figures are written to `plots/`; the seasonal thickness display uses a seven-day running mean. Buoy overviews show interpolated interfaces as dotted lines and deployment interface markers where available; manual picks remain in the NetCDF files.

![Buoy tracks and seasonal snow and ice thickness](figures/SIMBA_map_and_seasonal_thickness.png)

![Four-panel overview for buoy 2012T29](figures/2012T29_netcdf_interfaces.png)

## Reprocess from raw buoy files

Download the portal's `<buoyID>_data` folders and set `sourceRoot` to their parent folder. Run the scripts in this order:

```matlab
sourceRoot = 'path/to/Sea_ice_portal_SIMBA';
S01a_read_deployment_PDFs(sourceRoot)  % 1. Deployment metadata
S01b_import_SIMBA(sourceRoot)          % 1. Temperature and heating CSVs
A02_select_SIMBA_interfaces           % 2. Manual profile selection
A03_edit_SIMBA_interfaces             % 2. Manual contour selection
S03_export_SIMBA_netcdf('',true)       % 3. NetCDF export
S04a_plot_SIMBA_netcdf                 % 4. Buoy overviews
S04b_plot_SIMBA_map_and_thickness      % 4. Map and thickness
```

Stage 2 is interactive; reviewed picks for the included buoys are already in `manual_interfaces/`. Run A02 and A03 for new buoys or to revise picks. After changing picks, rerun S03 and S04. `exclude_buoys.txt` lists omitted buoys. S01b skips existing processed files; set `reimportExistingBuoys=true` in that script to refresh them from raw CSVs.

See `CITATION.cff`, `LICENSE`, and `THIRD_PARTY.md` for citation and licensing information.
