function S01b_import_SIMBA(sourceRoot)
% S01B_IMPORT_SIMBA Import buoy temperature and heating CSVs into MAT files.
% Run S01a_read_deployment_PDFs separately to read deployment metadata.

clc

outputRoot = fileparts(mfilename('fullpath'));
if nargin<1 || isempty(sourceRoot)
    sourceRoot=getenv('SIMBA_SOURCE_ROOT');
    if isempty(sourceRoot)
        sourceRoot=fullfile(fileparts(outputRoot),'datasets','Sea_ice_portal_SIMBA');
    end
end
dataDir = fullfile(outputRoot,'processed');
if ~isfolder(sourceRoot), error('Dataset folder not found: %s',sourceRoot); end
if ~isfolder(outputRoot), mkdir(outputRoot); end
if ~isfolder(dataDir), mkdir(dataDir); end

% Thermistor spacing in the supplied SIMBA chain documentation / prior scripts.
dz = 0.02; % m, sensor-to-sensor spacing

% Reimport raw CSVs for buoys that already have processed MAT files.
% Manual A02/A03 files in manual_interfaces are kept either way.
reimportExistingBuoys = false;

% First run creates a metadata sheet; S01a_read_deployment_PDFs imports deployment-report values.
metadataFile = fullfile(outputRoot,'deployment_metadata.csv');
if ~isfile(metadataFile)
    folders = dir(fullfile(sourceRoot,'*_data'));
    buoyID = strings(numel(folders),1);
    for k=1:numel(folders), buoyID(k)=extractBefore(folders(k).name,'_data'); end
    M = table(buoyID,nan(numel(folders),1),nan(numel(folders),1), ...
        nan(numel(folders),1),nan(numel(folders),1),nan(numel(folders),1), ...
        nan(numel(folders),1),nan(numel(folders),1), ...
        'VariableNames',{'buoyID','initialSnowDepth_m','initialIceThickness_m', ...
        'initialFreeboard_m','sensorSeaSurface_ID','sensorAirSnow_ID', ...
        'sensorSnowIce_ID','sensorIceWater_ID'});
    writetable(M,metadataFile);
    fprintf('Created metadata template: %s\nRun S01a_read_deployment_PDFs to import deployment values.\n',metadataFile);
end
M = readtable(metadataFile,'TextType','string');

folders = dir(fullfile(sourceRoot,'*_data'));
folderIDs=strings(numel(folders),1);
for k=1:numel(folders), folderIDs(k)=extractBefore(string(folders(k).name),'_data'); end
newBuoys=setdiff(folderIDs,M.buoyID,'stable');
metadataChanged=~isempty(newBuoys);
if ~isempty(newBuoys)
    nNew=numel(newBuoys);
    newRows=table(newBuoys,nan(nNew,1),nan(nNew,1),nan(nNew,1),nan(nNew,1), ...
        nan(nNew,1),nan(nNew,1),nan(nNew,1),'VariableNames',M.Properties.VariableNames);
    M=[M;newRows];
    fprintf('Added %d new buoy row(s) to deployment metadata.\n',nNew);
end

excludeFile=fullfile(outputRoot,'exclude_buoys.txt');
excludedBuoys=readExcludedBuoys(excludeFile);
summaryFile=fullfile(outputRoot,'import_summary.csv');
if isfile(summaryFile)
    summary=readtable(summaryFile,'TextType','string');
else
    summary = table('Size',[0 7], 'VariableTypes',{'string','double','double','double','double','double','string'}, ...
        'VariableNames',{'buoyID','nTemperature','nHeat030','nHeat120','nSensors','latitudeStart','notes'});
end

for ib=1:numel(folders)
    folder = fullfile(folders(ib).folder,folders(ib).name);
    buoyID = extractBefore(string(folders(ib).name),'_data');
    processedFile=fullfile(dataDir,buoyID+'_processed.mat');
    if isfile(processedFile) && ~reimportExistingBuoys
        fprintf('%s: processed MAT exists; keeping it (set reimportExistingBuoys=true to refresh raw data).\n',buoyID);
        continue
    end
    if isExcludedBuoy(buoyID,excludedBuoys)
        fprintf('%s: excluded by %s\n',buoyID,excludeFile);
        continue
    end
    files = dir(fullfile(folder,'*_TEMP_raw+filterflag.csv'));
    if isempty(files)
        warning('%s: no TEMP CSV; skipped.',buoyID); continue
    end
    tempFile = fullfile(files(1).folder,files(1).name);
    [~,stem] = fileparts(tempFile); stem = erase(stem,'_TEMP_raw+filterflag');
    heat30File = fullfile(folder,[stem '_HEAT030_raw+filterflag.csv']);
    heat120File = fullfile(folder,[stem '_HEAT120_raw+filterflag.csv']);
    if ~isfile(heat30File) || ~isfile(heat120File)
        warning('%s: required HEAT030 or HEAT120 CSV is missing; skipped.',buoyID); continue
    end
    try
        [t,T,lat,lon] = readChain(tempFile);
        [t30,H30] = readChain(heat30File);
        [t120,H120] = readChain(heat120File);
    catch ME
        warning('%s: could not read required temperature CSVs (%s); skipped.',buoyID,ME.message);
        continue
    end

    n = min([size(T,2),size(H30,2),size(H120,2)]);
    T=T(:,1:n); H30=H30(:,1:n); H120=H120(:,1:n);
    z = (0:n-1)*dz; % positive downward from sensor 1
    [Tcorr,sensorOffset]=removeSensorOffsets(T);
    gradT = nan(size(Tcorr));
    for it=1:size(Tcorr,1)
        good=isfinite(Tcorr(it,:));
        if nnz(good)>=2, gradT(it,good)=gradient(Tcorr(it,good),z(good)); end
    end
    heatRate = timeDerivative(t30,H30); % degC/day

    mi=find(M.buoyID==buoyID,1);
    interfaces=deploymentInterfaces(M,mi,dz);
    P=struct('buoyID',buoyID,'time',t,'temperature_C',T,'z_sensor1_down_m',z, ...
        'gradient_C_per_m',gradT,'temperature_biasCorrected_C',Tcorr,'sensorOffset_C',sensorOffset,'heat030_time',t30,'heat030_C',H30, ...
        'heat120_time',t120,'heat120_C',H120,'heat030_rate_C_per_day',heatRate, ...
        'latitude',lat,'longitude',lon,'interfaces',interfaces,'sourceFolder',folder);
    save(fullfile(dataDir,buoyID+'_processed.mat'),'-struct','P','-v7.3');

    note=''; if ~any(isfinite([interfaces.airSnow_m interfaces.snowIce_m interfaces.waterline_m interfaces.iceWater_m])), note='No interface reference in deployment report'; end
    summary=[summary;{buoyID,size(T,1),size(H30,1),size(H120,1),n,lat(1),string(note)}]; %#ok<AGROW>
    fprintf('%s: %d TEMP profiles, %d sensors\n',buoyID,size(T,1),n);
end
writetable(summary,fullfile(outputRoot,'import_summary.csv'));
fprintf('Done. MAT files: %s\n',dataDir);
end

function [t,X,lat,lon]=readChain(file)
if ~isfile(file), error('Required file not found: %s',file); end
opts=detectImportOptions(file,'VariableNamingRule','preserve');
A=readtable(file,opts);
t=datetime(string(A{:,1}),'InputFormat','yyyy-MM-dd''T''HH:mm:ss','TimeZone','UTC');
lat=double(A{:,2}); lon=double(A{:,3});
X=double(table2array(A(:,5:end)));
end

function D=timeDerivative(t,X)
x=days(t-t(1)); D=nan(size(X));
if numel(x)<2, return; end
for j=1:size(X,2)
    ok=isfinite(x)&isfinite(X(:,j));
    if nnz(ok)>=2, D(ok,j)=gradient(X(ok,j),x(ok)); end
end
end

function [Tc,offset]=removeSensorOffsets(T)
% Estimate each thermistor's constant bias from residuals to a local 9-sensor
% median profile over time. This removes persistent sensor-to-sensor steps
% while retaining broad gradients and time-varying vertical structure.
local=movmedian(T,9,2,'omitnan','Endpoints','shrink');
residual=T-local;
offset=median(residual,1,'omitnan');
Tc=T-offset;
end

function excluded=readExcludedBuoys(file)
if ~isfile(file), excluded=strings(0,1); return; end
excluded=strtrim(readlines(file));
excluded=excluded(strlength(excluded)>0 & ~startsWith(excluded,'#'));
end

function tf=isExcludedBuoy(buoyID,excluded)
tf=false;
for k=1:numel(excluded)
    token=excluded(k);
    if strcmpi(buoyID,token) || endsWith(buoyID,token,'IgnoreCase',true)
        tf=true; return
    end
end
end

function I=deploymentInterfaces(M,row,dz)
I=struct('airSnow_m',NaN,'snowIce_m',NaN,'waterline_m',NaN,'iceWater_m',NaN);
if isempty(row), return; end
sd=M.initialSnowDepth_m(row); ice=M.initialIceThickness_m(row); fb=M.initialFreeboard_m(row);
if isfinite(M.sensorAirSnow_ID(row)), I.airSnow_m=(M.sensorAirSnow_ID(row)-1)*dz; end
if isfinite(M.sensorSnowIce_ID(row)), I.snowIce_m=(M.sensorSnowIce_ID(row)-1)*dz; end
if isfinite(M.sensorSeaSurface_ID(row)), I.waterline_m=(M.sensorSeaSurface_ID(row)-1)*dz; end
if isfinite(M.sensorIceWater_ID(row)), I.iceWater_m=(M.sensorIceWater_ID(row)-1)*dz; end
% Use deployment-report geometry around a sensor explicitly identified at sea surface.
if isfinite(I.waterline_m) && isfinite(fb)
    if ~isfinite(I.snowIce_m), I.snowIce_m=I.waterline_m-fb; end
    if ~isfinite(I.iceWater_m) && isfinite(ice), I.iceWater_m=I.waterline_m+ice; end
end
% Infer remaining boundaries only from a named sensor plus reported thickness.
if ~isfinite(I.snowIce_m) && isfinite(I.airSnow_m) && isfinite(sd)
    I.snowIce_m=I.airSnow_m+sd;
end
if ~isfinite(I.airSnow_m) && isfinite(I.snowIce_m) && isfinite(sd)
    I.airSnow_m=I.snowIce_m-sd;
end
if ~isfinite(I.iceWater_m) && isfinite(I.snowIce_m) && isfinite(ice)
    I.iceWater_m=I.snowIce_m+ice;
end
end
