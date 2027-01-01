# Arctic SIMBA buoy data, 2012–2026

This repository contains measurements and derived snow and ice thickness for 73 Arctic Snow and Ice Mass Balance Array (SIMBA) buoys. Each buoy has environmental temperature, temperature changes after 30 and 120 seconds of heating, reviewed air–snow, snow–ice, and ice–water interfaces, and GPS positions. Interface depths are measured downward from the **initial snow–ice interface**. The instrument is described by [Jackson et al. (2013)](https://doi.org/10.1175/JTECH-D-13-00058.1).

## Contents

| Path | Contents |
| --- | --- |
| `export_netcdf/*.nc` | 73 buoy datasets, ready to plot or analyse |
| `manual_interfaces/*.csv` | Reviewed interface picks |
| `deployment_metadata.csv` | Initial snow depth, ice thickness, and interface references |
| `figures/` | Map and seasonal thickness figure; example buoy overview |
| `S01*`, `A02*`, `A03*`, `S03*`, `S04*` | Import, manual selection, export, and plotting scripts |

Raw buoy CSVs and deployment PDFs are available from the [Sea Ice Portal](https://data.meereisportal.de/relaunch/buoy.php?buoytype=TB&region=n&buoystate=all&expedition=all&submit1=To+sue&active-tab1=method&ice-type=buoy&lang=de&timeline=buoy&active-tab2=buoy&showMaps=y&dateRepeat=n). They are not included here. See [Grosfeld et al. (2016)](https://doi.org/10.2312/polfor.2016.011) for the portal.

## Plot the included data

In MATLAB, change to this repository folder, then run:

```matlab
addpath(pwd)
S04a_plot_SIMBA_netcdf              % Four-panel overview for each buoy
S04b_plot_SIMBA_map_and_thickness   % Buoy tracks and seasonal thickness
```

The map requires Mapping Toolbox. Figures are written to `plots/`.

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

Stage 2 is interactive; reviewed picks for the included buoys are already in `manual_interfaces/`. Run A02 and A03 for new buoys or to revise picks. `exclude_buoys.txt` lists omitted buoys. S01b skips existing processed files; set `reimportExistingBuoys=true` in that script to refresh them from raw CSVs.

## NetCDF files

Each buoy file stores separate time axes for in-situ temperature and 30 s and 120 s heating, the three measurement arrays, interpolated interface depths and snow/ice thickness on each time axis, manual picks, and GPS. Depth is in metres, positive downward from the initial snow–ice interface; time is in days since 1970-01-01 UTC. Temperature gradient and heating time derivative are calculated for plots and are not stored.

See `CITATION.cff`, `LICENSE`, and `THIRD_PARTY.md` for citation and licensing information.