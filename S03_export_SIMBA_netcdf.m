function S03_export_SIMBA_netcdf(buoyFilter, overwriteExisting, outDir)
% Export one NetCDF file per SIMBA buoy, following the CONTRASTS variable set.
% Air-snow, snow-ice and ice-water follow the saved A03 manual picks.
% Run S03_export_SIMBA_netcdf or S03_export_SIMBA_netcdf('2012T29').
% Optional outDir writes a separate set without replacing the main exports.

if nargin<1, buoyFilter=''; end
if nargin<2, overwriteExisting=false; end
root=fileparts(mfilename('fullpath'));
dataDir=fullfile(root,'processed');
pickDir=fullfile(root,'manual_interfaces');
if nargin<3||isempty(outDir), outDir=fullfile(root,'export_netcdf'); end
if ~isfolder(dataDir), error('Processed data folder not found: %s',dataDir); end
if ~isfolder(outDir), mkdir(outDir); end
metadataFile=fullfile(root,'deployment_metadata.csv');
if isfile(metadataFile), metadata=readtable(metadataFile,'TextType','string');
else, metadata=table; end
doiFile=fullfile(root,'buoy_source_dois.csv');
if isfile(doiFile), sourceDOIs=readtable(doiFile,'Delimiter',',','TextType','string');
else, sourceDOIs=table; end
files=dir(fullfile(dataDir,'*_processed.mat'));
excluded=readExcludedBuoys(fullfile(root,'exclude_buoys.txt'));
files=files(arrayfun(@(f)~isExcludedBuoy(erase(f.name,'_processed.mat'),excluded),files));
if strlength(string(buoyFilter))>0
    files=files(strcmpi(erase({files.name},'_processed.mat'),string(buoyFilter)));
end
if isempty(files), warning('No matching non-excluded processed buoys.'); return; end

nWritten=0; nSkipped=0; nDOIUpdated=0;
for ib=1:numel(files)
    buoyID=string(erase(files(ib).name,'_processed.mat'));
    outFile=fullfile(outDir,char(buoyID+".nc"));
    sourceDOI=sourceDoiForBuoy(sourceDOIs,buoyID);
    if isfile(outFile)&&~overwriteExisting
        try
            if writeSourceDoi(outFile,sourceDOI)
                nDOIUpdated=nDOIUpdated+1;
                fprintf('[%d/%d] %s: added source-measurement DOI to existing NetCDF.\n', ...
                    ib,numel(files),buoyID);
            end
        catch ME
            warning('%s: could not update source DOI: %s',buoyID,ME.message);
        end
        fprintf('[%d/%d] %s: NetCDF already exists; skipped.\n',ib,numel(files),buoyID);
        nSkipped=nSkipped+1; continue
    end
    fprintf('[%d/%d] %s: reading processed data and A03 picks...\n',ib,numel(files),buoyID);
    S=load(fullfile(dataDir,files(ib).name));
    tT=S.time(:); t30=S.heat030_time(:); t120=S.heat120_time(:);
    z=double(S.z_sensor1_down_m(:));
    if isempty(tT)||isempty(t30)||isempty(t120)||isempty(z)
        warning('%s: an input axis is empty; skipped.',buoyID); nSkipped=nSkipped+1; continue
    end
    if size(S.temperature_C,1)~=numel(tT)||size(S.temperature_C,2)~=numel(z)|| ...
            size(S.heat030_C,1)~=numel(t30)||size(S.heat030_C,2)~=numel(z)|| ...
            size(S.heat120_C,1)~=numel(t120)||size(S.heat120_C,2)~=numel(z)
        warning('%s: time/depth and data dimensions differ; skipped.',buoyID);
        nSkipped=nSkipped+1; continue
    end
    picks=readA03Picks(fullfile(pickDir,char(buoyID+"_A03_interfaces.csv")));
    axesTime={tT,t30,t120};
    suffixes={'temperature','heating030','heating120'};
    endTimes=nan(1,3);
    for j=1:3
        if ~isempty(picks{j}), endTimes(j)=picks{j}(end,1); end
    end
    latestEnd=max(endTimes,[],'omitnan');
    if isfinite(latestEnd), endTimes(endTimes>=latestEnd-3)=latestEnd; end
    geo=cell(1,3);
    geo{1}=[double(S.latitude(:)),double(S.longitude(:))];
    geo{2}=readHeatingGeo(S.sourceFolder,'HEAT030',t30);
    geo{3}=readHeatingGeo(S.sourceFolder,'HEAT120',t120);
    if size(geo{1},1)~=numel(tT)
        warning('%s: temperature geolocation length differs; using missing coordinates.',buoyID);
        geo{1}=nan(numel(tT),2);
    end
    ts=readTSGeo(S.sourceFolder,buoyID);
    tsGeo=cell(1,3); tsFlag=cell(1,3);
    for a=1:3
        [tsGeo{a},tsFlag{a}]=positionsFromTS(ts,axesTime{a});
    end
    initial=initialMetadata(metadata,buoyID);
    [referenceDepth,referenceSource]=snowIceReference(initial,picks{2});
    if ~isfinite(referenceDepth)
        warning('%s: no initial snow-ice reference in deployment metadata or A03 picks; skipped.',buoyID);
        nSkipped=nSkipped+1; continue
    end
    depth=z-referenceDepth;
    % A unique work file avoids a stale or locked file from an interrupted run.
    tempFile=[tempname(outDir) '.partial'];
    try
        writeDepth(tempFile,depth);
        writeTime(tempFile,'time_temperature',tT);
        writeTime(tempFile,'time_heating030',t30);
        writeTime(tempFile,'time_heating120',t120);
        for a=1:3
            writeGeo(tempFile,suffixes{a},geo{a},tsGeo{a},tsFlag{a});
        end
        writeMatrix(tempFile,'temperature','time_temperature',S.temperature_C,z, ...
            'SIMBA in situ thermistor temperature','degree_Celsius');
        writeMatrix(tempFile,'temperature_change_30s','time_heating030',S.heat030_C,z, ...
            'SIMBA HEAT030 heating response','degree_Celsius');
        writeMatrix(tempFile,'temperature_change_120s','time_heating120',S.heat120_C,z, ...
            'SIMBA HEAT120 heating response','degree_Celsius');
        for a=1:3
            axisName=suffixes{a}; t=axesTime{a}; x=datenum(t);
            airSnow=interpolatePickedInterface(picks{1},x,endTimes(1));
            snowIce=interpolatePickedInterface(picks{2},x,endTimes(2));
            iceWater=interpolatePickedInterface(picks{3},x,endTimes(3));
            overlap=isfinite(airSnow)&isfinite(snowIce);
            airSnow(overlap)=min(airSnow(overlap),snowIce(overlap));
            v={airSnow-referenceDepth,snowIce-referenceDepth,iceWater-referenceDepth};
            writeInterfaceAxis(tempFile,axisName,v);
        end
        writeManualPicks(tempFile,picks,referenceDepth);
        writeGlobalAttributes(tempFile,buoyID,initial,referenceDepth,referenceSource, ...
            nnz(cellfun(@isempty,picks)));
        writeSourceDoi(tempFile,sourceDOI);
        replaceNetCDF(tempFile,outFile);
        nWritten=nWritten+1;
        fprintf('[%d/%d] %s: wrote %s\n',ib,numel(files),buoyID,outFile);
    catch ME
        if isfile(tempFile)
            try
                delete(tempFile);
            catch cleanupError
                warning('%s: could not remove temporary file %s: %s', ...
                    buoyID,tempFile,cleanupError.message);
            end
        end
        warning('%s: NetCDF export failed: %s',buoyID,ME.message);
        nSkipped=nSkipped+1;
    end
end
fprintf('NetCDF export complete: %d written, %d skipped. Folder: %s\n',nWritten,nSkipped,outDir);
fprintf('Existing NetCDF files with newly added source DOI: %d.\n',nDOIUpdated);
end

function doi=sourceDoiForBuoy(sourceDOIs,buoyID)
doi="";
if isempty(sourceDOIs), return; end
idx=find(strcmpi(string(sourceDOIs.buoy_id),buoyID));
if numel(idx)>1, error('%s has duplicate rows in buoy_source_dois.csv.',buoyID); end
if ~isempty(idx), doi=strtrim(string(sourceDOIs.source_doi(idx))); end
end

function changed=writeSourceDoi(file,doi)
% The Sea Ice Portal links to original measurements, not derived interfaces.
changed=false;
if strlength(doi)==0||ismissing(doi), return; end
attribute='source_measurements_doi';
try
    old=string(ncreadatt(file,'/',attribute));
    if old==doi, return; end
catch
    % A missing attribute is expected for exports made before DOI import.
end
ncwriteatt(file,'/',attribute,char(doi));
changed=true;
end

function replaceNetCDF(tempFile,outFile)
% Keep the previous complete export until the new file is fully written.
if ~isfile(outFile)
    [ok,msg]=movefile(tempFile,outFile);
    if ~ok, error('Could not install NetCDF file %s: %s',outFile,msg); end
    return
end
[~,token]=fileparts(tempname(fileparts(outFile)));
backupFile=[outFile '.' token '.backup'];
[ok,msg]=movefile(outFile,backupFile);
if ~ok, error('Could not protect existing NetCDF file %s: %s',outFile,msg); end
try
    [ok,msg]=movefile(tempFile,outFile);
catch installError
    ok=false; msg=installError.message;
end
if ~ok
    try
        [restored,restoreMsg]=movefile(backupFile,outFile);
    catch restoreError
        restored=false; restoreMsg=restoreError.message;
    end
    if ~restored
        error(['Could not install new NetCDF file: %s. Previous file remains at %s; ' ...
            'automatic restore failed: %s'],msg,backupFile,restoreMsg);
    end
    error('Could not install new NetCDF file %s: %s. Previous file was restored.',outFile,msg);
end
try
    delete(backupFile);
catch cleanupError
    warning('New NetCDF file was installed, but backup %s could not be removed: %s', ...
        backupFile,cleanupError.message);
end
end

function picks=readA03Picks(file)
names={'air-snow','snow-ice','ice-water'};
picks={zeros(0,2),zeros(0,2),zeros(0,2)};
if ~isfile(file), return; end
T=readtable(file,'TextType','string');
required={'interface','timeUTC','depth_m'};
if ~all(ismember(required,T.Properties.VariableNames))
    error('A03 file has missing columns: %s',file);
end
tt=datetime(T.timeUTC,'InputFormat','yyyy-MM-dd''T''HH:mm:ss','TimeZone','UTC');
x=datenum(tt); y=double(T.depth_m);
for j=1:3
    use=T.interface==names{j}&isfinite(x)&isfinite(y);
    q=sortrows([x(use),y(use)],1);
    if isempty(q), continue; end
    [ux,~,g]=unique(q(:,1),'stable');
    picks{j}=[ux,accumarray(g,q(:,2),[],@mean)];
end
end

function y=interpolatePickedInterface(points,xQuery,endTime)
% A05 method: PCHIP between picks and linear extrapolation to the first
% measurement and, where needed, a shared ending within three days.
xQuery=xQuery(:); y=nan(size(xQuery));
if isempty(points)||~isfinite(endTime), return; end
x=points(:,1); depth=points(:,2);
use=isfinite(xQuery)&xQuery<=endTime;
if numel(x)==1
    y(use)=depth(1); return
end
inside=use&xQuery>=x(1)&xQuery<=x(end);
y(inside)=interp1(x,depth,xQuery(inside),'pchip');
leftSlope=(depth(2)-depth(1))/(x(2)-x(1));
rightSlope=(depth(end)-depth(end-1))/(x(end)-x(end-1));
left=use&xQuery<x(1); right=use&xQuery>x(end);
y(left)=depth(1)+(xQuery(left)-x(1))*leftSlope;
y(right)=depth(end)+(xQuery(right)-x(end))*rightSlope;
end

function writeDepth(file,z)
nccreate(file,'depth','Dimensions',{'depth',numel(z)},'Datatype','double','Format','netcdf4');
ncwrite(file,'depth',z);
ncwriteatt(file,'depth','long_name','sensor depth relative to the initial snow-ice interface');
ncwriteatt(file,'depth','units','m'); ncwriteatt(file,'depth','positive','down');
ncwriteatt(file,'depth','axis','Z');
end

function writeTime(file,name,t)
v=posixtime(t(:))/86400;
nccreate(file,name,'Dimensions',{name,numel(v)},'Datatype','double');
ncwrite(file,name,v);
ncwriteatt(file,name,'standard_name','time');
ncwriteatt(file,name,'units','days since 1970-01-01 00:00:00 UTC');
ncwriteatt(file,name,'calendar','standard'); ncwriteatt(file,name,'axis','T');
end

function writeGeo(file,suffix,rawPositions,positions,flag)
dim=['time_' suffix]; n=size(positions,1);
validRaw=isfinite(rawPositions(:,1))&isfinite(rawPositions(:,2))& ...
    abs(rawPositions(:,1))<=90&abs(rawPositions(:,2))<=180& ...
    ~(rawPositions(:,1)==0&rawPositions(:,2)==0);
rawPositions(~validRaw,:)=NaN;
for k=1:2
    if k==1, base='latitude'; units='degrees_north'; standard='latitude';
    else, base='longitude'; units='degrees_east'; standard='longitude'; end
    rawName=[base '_' suffix '_raw'];
    name=[base '_' suffix];
    writeVector(file,rawName,dim,rawPositions(:,k),[base ' from temperature or heating CSV, without geographic QC'],units);
    writeVector(file,name,dim,positions(:,k),[base ' from quality-screened TS GPS'],units);
    ncwriteatt(file,rawName,'standard_name',standard);
    ncwriteatt(file,name,'standard_name',standard);
end
flagName=['geolocation_flag_' suffix];
nccreate(file,flagName,'Dimensions',{dim,n},'Datatype','int8');
ncwrite(file,flagName,int8(flag(:)));
ncwriteatt(file,flagName,'long_name','TS geolocation source flag');
ncwriteatt(file,flagName,'flag_values',int8([1 2 3]));
ncwriteatt(file,flagName,'flag_meanings','ts_observation interpolated_ts unavailable');
ncwriteatt(file,['latitude_' suffix],'ancillary_variables',flagName);
ncwriteatt(file,['longitude_' suffix],'ancillary_variables',flagName);
end

function writeMatrix(file,name,dim,X,z,longName,units)
% Raw thermistor values are recorded on a 0.0625 deg C grid in nearly all
% cases. The full-dataset precision diagnostic found that single changes
% at most 5.86e-5 deg C, well below that measurement step. Deflate and
% shuffle keep each NetCDF file directly usable while reducing disk size.
chunkSize=[min(size(X,1),256),numel(z)];
nccreate(file,name,'Dimensions',{dim,size(X,1),'depth',numel(z)}, ...
    'Datatype','single','FillValue',single(NaN), ...
    'ChunkSize',chunkSize,'DeflateLevel',4,'Shuffle',true);
ncwrite(file,name,single(X));
ncwriteatt(file,name,'long_name',longName); ncwriteatt(file,name,'units',units);
ncwriteatt(file,name,'coordinates',[dim ' depth latitude_' erase(dim,'time_') ' longitude_' erase(dim,'time_')]);
end

function writeVector(file,name,dim,v,longName,units)
nccreate(file,name,'Dimensions',{dim,numel(v)},'Datatype','double','FillValue',NaN);
ncwrite(file,name,double(v(:)));
ncwriteatt(file,name,'long_name',longName); ncwriteatt(file,name,'units',units);
end

function writeInterfaceAxis(file,suffix,v)
dim=['time_' suffix];
names={'air_snow_interface','snow_ice_interface','ice_water_interface'};
labels={'air-snow','snow-ice','ice-water'};
for j=1:3
    name=[names{j} '_' suffix];
    writeVector(file,name,dim,v{j},[labels{j} ' interface depth relative to initial snow-ice interface'],'m');
    ncwriteatt(file,name,'positive','down');
end
snowThickness=v{2}-v{1}; iceThickness=v{3}-v{2};
writeVector(file,['snow_thickness_' suffix],dim,snowThickness,'snow thickness','m');
writeVector(file,['ice_thickness_' suffix],dim,iceThickness,'sea ice thickness','m');
ncwriteatt(file,['snow_thickness_' suffix],'standard_name','surface_snow_thickness');
ncwriteatt(file,['ice_thickness_' suffix],'standard_name','sea_ice_thickness');
end

function writeManualPicks(file,picks,referenceDepth)
% Preserve all A03 picks as provenance; published snow-ice estimates remain derived.
x=unique(vertcat(picks{1}(:,1),picks{2}(:,1),picks{3}(:,1)));
if isempty(x), return; end
t=datetime(x,'ConvertFrom','datenum','TimeZone','UTC');
writeTime(file,'time_manual',t);
names={'manual_air_snow_interface_depth','manual_snow_ice_interface_depth', ...
    'manual_ice_water_interface_depth'};
for j=1:3
    v=nan(numel(x),1);
    [~,ia,ib]=intersect(x,picks{j}(:,1));
    v(ia)=picks{j}(ib,2)-referenceDepth;
    writeVector(file,names{j},'time_manual',v,'manual interface depth relative to initial snow-ice interface','m');
    ncwriteatt(file,names{j},'positive','down');
end
end

function ts=readTSGeo(sourceFolder,buoyID)
ts=struct('time',zeros(0,1),'lat',zeros(0,1),'lon',zeros(0,1));
if ~isfolder(sourceFolder)
    warning('%s: source folder is unavailable; TS geolocation will be missing.',buoyID);
    return
end
files=dir(fullfile(sourceFolder,'*_TS.csv'));
if isempty(files)
    warning('%s: TS CSV is unavailable; TS geolocation will be missing.',buoyID);
    return
end
try
    file=fullfile(files(1).folder,files(1).name);
    opts=detectImportOptions(file,'VariableNamingRule','preserve');
    opts.SelectedVariableNames=opts.VariableNames(1:3);
    A=readtable(file,opts);
    timeColumn=A{:,1};
    if isdatetime(timeColumn)
        t=timeColumn; t.TimeZone='UTC';
    else
        t=datetime(string(timeColumn),'InputFormat','yyyy-MM-dd''T''HH:mm:ss','TimeZone','UTC');
    end
    x=posixtime(t(:)); lat=asNumeric(A{:,2}); lon=asNumeric(A{:,3});
    good=isfinite(x)&isfinite(lat)&isfinite(lon)& ...
        abs(lat)<=90&abs(lon)<=180&~(lat==0&lon==0);
    x=x(good); lat=lat(good); lon=lon(good);
    [x,order]=sort(x); lat=lat(order); lon=lon(order);
    [x,ia]=unique(x,'stable'); lat=lat(ia); lon=lon(ia);
    % Remove isolated GPS spikes when both neighbouring steps are too fast
    % and the two neighbours form a plausible continuous drift segment.
    removed=0;
    while numel(x)>=3
        dt1=diff(x(1:end-1))/3600; dt2=diff(x(2:end))/3600;
        speed1=geoDistanceKm(lat(1:end-2),lon(1:end-2),lat(2:end-1),lon(2:end-1))./dt1;
        speed2=geoDistanceKm(lat(2:end-1),lon(2:end-1),lat(3:end),lon(3:end))./dt2;
        bridge=geoDistanceKm(lat(1:end-2),lon(1:end-2),lat(3:end),lon(3:end))./((x(3:end)-x(1:end-2))/3600);
        spike=find(speed1>2&speed2>2&bridge<=2,1);
        if isempty(spike), break; end
        idx=spike+1; x(idx)=[]; lat(idx)=[]; lon(idx)=[]; removed=removed+1;
    end
    ts=struct('time',x,'lat',lat,'lon',lon);
    fprintf('%s: TS GPS %d usable records, %d isolated spikes removed.\n',buoyID,numel(x),removed);
catch ME
    warning('%s: TS GPS read failed: %s',buoyID,ME.message);
end
end

function [positions,flag]=positionsFromTS(ts,tQuery)
% Interpolate only inside TS coverage and across plausible segments of <=24 h.
n=numel(tQuery); positions=nan(n,2); flag=int8(3*ones(n,1));
if isempty(ts.time), return; end
q=posixtime(tQuery(:)); x=ts.time;
[exact,idx]=ismember(q,x);
positions(exact,:)=[ts.lat(idx(exact)),ts.lon(idx(exact))];
flag(exact)=int8(1);
if numel(x)<2, return; end
left=discretize(q,x);
usable=~exact&isfinite(left);
if ~any(usable), return; end
rows=find(usable); j=left(usable);
dt=x(j+1)-x(j);
speed=geoDistanceKm(ts.lat(j),ts.lon(j),ts.lat(j+1),ts.lon(j+1))./(dt/3600);
keep=dt<=24*3600&speed<=2;
rows=rows(keep); j=j(keep); dt=dt(keep);
w=(q(rows)-x(j))./dt;
positions(rows,1)=ts.lat(j)+w.*(ts.lat(j+1)-ts.lat(j));
lonStep=mod(ts.lon(j+1)-ts.lon(j)+180,360)-180;
positions(rows,2)=mod(ts.lon(j)+w.*lonStep+180,360)-180;
flag(rows)=int8(2);
end

function km=geoDistanceKm(lat1,lon1,lat2,lon2)
dlon=mod(lon2-lon1+180,360)-180;
a=sind((lat2-lat1)/2).^2+cosd(lat1).*cosd(lat2).*sind(dlon/2).^2;
km=6371*2*asin(min(1,sqrt(max(0,a))));
end

function v=asNumeric(raw)
if isnumeric(raw), v=double(raw(:));
else, v=str2double(string(raw(:))); end
end

function G=readHeatingGeo(sourceFolder,kind,t)
G=nan(numel(t),2);
if ~isfolder(sourceFolder), return; end
files=dir(fullfile(sourceFolder,['*_' kind '_raw+filterflag.csv']));
if isempty(files), return; end
try
    file=fullfile(files(1).folder,files(1).name);
    opts=detectImportOptions(file,'VariableNamingRule','preserve');
    opts.SelectedVariableNames=opts.VariableNames(1:3);
    A=readtable(file,opts);
    fileTime=datetime(string(A{:,1}),'InputFormat','yyyy-MM-dd''T''HH:mm:ss','TimeZone','UTC');
    [found,idx]=ismember(posixtime(t(:)),posixtime(fileTime(:)));
    coords=double(table2array(A(:,2:3)));
    G(found,:)=coords(idx(found),:);
catch ME
    warning('Could not read %s coordinates in %s: %s',kind,sourceFolder,ME.message);
end
end

function initial=initialMetadata(M,buoyID)
initial=struct('snow',NaN,'ice',NaN,'freeboard',NaN,'seaSensor',NaN, ...
    'airSnowSensor',NaN,'snowIceSensor',NaN,'iceWaterSensor',NaN);
if isempty(M)||~ismember('buoyID',M.Properties.VariableNames), return; end
row=find(M.buoyID==buoyID,1);
if isempty(row), return; end
initial.snow=M.initialSnowDepth_m(row);
initial.ice=M.initialIceThickness_m(row);
initial.freeboard=M.initialFreeboard_m(row);
initial.seaSensor=M.sensorSeaSurface_ID(row);
initial.airSnowSensor=M.sensorAirSnow_ID(row);
initial.snowIceSensor=M.sensorSnowIce_ID(row);
initial.iceWaterSensor=M.sensorIceWater_ID(row);
end

function [ref,source]=snowIceReference(initial,snowIcePicks)
% Match the deployment-reference priority used in A05, then use the first
% A03 snow-ice pick if the deployment report cannot locate that interface.
ref=NaN; source='unavailable';
if isfinite(initial.snowIceSensor)
    ref=(initial.snowIceSensor-1)*0.02;
    source='deployment snow-ice sensor ID';
elseif isfinite(initial.seaSensor)&&isfinite(initial.freeboard)
    ref=(initial.seaSensor-1)*0.02-initial.freeboard;
    source='deployment sea-surface sensor ID minus initial ice freeboard';
elseif ~isempty(snowIcePicks)
    ref=snowIcePicks(1,2);
    source='first manually picked snow-ice position';
end
end

function writeGlobalAttributes(file,buoyID,initial,referenceDepth,referenceSource,nMissing)
ncwriteatt(file,'/','title',sprintf(['Arctic Ocean SIMBA buoy temperature and heating observations ' ...
    'with derived snow depth and sea-ice thickness: %s'],buoyID));
ncwriteatt(file,'/','buoy_id',char(buoyID));
ncwriteatt(file,'/','summary',['In situ thermistor temperature, 30 and 120 s heating ' ...
    'response, interpolated air-snow, snow-ice and ice-water interfaces from manual picks, ' ...
    'snow thickness, and sea-ice thickness.']);
ncwriteatt(file,'/','Conventions','CF-1.7');
ncwriteatt(file,'/','depth_reference','initial snow-ice interface (zero metres)');
ncwriteatt(file,'/','depth_positive_direction','down');
ncwriteatt(file,'/','depth_reference_source',referenceSource);
ncwriteatt(file,'/','initial_snow_ice_depth_below_sensor1_m',double(referenceDepth));
ncwriteatt(file,'/','depth_conversion','exported depth = depth below sensor 1 minus initial snow-ice depth below sensor 1');
ncwriteatt(file,'/','thermistor_spacing_m',0.02);
ncwriteatt(file,'/','interface_method',['All three interfaces: shape-preserving cubic ' ...
    'interpolation of manual picks, linear endpoint extrapolation to the first record, ' ...
    'and a shared ending when final picks differ by no more than three days. ' ...
    'Air-snow depth is capped at snow-ice depth wherever both are available, ' ...
    'so snow thickness cannot be negative.']);
ncwriteatt(file,'/','manual_interface_source','manually picked interface positions');
ncwriteatt(file,'/','missing_manual_interface_count',int32(nMissing));
ncwriteatt(file,'/','geolocation_note',['Latitude and longitude are from the buoy TS GPS file, ' ...
    'interpolated to measurement times only within TS coverage, over gaps of at most 24 hours ' ...
    'and segments with drift speed at most 2 km/h. Isolated TS spikes are removed. ' ...
    'Original temperature and heating CSV positions are retained in *_raw variables. ' ...
    'Uncovered or rejected positions are missing, with source flags on each time axis.']);
ncwriteatt(file,'/','creator_name','Evgenii Salganik');
ncwriteatt(file,'/','contributor_name','Evgenii Salganik');
ncwriteatt(file,'/','institution','Alfred Wegener Institute, Helmholtz Centre for Polar and Marine Research');
ncwriteatt(file,'/','initial_snow_depth_m',double(initial.snow));
ncwriteatt(file,'/','initial_ice_thickness_m',double(initial.ice));
ncwriteatt(file,'/','initial_ice_freeboard_m',double(initial.freeboard));
ncwriteatt(file,'/','initial_sea_surface_sensor_id',double(initial.seaSensor));
ncwriteatt(file,'/','initial_air_snow_sensor_id',double(initial.airSnowSensor));
ncwriteatt(file,'/','initial_snow_ice_sensor_id',double(initial.snowIceSensor));
ncwriteatt(file,'/','initial_ice_water_sensor_id',double(initial.iceWaterSensor));
end

function excluded=readExcludedBuoys(file)
if ~isfile(file), excluded=strings(0,1); return; end
excluded=strtrim(readlines(file));
excluded=excluded(strlength(excluded)>0&~startsWith(excluded,'#'));
end

function tf=isExcludedBuoy(buoyID,excluded)
tf=false;
for k=1:numel(excluded)
    token=excluded(k);
    if strcmpi(buoyID,token)||endsWith(buoyID,token,'IgnoreCase',true)
        tf=true; return
    end
end
end
