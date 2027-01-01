function A03_edit_SIMBA_interfaces
% A03_EDIT_SIMBA_INTERFACES Add and edit interface markers on four contours.
% A02 profile picks initialize markers and set the lower contour cutoff when available.
% Drag a marker directly to move it. Use Add point, then click a contour to add.

clearvars; close all; clc
outputRoot=fileparts(mfilename('fullpath'));
dataDir=fullfile(outputRoot,'processed'); selectionDir=fullfile(outputRoot,'manual_interfaces');
cmapDir=fullfile(outputRoot,'colormaps');clc
V=load(fullfile(cmapDir,'vik.mat'),'vik'); O=load(fullfile(cmapDir,'oslo.mat'),'oslo');
vik=V.vik; oslo=flipud(O.oslo);
if ~isfolder(dataDir), error('Processed data folder not found: %s',dataDir); end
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
buoyID=buoyIDs(choice); S=load(fullfile(dataDir,files(choice).name));
profileFile=fullfile(selectionDir,buoyID+'_manual_interfaces.csv');
hasProfileFile=isfile(profileFile);
if hasProfileFile
    profilePicks=readtable(profileFile,'TextType','string');
else
    profilePicks=table(strings(0,1),nan(0,1),nan(0,1),nan(0,1), ...
        'VariableNames',{'profileTimeUTC','airSnow_m','snowIce_m','iceWater_m'});
end
names={'air-snow','snow-ice','ice-water'};
profileFields={'airSnow_m','snowIce_m','iceWater_m'};
hasProfilePoints=height(profilePicks)>0 && all(ismember(profileFields,profilePicks.Properties.VariableNames)) && ...
    any(any(isfinite(profilePicks{:,profileFields})));
mutedColors={[0.90 0.56 0.34],[0.35 0.59 0.76],[0.76 0.38 0.40]};
z=double(S.z_sensor1_down_m(:)');
grad=S.gradient_C_per_m; H30=S.heat030_C; heatRate=S.heat030_rate_C_per_day;
plotTime={datenum(S.time),datenum(S.time),datenum(S.heat030_time),datenum(S.heat030_time)};
commonX=[max(cellfun(@min,plotTime)),min(cellfun(@max,plotTime))];
plotData={S.temperature_C,grad,H30,heatRate};
plotTitles={'In situ temperature (deg C)','Vertical temperature gradient (deg C m^{-1})', ...
    'HEAT030 temperature (deg C)','HEAT030 time derivative (deg C/day)'};
plotLimits={[-25 5],[-10 10],robustLimits(H30,[1 99],false),robustLimits(heatRate,[2 98],true)};

% Prefer the deepest A02 ice-water pick. Without A02, use deployment metadata;
% if that is also unavailable, show the full sensor chain plus 0.5 m.
iceWaterDepth=[];
if hasProfilePoints && ismember('iceWater_m',profilePicks.Properties.VariableNames)
    iceWaterDepth=profilePicks.iceWater_m;
end
iceWaterDepth=iceWaterDepth(isfinite(iceWaterDepth));
if isempty(iceWaterDepth) && isfield(S,'interfaces') && ...
        isfield(S.interfaces,'iceWater_m') && isfinite(S.interfaces.iceWater_m)
    iceWaterDepth=S.interfaces.iceWater_m;
end
if isempty(iceWaterDepth), iceWaterDepth=max(z); end
plotYLimits=[0,max(iceWaterDepth)+0.5];

% Start from A03 edits when present; otherwise seed points from every A02 pick.
points=cell(1,3);
editFile=fullfile(selectionDir,buoyID+'_A03_interfaces.csv');
if isfile(editFile)
    U=readtable(editFile,'TextType','string');
    for j=1:3
        use=U.interface==names{j};
        tt=datetime(U.timeUTC(use),'InputFormat','yyyy-MM-dd''T''HH:mm:ss','TimeZone','UTC');
        points{j}=[datenum(tt),double(U.depth_m(use))];
    end
else
    for j=1:3
        points{j}=zeros(0,2);
    end
    if hasProfilePoints && ismember('profileTimeUTC',profilePicks.Properties.VariableNames)
        tt=datetime(profilePicks.profileTimeUTC,'InputFormat','yyyy-MM-dd''T''HH:mm:ss','TimeZone','UTC');
        for j=1:3
            if ~ismember(profileFields{j},profilePicks.Properties.VariableNames), continue; end
            v=profilePicks.(profileFields{j}); good=isfinite(v);
            points{j}=[datenum(tt(good)),double(v(good))];
        end
    end
end
for j=1:3
    if isempty(points{j}), points{j}=zeros(0,2); continue; end
    points{j}(:,2)=min(max(points{j}(:,2),plotYLimits(1)),plotYLimits(2));
end

fig=figure('Color','w','Name',sprintf('%s interface editor',buoyID), ...
    'NumberTitle','off','Position',[60 65 1600 960]);
layout=tiledlayout(fig,2,2,'TileSpacing','compact','Padding','compact');
layout.Units='normalized'; layout.Position=[0.035 0.055 0.93 0.86];
axesHandles=gobjects(1,4);
for k=1:4
    ax=nexttile(layout,k); axesHandles(k)=ax;
    plotGriddedCells(ax,plotTime{k},z,plotData{k}');
    set(ax,'YDir','reverse','Color',[0.88 0.88 0.88]); ylim(ax,plotYLimits);
    if k==1 || k==2, colormap(ax,vik); else, colormap(ax,oslo); end
    clim(ax,plotLimits{k}); colorbar(ax);
    ylabel(ax,'Distance below sensor 1 (m)'); title(ax,plotTitles{k},'Interpreter','tex');
    datetick(ax,'x','dd-mmm','keeplimits');
    xlim(ax,[min(plotTime{k}) max(plotTime{k})]); hold(ax,'on');
end
sgtitle(layout,sprintf('%s | draggable manual interface points | sensor 1 at z=0; positive downward',buoyID), ...
    'Interpreter','none');

% Controls live above the contour panels.
statusMessage='Drag a marker to move it. Add point, then click a contour to add one.';
if ~hasProfilePoints
    statusMessage='No A02 profile picks; add interface points directly on the true-time contours.';
end
if isfile(editFile)
    statusMessage='Existing A03 points are preserved. Review their dates on the corrected true-time contours, then Save.';
end
uicontrol(fig,'Style','text','Units','normalized','Position',[0.035 0.945 0.10 0.035], ...
    'String','Interface to add:','HorizontalAlignment','left','BackgroundColor','w');
interfaceMenu=uicontrol(fig,'Style','popupmenu','Units','normalized','Position',[0.135 0.944 0.16 0.04], ...
    'String',names,'Value',1,'BackgroundColor','w');
uicontrol(fig,'Style','pushbutton','Units','normalized','Position',[0.31 0.944 0.10 0.04], ...
    'String','Add point','Callback',@armAdd);
uicontrol(fig,'Style','pushbutton','Units','normalized','Position',[0.42 0.944 0.08 0.04], ...
    'String','Save','Callback',@savePoints);
statusText=uicontrol(fig,'Style','text','Units','normalized','Position',[0.52 0.94 0.44 0.045], ...
    'String',statusMessage, ...
    'HorizontalAlignment','left','BackgroundColor','w');

markerGroups=cell(1,3); addMode=false; dirty=false;
dragInterface=0; dragPoint=0; dragAxes=gobjects(1);
for j=1:3
    markerGroups{j}=cell(size(points{j},1),1);
    for p=1:size(points{j},1), makeCopies(j,p); end
end
fig.WindowButtonDownFcn=@onMouseDown;
fig.CloseRequestFcn=@onClose;

    function makeCopies(interfaceIdx,pointIdx)
        pos=points{interfaceIdx}(pointIdx,:); markerGroups{interfaceIdx}{pointIdx}=gobjects(1,4);
        for a=1:4
            markerGroups{interfaceIdx}{pointIdx}(a)=scatter(axesHandles(a),pos(1),pos(2),24,'o', ...
                'MarkerFaceColor',mutedColors{interfaceIdx},'MarkerEdgeColor',mutedColors{interfaceIdx}*0.72, ...
                'LineWidth',0.6,'HitTest','on','PickableParts','visible');
        end
    end

    function armAdd(~,~)
        addMode=true;
        set(statusText,'String',sprintf('Click a contour to add %s anywhere from %.2f to %.2f m.', ...
            names{interfaceMenu.Value},plotYLimits(1),plotYLimits(2)));
    end

    function onMouseDown(~,~)
        hit=hittest(fig); ax=ancestor(hit,'axes');
        if isempty(ax) || ~any(ax==axesHandles), return; end
        for jj=1:3
            for pp=1:numel(markerGroups{jj})
                group=markerGroups{jj}{pp};
                if any(group==hit)
                    dragInterface=jj; dragPoint=pp; dragAxes=ax; addMode=false;
                    fig.WindowButtonMotionFcn=@onMouseMove;
                    fig.WindowButtonUpFcn=@stopDrag;
                    set(statusText,'String',sprintf('Dragging %s point. Release to place it.',names{jj}));
                    return
                end
            end
        end
        if ~addMode, return; end
        cp=ax.CurrentPoint; pos=cp(1,1:2); activeInterface=interfaceMenu.Value;
        if pos(1)<commonX(1) || pos(1)>commonX(2) || ...
                pos(2)<plotYLimits(1) || pos(2)>plotYLimits(2)
            set(statusText,'String',sprintf('Click within the plot and depth range %.2f to %.2f m.', ...
                plotYLimits(1),plotYLimits(2)));
            return
        end
        points{activeInterface}(end+1,:)=pos;
        pointIdx=size(points{activeInterface},1); markerGroups{activeInterface}{pointIdx,1}=[];
        makeCopies(activeInterface,pointIdx); addMode=false; dirty=true;
        set(statusText,'String',sprintf('Added %s point. Drag markers to refine, then Save.',names{activeInterface}));
    end

    function onMouseMove(~,~)
        if dragInterface==0 || ~isgraphics(dragAxes), return; end
        cp=dragAxes.CurrentPoint; pos=cp(1,1:2); currentInterface=dragInterface;
        pos(1)=min(max(pos(1),commonX(1)),commonX(2));
        pos(2)=min(max(pos(2),plotYLimits(1)),plotYLimits(2));
        points{currentInterface}(dragPoint,:)=pos;
        group=markerGroups{currentInterface}{dragPoint};
        for a=1:numel(group)
            if isgraphics(group(a)), set(group(a),'XData',pos(1),'YData',pos(2)); end
        end
        dirty=true;
    end

    function stopDrag(~,~)
        dragInterface=0; dragPoint=0; dragAxes=gobjects(1);
        fig.WindowButtonMotionFcn=''; fig.WindowButtonUpFcn='';
    end

    function savePoints(~,~)
        interface=strings(0,1); timeUTC=strings(0,1); depth_m=zeros(0,1);
        for saveIdx=1:3
            q=points{saveIdx};
            if isempty(q), continue; end
            d=datetime(q(:,1),'ConvertFrom','datenum','TimeZone','UTC');
            interface=[interface;repmat(string(names{saveIdx}),size(q,1),1)]; %#ok<AGROW>
            timeUTC=[timeUTC;string(datestr(d,'yyyy-mm-ddTHH:MM:SS'))]; %#ok<AGROW>
            depth_m=[depth_m;q(:,2)]; %#ok<AGROW>
        end
        pointTable=table(interface,timeUTC,depth_m);
        pointTable=sortrows(pointTable,{'interface','timeUTC'});
        save(fullfile(selectionDir,buoyID+'_A03_interfaces.mat'),'pointTable','buoyID','plotYLimits','-v7');
        writetable(pointTable,editFile);
        dirty=false; set(statusText,'String',sprintf('Saved %d interface markers to %s.',height(pointTable),editFile));
    end

    function onClose(~,~)
        if dirty
            answer=questdlg('Save the current interface edits before closing?','Unsaved interface edits', ...
                'Save','Discard','Cancel','Save');
            if isempty(answer) || strcmp(answer,'Cancel'), return; end
            if strcmp(answer,'Save'), savePoints([],[]); end
        end
        delete(fig);
    end
end

function plotGriddedCells(ax,timeCenters,depthCenters,C)
% Draw measured values as flat cells at their actual irregular timestamps.
xEdges=centersToEdges(timeCenters(:)');
zEdges=centersToEdges(depthCenters(:)');
if size(C,2)~=numel(timeCenters)||size(C,1)~=numel(depthCenters)
    error('Data matrix size does not match the time/depth vectors.');
end
Cpad=[C,C(:,end);C(end,:),C(end,end)];
pcolor(ax,xEdges,zEdges,Cpad);
shading(ax,'flat');
end

function edges=centersToEdges(centers)
centers=double(centers(:)');
if isempty(centers), edges=[]; return; end
if numel(centers)==1, edges=centers+[-0.5 0.5]; return; end
d=diff(centers);
if any(~isfinite(d))||any(d<=0)
    error('Plot coordinates must be finite and strictly increasing.');
end
edges=[centers(1)-d(1)/2,(centers(1:end-1)+centers(2:end))/2,centers(end)+d(end)/2];
end
function limits=robustLimits(X,pct,symmetric)
v=X(isfinite(X));
if isempty(v), limits=[-1 1]; return; end
if symmetric
    a=prctile(abs(v),pct(2)); if ~isfinite(a)||a==0, a=max(abs(v)); end
    if a==0, a=1; end; limits=[-a a];
else
    limits=prctile(v,pct); if limits(1)==limits(2), limits=limits+[-0.5 0.5]; end
end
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
