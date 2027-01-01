function S04b_plot_SIMBA_map_and_thickness(ncDir,plotDir,smoothingDays)
% S04B_PLOT_SIMBA_MAP_AND_THICKNESS Three-panel map and seasonal thickness.
% Reads only the exported NetCDF files. Panel (a) shows TS GPS buoy tracks
% in a north polar stereographic projection, colored by observation year.
% Panels (b,c) pool buoy years by calendar day and show mean +/- 1 SD.
% Every buoy-year contributes at most one daily value. February 29 is
% omitted. The plotted mean and SD use a centered 7-day running mean;
% the saved daily CSV contains the unsmoothed statistics.
% Requires Mapping Toolbox; uses cmocean thermal when available.
%
% S04b_plot_SIMBA_map_and_thickness
% S04b_plot_SIMBA_map_and_thickness([],[],0) % unsmoothed thickness panels

root=fileparts(mfilename('fullpath'));
if nargin<1||isempty(ncDir), ncDir=fullfile(root,'export_netcdf'); end
if nargin<2||isempty(plotDir), plotDir=fullfile(root,'plots'); end
if nargin<3||isempty(smoothingDays), smoothingDays=7; end
validateattributes(smoothingDays,{'numeric'},{'scalar','integer','nonnegative','<=',365});
if smoothingDays>0 && mod(smoothingDays,2)==0
    error('smoothingDays must be odd so the window is centered.');
end
if exist('axesm','file')~=2 || exist('plotm','file')~=2
    error('Mapping Toolbox is required for the stereographic map.');
end
if ~isfolder(ncDir), error('NetCDF folder not found: %s',ncDir); end
if ~isfolder(plotDir), mkdir(plotDir); end
files=dir(fullfile(ncDir,'*.nc'));
if isempty(files), error('No NetCDF files found in %s',ncDir); end

tracks=cell(numel(files),1);
allYears=[]; allDay=[]; allSnow=[]; allIce=[];
nTracks=0; nThickness=0;
for k=1:numel(files)
    file=fullfile(files(k).folder,files(k).name);
    try
        t=double(ncread(file,'time_temperature')); t=t(:);
        lat=double(ncread(file,'latitude_temperature')); lat=lat(:);
        lon=double(ncread(file,'longitude_temperature')); lon=lon(:);
        snow=double(ncread(file,'snow_thickness_temperature')); snow=snow(:);
        ice=double(ncread(file,'ice_thickness_temperature')); ice=ice(:);
        if any([numel(lat),numel(lon),numel(snow),numel(ice)]~=numel(t))
            error('GPS, thickness, and time lengths differ.');
        end
        validGps=isfinite(t)&isfinite(lat)&isfinite(lon) & ...
            lat>=-90&lat<=90&lon>=-180&lon<=360;
        tg=t(validGps); lt=lat(validGps); ln=lon(validGps);
        if ~isempty(tg)
            [tg,order]=sort(tg); lt=lt(order); ln=ln(order);
            yy=year(datetime(1970,1,1,'TimeZone','UTC')+days(tg));
            tracks{k}=struct('time',tg,'latitude',lt,'longitude',ln,'year',yy);
            allYears=[allYears;yy]; %#ok<AGROW>
            nTracks=nTracks+1;
        end

        validTime=isfinite(t);
        if ~any(validTime), continue; end
        v=datevec(datenum(1970,1,1)+t(validTime));
        yr=v(:,1); month=v(:,2); day=v(:,3);
        keep=~(month==2&day==29);
        yr=yr(keep); month=month(keep); day=day(keep);
        snow=snow(validTime); snow=snow(keep);
        ice=ice(validTime); ice=ice(keep);
        snow(snow<0)=NaN; ice(ice<0)=NaN;
        if isempty(yr), continue; end
        dayOfYear=datenum(2001*ones(size(month)),month,day)-datenum(2001,1,0);
        group=findgroups(yr,dayOfYear);
        allDay=[allDay;splitapply(@(x)x(1),dayOfYear,group)]; %#ok<AGROW>
        allSnow=[allSnow;splitapply(@(x)mean(x,'omitnan'),snow,group)]; %#ok<AGROW>
        allIce=[allIce;splitapply(@(x)mean(x,'omitnan'),ice,group)]; %#ok<AGROW>
        nThickness=nThickness+1;
    catch ME
        warning('%s: could not read NetCDF data: %s',files(k).name,ME.message);
    end
end
if isempty(allYears), error('No valid buoy GPS coordinates were found.'); end
if isempty(allDay), error('No usable thickness records were found.'); end

[meanSnow,stdSnow,nSnow]=dailyStats(allDay,allSnow);
[meanIce,stdIce,nIce]=dailyStats(allDay,allIce);
calendarDate=(datetime(2001,1,1)+days(0:364))';
summary=table((1:365)',string(datestr(calendarDate,'mm-dd')), ...
    nSnow,meanSnow,stdSnow,nIce,meanIce,stdIce, ...
    'VariableNames',{'dayOfYear','monthDay','nSnowBuoyYears', ...
    'meanSnow_m','stdSnow_m','nIceBuoyYears','meanIce_m','stdIce_m'});
csvFile=fullfile(plotDir,'SIMBA_map_and_seasonal_thickness_daily.csv');
writetable(summary,csvFile);

firstYear=min(allYears); lastYear=max(allYears);
years=firstYear:lastYear;
cmoceanDir=fullfile(root,'third_party','cmocean');
if exist('cmocean','file')~=2 && isfile(fullfile(cmoceanDir,'cmocean.m'))
    addpath(cmoceanDir);
end
if exist('cmocean','file')==2
    palette=cmocean('thermal',256);
else
    warning('cmocean.m was not found; using MATLAB turbo instead.');
    palette=turbo(256);
end
colors=palette(round(linspace(16,220,numel(years))),:);

fig=figure('Color','w','Position',[60 50 1750 1000]);
mapAx=axes('Parent',fig,'Position',[0.04 0.14 0.50 0.77]);
axes(mapAx);
axesm('stereo','Origin',[90 -45 0],'MapLatLimit',[65 90], ...
    'Frame','on','Grid','on','MLineLocation',45,'PLineLocation',10, ...
    'MeridianLabel','on','ParallelLabel','on','MLabelParallel',65, ...
    'FontSize',9);
setm(mapAx,'FEdgeColor',[0.45 0.45 0.45], ...
    'GColor',[0.70 0.73 0.75],'GLineStyle',':');
hold(mapAx,'on');
try
    geoshow(mapAx,'landareas.shp','FaceColor',[0.92 0.92 0.89], ...
        'EdgeColor',[0.60 0.62 0.62]);
catch
    load coastlines
    plotm(coastlat,coastlon,'Color',[0.55 0.57 0.57],'LineWidth',0.6);
end
for k=1:numel(tracks)
    tr=tracks{k};
    if isempty(tr), continue; end
    breaks=[true;diff(tr.year)~=0 | diff(tr.time)>10];
    starts=find(breaks); stops=[starts(2:end)-1;numel(tr.time)];
    for j=1:numel(starts)
        idx=starts(j):stops(j);
        color=colors(tr.year(idx(1))-firstYear+1,:);
        if numel(idx)==1
            plotm(tr.latitude(idx),tr.longitude(idx),'.', ...
                'Color',color,'MarkerSize',5);
        else
            plotm(tr.latitude(idx),tr.longitude(idx),'-', ...
                'Color',color,'LineWidth',1.0);
        end
    end
end
colormap(mapAx,colors);
clim(mapAx,[firstYear-0.5 lastYear+0.5]);
cb=colorbar(mapAx,'southoutside');
cb.Position=[0.13 0.075 0.32 0.023];
cb.Ticks=years;
cb.FontSize=8;
cb.Label.String='Observation year';
title(mapAx,'Buoy GPS tracks');
panelLabel(mapAx,'(a)');

x=datenum(calendarDate);
snowAx=axes('Parent',fig,'Position',[0.55 0.57 0.42 0.34]);
plotThicknessPanel(snowAx,x,circularRunningMean(meanSnow,smoothingDays), ...
    circularRunningMean(stdSnow,smoothingDays),nSnow, ...
    [0.59 0.30 0.55],'Snow thickness','Snow thickness (m)');
panelLabel(snowAx,'(b)');
iceAx=axes('Parent',fig,'Position',[0.55 0.13 0.42 0.34]);
plotThicknessPanel(iceAx,x,circularRunningMean(meanIce,smoothingDays), ...
    circularRunningMean(stdIce,smoothingDays),nIce, ...
    [0.10 0.40 0.67],'Sea-ice thickness','Sea-ice thickness (m)');
panelLabel(iceAx,'(c)');

if smoothingDays>0
    smoothText=sprintf('%d-day running mean',smoothingDays);
else
    smoothText='unsmoothed';
end
annotation(fig,'textbox',[0.22 0.94 0.56 0.045], ...
    'String',sprintf('SIMBA buoy tracks and seasonal thickness | %d NetCDF files | %s', ...
    nThickness,smoothText), ...
    'EdgeColor','none','HorizontalAlignment','center', ...
    'FontSize',16,'FontWeight','bold');
pngFile=fullfile(plotDir,'SIMBA_map_and_seasonal_thickness.png');
exportgraphics(fig,pngFile,'Resolution',200);
close(fig);
fprintf('Read %d GPS tracks and %d thickness records from %d NetCDF files.\n', ...
    nTracks,nThickness,numel(files));
fprintf('Saved %s\nSaved %s\n',pngFile,csvFile);
end

function [mu,sd,n]=dailyStats(dayIndex,value)
mu=nan(365,1); sd=nan(365,1); n=zeros(365,1);
for d=1:365
    v=value(dayIndex==d&isfinite(value));
    n(d)=numel(v);
    if n(d)>=1, mu(d)=mean(v); end
    if n(d)>=2, sd(d)=std(v,0); end
end
end

function smoothed=circularRunningMean(values,window)
if window==0, smoothed=values; return; end
n=numel(values); radius=(window-1)/2;
smoothed=nan(size(values));
for d=1:n
    idx=mod((d-radius:d+radius)-1,n)+1;
    v=values(idx); v=v(isfinite(v));
    if ~isempty(v), smoothed(d)=mean(v); end
end
end

function plotThicknessPanel(ax,x,mu,sd,n,color,panelTitle,yLabel)
hold(ax,'on');
hasBand=isfinite(mu)&isfinite(sd);
edge=diff([false;hasBand;false]);
starts=find(edge==1); stops=find(edge==-1)-1;
bandHandle=gobjects(0);
for k=1:numel(starts)
    idx=(starts(k):stops(k))';
    if numel(idx)<2, continue; end
    lower=max(0,mu(idx)-sd(idx)); upper=mu(idx)+sd(idx);
    h=fill(ax,[x(idx);flipud(x(idx))],[lower;flipud(upper)],color, ...
        'FaceAlpha',0.24,'EdgeColor','none');
    if isempty(bandHandle), bandHandle=h;
    else, h.HandleVisibility='off'; end
end
meanHandle=plot(ax,x,mu,'-','Color',color,'LineWidth',2.2);
ax.XTick=[datenum(2001,1:12,1),datenum(2002,1,1)];
ax.XTickLabel={'Jan','Feb','Mar','Apr','May','Jun', ...
    'Jul','Aug','Sep','Oct','Nov','Dec','Jan'};
xlim(ax,[x(1),datenum(2002,1,1)]);
upper=mu+sd; upper(~isfinite(upper))=mu(~isfinite(upper));
top=max(upper,[],'omitnan');
if isfinite(top)&&top>0, ylim(ax,[0,top*1.08]); end
grid(ax,'on'); ax.GridAlpha=0.15; box(ax,'on');
ylabel(ax,yLabel);
title(ax,sprintf('%s (daily sample count: %d-%d)',panelTitle, ...
    min(n(n>0)),max(n)));
if isempty(bandHandle), legend(ax,meanHandle,'Mean','Location','best');
else, legend(ax,[meanHandle,bandHandle],{'Mean','+/-1 SD'},'Location','best'); end
end

function panelLabel(ax,label)
text(ax,0.015,0.96,label,'Units','normalized', ...
    'FontSize',15,'FontWeight','bold','VerticalAlignment','top', ...
    'BackgroundColor','white','Margin',2,'Clipping','off');
end
