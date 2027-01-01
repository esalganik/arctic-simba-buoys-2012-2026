function A02_select_SIMBA_interfaces
% A02_SELECT_SIMBA_INTERFACES Manually pick interfaces from cold profiles.
% Selects one profile near each 14-day target when the uppermost raw sensor
% is below -10 deg C. Press S at any click prompt to skip the current profile.

clearvars; close all; clc

outputRoot = fileparts(mfilename('fullpath'));
dataDir = fullfile(outputRoot,'processed');
selectionDir = fullfile(outputRoot,'manual_interfaces');
if ~isfolder(dataDir), error('Processed data folder not found: %s',dataDir); end
if ~isfolder(selectionDir), mkdir(selectionDir); end

files=dir(fullfile(dataDir,'*_processed.mat'));
excludedBuoys=readExcludedBuoys(fullfile(outputRoot,'exclude_buoys.txt'));
keep=arrayfun(@(f)~isExcludedBuoy(erase(f.name,'_processed.mat'),excludedBuoys),files);
files=files(keep);
if isempty(files), error('No non-excluded processed buoy MAT files found in %s',dataDir); end
buoyIDs=string(erase({files.name},'_processed.mat'))';
menuLabels=buoyIDs;
for k=1:numel(buoyIDs)
    if ~hasAnyManualInterfaces(selectionDir,buoyIDs(k))
        menuLabels(k)=buoyIDs(k)+" [no manual interfaces]";
    end
end
[choice,ok]=listdlg('PromptString','Select one SIMBA buoy:', ...
    'SelectionMode','single','ListString',cellstr(menuLabels),'ListSize',[320 360]);
if ~ok, fprintf('No buoy selected.\n'); return; end
buoyID=buoyIDs(choice);
S=load(fullfile(dataDir,files(choice).name));
t=S.time(:); Traw=S.temperature_C; z=S.z_sensor1_down_m(:)';
if isfield(S,'temperature_biasCorrected_C')
    Tplot=S.temperature_biasCorrected_C;
else
    Tplot=Traw;
end

% Find one cold profile nearest the midpoint of each 14-day interval.
cold=find(isfinite(Traw(:,1)) & Traw(:,1)<-10);
if isempty(cold)
    warndlg(sprintf('%s has no profiles with sensor 1 below -10 deg C.',buoyID), ...
        'No cold profiles');
    return
end
elapsed=days(t-t(1));
binStart=0:14:max(elapsed);
candidateIdx=zeros(0,1);
for k=1:numel(binStart)
    if k<numel(binStart), inBin=elapsed>=binStart(k) & elapsed<binStart(k)+14;
    else, inBin=elapsed>=binStart(k) & elapsed<=binStart(k)+14; end
    available=cold(inBin(cold));
    if isempty(available), continue; end
    midpoint=binStart(k)+7;
    [~,j]=min(abs(elapsed(available)-midpoint));
    candidateIdx(end+1,1)=available(j); %#ok<AGROW>
end
candidateIdx=unique(candidateIdx,'stable');
if isempty(candidateIdx)
    warndlg(sprintf('%s has no biweekly cold profile candidates.',buoyID),'No candidates');
    return
end

candidateLabels=cell(numel(candidateIdx),1);
for k=1:numel(candidateIdx)
    i=candidateIdx(k);
    candidateLabels{k}=sprintf('%s   air %.1f C',datestr(t(i),'yyyy-mm-dd HH:MM'),Traw(i,1));
end
[selected,ok]=listdlg('PromptString',sprintf('%s: choose cold profiles to inspect (S skips an individual profile later)',buoyID), ...
    'SelectionMode','multiple','ListString',candidateLabels,'InitialValue',1:numel(candidateIdx), ...
    'ListSize',[390 420]);
if ~ok || isempty(selected), fprintf('No profiles selected.\n'); return; end
candidateIdx=candidateIdx(selected);

matFile=fullfile(selectionDir,buoyID+'_manual_interfaces.mat');
csvFile=fullfile(selectionDir,buoyID+'_manual_interfaces.csv');
if isfile(csvFile)
    selectionTable=readtable(csvFile,'TextType','string');
else
    selectionTable=table(strings(0,1),zeros(0,1),nan(0,1),nan(0,1),nan(0,1),nan(0,1),nan(0,1),nan(0,1), ...
        'VariableNames',{'profileTimeUTC','airTemperature_C','airSnow_m','snowIce_m','iceWater_m', ...
        'airSnow_temperature_C','snowIce_temperature_C','iceWater_temperature_C'});
end

interfaceNames={'air-snow','snow-ice','ice-water'};
interfaceColors={[0.95 0.45 0.05],[0.10 0.55 0.90],[0.85 0.15 0.20]};
initialNames={'airSnow_m','snowIce_m','iceWater_m'};
for k=1:numel(candidateIdx)
    i=candidateIdx(k);
    fig=figure('Color','w','Name',sprintf('%s interface selection',buoyID), ...
        'NumberTitle','off','Position',[180 120 850 650]);
    ax=axes(fig); hold(ax,'on');
    plot(ax,Tplot(i,:),z,'-o','Color',[0.12 0.25 0.62], ...
        'MarkerSize',3,'LineWidth',1.2,'DisplayName','Temperature profile');
    set(ax,'YDir','reverse'); grid(ax,'on');
    xlabel(ax,'Temperature (deg C)'); ylabel(ax,'Distance below sensor 1 (m)');
    xlim(ax,profileLimits(Tplot(i,:))); ylim(ax,[min(z) max(z)]);
    title(ax,sprintf('%s | %s | sensor 1 = %.1f C\nClick interface depth; press S to skip this profile', ...
        buoyID,datestr(t(i),'yyyy-mm-dd HH:MM'),Traw(i,1)),'Interpreter','none');

    % Deployment-derived positions are faint context only; the user picks anew.
    referenceHandles=gobjects(0,1); referenceLabels={};
    if isfield(S,'interfaces')
        for q=1:numel(initialNames)
            key=initialNames{q};
            if isfield(S.interfaces,key) && isfinite(S.interfaces.(key))
                referenceHandles(end+1,1)=yline(ax,S.interfaces.(key),'--','Color',[0.72 0.72 0.72], ...
                    'LineWidth',0.9,'HandleVisibility','off');
                referenceLabels{end+1}=sprintf('Initial %s',interfaceNames{min(q,3)}); %#ok<AGROW>
            end
        end
    end
    if ~isempty(referenceHandles)
        set(referenceHandles,'HandleVisibility','on');
        legend(ax,referenceHandles,referenceLabels,'Location','best','FontSize',8,'Box','off');
    end

    profileTimeKey=string(datestr(t(i),'yyyy-mm-ddTHH:MM:SS'));
    existingRow=find(selectionTable.profileTimeUTC==profileTimeKey,1);
    if ~isempty(existingRow)
        existingDepths=[selectionTable.airSnow_m(existingRow), ...
            selectionTable.snowIce_m(existingRow),selectionTable.iceWater_m(existingRow)];
        for qExisting=1:3
            if isfinite(existingDepths(qExisting))
                [~,sensor]=min(abs(z-existingDepths(qExisting)));
                scatter(ax,Tplot(i,sensor),existingDepths(qExisting),55,interfaceColors{qExisting}, ...
                    'filled','MarkerEdgeColor','k','HandleVisibility','off');
                yline(ax,existingDepths(qExisting),'--','Color',interfaceColors{qExisting}, ...
                    'LineWidth',1.0,'HandleVisibility','off');
            end
        end
    end

    % Protect any saved profile row, including later corrections made in A03.
    % A02 may add new profile times, but it never replaces an existing row.
    hasA03Row=hasA03PointsAtTime(selectionDir,buoyID,profileTimeKey);
    if ~isempty(existingRow) || hasA03Row
        title(ax,sprintf('%s | %s | saved manual picks protected; no A02 edits allowed', ...
            buoyID,datestr(t(i),'yyyy-mm-dd HH:MM')),'Interpreter','none');
        fprintf('Protected existing %s profile at %s; A02 left its saved points unchanged.\n', ...
            buoyID,datestr(t(i),'yyyy-mm-dd HH:MM'));
        if isvalid(fig), close(fig); end
        continue
    end

    pickedDepth=nan(1,3); pickedTemp=nan(1,3); skipped=false;
    q=1;
    while q<=3
        if isempty(existingRow)
            prompt=sprintf('Click %s depth, or press S to skip',interfaceNames{q});
        else
            prompt=sprintf('Saved picks shown: press S to keep, or click %s depth to replace all 3',interfaceNames{q});
        end
        title(ax,sprintf('%s | %s | sensor 1 = %.1f C\n%s', ...
            buoyID,datestr(t(i),'yyyy-mm-dd HH:MM'),Traw(i,1),prompt), ...
            'Interpreter','none');
        [xClick,yClick,key]=ginput(1);
        if isempty(key) || (isscalar(key) && any(double(key)==[double('s') double('S')]))
            skipped=true; break
        end
        if yClick<min(z) || yClick>max(z)
            title(ax,'Click inside the profile depth range (or press S to skip)','Interpreter','none');
            continue
        end
        pickedDepth(q)=yClick;
        [~,sensor]=min(abs(z-yClick)); pickedTemp(q)=Tplot(i,sensor);
        scatter(ax,xClick,yClick,55,interfaceColors{q},'filled','MarkerEdgeColor','k', ...
            'HandleVisibility','off');
        yline(ax,yClick,'-','Color',interfaceColors{q},'LineWidth',1.1,'HandleVisibility','off');
        q=q+1;
    end

    if ~skipped && all(isfinite(pickedDepth))
        newRow=table(string(datestr(t(i),'yyyy-mm-ddTHH:MM:SS')),Traw(i,1), ...
            pickedDepth(1),pickedDepth(2),pickedDepth(3), ...
            pickedTemp(1),pickedTemp(2),pickedTemp(3), ...
            'VariableNames',selectionTable.Properties.VariableNames);
        key=newRow.profileTimeUTC;
        selectionTable(selectionTable.profileTimeUTC==key,:)=[];
        selectionTable=[selectionTable;newRow]; %#ok<AGROW>
        selectionTable=sortrows(selectionTable,'profileTimeUTC');
        save(matFile,'selectionTable','buoyID','-v7');
        writetable(selectionTable,csvFile);
        fprintf('Saved %s profile at %s.\n',buoyID,char(key));
    else
        fprintf('Skipped %s profile at %s.\n',buoyID,datestr(t(i),'yyyy-mm-dd HH:MM'));
    end
    if isvalid(fig), close(fig); end
end
fprintf('Selections saved in %s\n',selectionDir);
end

function lim=profileLimits(v)
v=v(isfinite(v));
if isempty(v), lim=[-30 5]; return; end
lo=min(v); hi=max(v); pad=max(1,0.08*(hi-lo));
lim=[lo-pad hi+pad];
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

function tf=hasAnyManualInterfaces(selectionDir,buoyID)
tf=false;
profileFile=fullfile(selectionDir,buoyID+'_manual_interfaces.csv');
if isfile(profileFile)
    try
        T=readtable(profileFile);
        vars={'airSnow_m','snowIce_m','iceWater_m'};
        if height(T)>0 && all(ismember(vars,T.Properties.VariableNames))
            tf=tf || any(any(isfinite(T{:,vars})));
        end
    catch
    end
end
editFile=fullfile(selectionDir,buoyID+'_A03_interfaces.csv');
if isfile(editFile)
    try
        T=readtable(editFile);
        tf=tf || (height(T)>0 && ismember('depth_m',T.Properties.VariableNames) && any(isfinite(T.depth_m)));
    catch
    end
end
end

function tf=hasA03PointsAtTime(selectionDir,buoyID,timeKey)
tf=false;
editFile=fullfile(selectionDir,buoyID+'_A03_interfaces.csv');
if ~isfile(editFile), return; end
try
    T=readtable(editFile,'TextType','string');
    tf=height(T)>0 && all(ismember({'timeUTC','depth_m'},T.Properties.VariableNames)) && ...
        any(T.timeUTC==timeKey & isfinite(T.depth_m));
catch
    tf=false;
end
end
