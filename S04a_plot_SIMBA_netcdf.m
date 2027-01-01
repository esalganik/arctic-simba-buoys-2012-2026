function S04a_plot_SIMBA_netcdf(buoyFilter,ncDir,plotDir)
% S04A_PLOT_SIMBA_NETCDF Plot the four analysis panels from NetCDF alone.
% Display colors interpolate between real observation times and sensor depths.
% S04a_plot_SIMBA_netcdf() plots every exported buoy.
% S04a_plot_SIMBA_netcdf('2012T29') plots one buoy.
% Optional ncDir and plotDir permit use with copied NetCDF files.

if nargin<1, buoyFilter=''; end
root=fileparts(mfilename('fullpath'));
if nargin<2||isempty(ncDir), ncDir=fullfile(root,'export_netcdf'); end
if nargin<3||isempty(plotDir), plotDir=fullfile(root,'plots','netcdf_interface_overviews'); end
if ~isfolder(ncDir), error('NetCDF folder not found: %s',ncDir); end
if ~isfolder(plotDir), mkdir(plotDir); end
files=dir(fullfile(ncDir,'*.nc'));
if strlength(string(buoyFilter))>0
    files=files(strcmpi(erase({files.name},'.nc'),string(buoyFilter)));
end
if isempty(files), warning('No matching NetCDF buoy files found in %s.',ncDir); return; end

vik=decodeMap('001261011462011563011764011865011A66021C67021D68021F6902206A02226B02236C02256D02276E02286F022A70022B71022D72022E7302307402317502337602347702367802377902397A023A7B033C7C033E7D033F7E03417F034280034481034582034783034984034A85044C86044D87044F8805518905528A06548B06568C07578D08598F095B900B5D910C5E920E6093106294116496136697156798176999196B9A1C6D9C1E6F9D20719E2373A02575A12877A22B79A42D7BA5307DA6337FA83681A93983AB3C85AC3F87AD4289AF458BB0488DB24B90B34E92B45194B65496B75798B95A9ABA5D9CBB619EBD64A0BE67A2C06AA4C16DA6C271A8C474AAC577ACC67AAEC87DB0C980B2CA84B4CC87B6CD8AB8CE8DBAD090BCD194BED297C0D49AC2D59DC4D6A0C5D8A3C7D9A7C9DAAACBDCADCDDDB0CFDEB3D1DFB6D3E1BAD5E2BDD6E3C0D8E4C3DAE5C6DBE6C9DDE7CCDFE8CFE0E8D2E1E9D5E3E9D8E4E9DBE5E9DEE6E9E0E6E9E2E7E8E5E7E8E7E7E7E8E7E5EAE6E4EBE6E2ECE5E0EDE4DEEEE3DCEEE1DAEEE0D8EEDED5EEDDD3EEDBD0EED9CDEDD7CBEDD5C8ECD3C5ECD1C3EBD0C0EACEBDE9CCBAE9CAB8E8C8B5E7C6B2E6C4B0E5C1ADE4BFAAE4BEA8E3BCA5E2BAA2E1B8A0E0B69DDFB49ADFB298DEB095DDAE93DCAC90DBAA8DDBA88BDAA688D9A486D8A283D7A081D69F7ED69D7CD59B79D49977D39774D39572D29470D1926DD0906BCF8E68CF8C66CE8B64CD8961CC875FCC855DCB835ACA8258C98056C97E53C87C51C77B4FC6794CC6774AC57548C47445C37243C27041C26E3FC16D3CC06B3ABF6938BE6736BE6533BD6431BC622FBB602DBA5E2AB85C28B75A26B65824B55521B3531FB2511DB04F1BAF4C18AD4A16AB4814A94512A74310A5400FA33E0DA13C0B9F390A9C37099A3508983307963107942F06912D068F2B068D29068B2706892606872406852206832106811F067F1E067E1D067C1B067A1A067818067617067415067314067113076F11076D10076C0E076A0D07680C07670A076509076307076206076004085E03085D02085B0108590008');
oslo=decodeMap('FFFFFFFDFDFEFCFCFCFAFAFBF9F9F9F7F7F8F6F6F6F4F4F5F3F3F4F1F1F2EFF0F1EEEEEFECEDEEEBECEDE9EAEBE8E9EAE6E7E9E5E6E7E3E4E6E2E3E5E0E1E4DEE0E2DDDEE1DBDDE0DADCDFD8DADED7D9DDD5D8DCD4D6DBD2D5DAD1D3D9CFD2D8CED1D7CCD0D6CACED5C9CDD4C7CCD3C6CBD3C5C9D2C3C8D1C2C7D1C0C6D0BFC5CFBDC4CFBCC3CEBAC2CEB9C1CDB8BFCDB6BECDB5BDCCB4BDCCB2BCCCB1BBCBB0BACBAEB9CBADB8CBACB7CAAAB6CAA9B5CAA8B4CAA7B4CAA5B3CAA4B2CAA3B1CAA2B0CAA0AFC99FAFC99EAEC99DADC99CACC99AACC999ABC998AAC997A9C996A9C994A8C993A7C992A6C991A6C990A5C98EA4C98DA3C98CA3C98BA2C98AA1CA89A0CA87A0CA869FCA859ECA849ECA839DCA819CCA809BCA7F9BCA7E9ACA7D99CA7B98CA7A98CA7997CA7896C97795C97594C97494C97393C97292C97091C96F90C96E90C86C8FC86B8EC86A8DC8688CC7678BC7658AC76489C66388C66187C56086C55E85C45C84C35B83C35982C25881C1567FC0547EBF537DBE517CBD507BBC4E7ABB4C78BA4B77B94976B84775B64673B54472B34371B24170B1406EAF3E6DAE3D6CAC3B6BAB3A6AA93869A83767A63666A43465A33364A13263A031629E30619C2F609B2E5F992D5E982C5D962B5C942A5B93295A9128599027588E26578C26568B255589245488235386235285225183215081214F80204E7E204D7D1F4C7B1E4B7A1E4A781D49761D48751C48731C47721B46701B456F1A446D1A436C19426A194169194067183F66183E64173D63173C61173B60163B5E163A5D15395B15385A15375814365714355514345414335213325113324F13314E12304C122F4B122E4A122D48112C47112B45112B44112A4310294110284010273E10263D10263C0F253A0F24390F23370F22360F21350F21330E20320E1F310E1E2F0E1E2E0E1D2D0E1C2C0E1B2A0D1B290D1A280D19270D19250D18240D17230D16220C16200C151F0B141E0B131D0B131C0A121B091119091018080F17080E16070D15060C13060B12050A1005090F04080D04070B030609020507020405010203010101');
colors={[204 121 167]/255,[58 174 140]/255,[245 174 16]/255};
titles={'In situ temperature (deg C)','Vertical temperature gradient (deg C m^{-1})', ...
    'HEAT030 temperature (deg C)','HEAT030 time derivative (deg C/day)'};

for ib=1:numel(files)
    buoyID=string(erase(files(ib).name,'.nc'));
    file=fullfile(files(ib).folder,files(ib).name);
    try
        ref=double(ncreadatt(file,'/','initial_snow_ice_depth_below_sensor1_m'));
        z=double(ncread(file,'depth'));
        z=z(:)'+ref; % A05 uses sensor 1 as z=0.
        tT=ncTime(file,'time_temperature');
        tH=ncTime(file,'time_heating030');
        T=double(ncread(file,'temperature'));
        H=double(ncread(file,'temperature_change_30s'));
        if size(T,1)~=numel(tT)||size(T,2)~=numel(z)|| ...
                size(H,1)~=numel(tH)||size(H,2)~=numel(z)
            error('NetCDF temperature dimensions do not match time and depth.');
        end
        grad=verticalGradient(T,z);
        heatRate=timeDerivative(H,tH);
        times={tT,tT,tH,tH};
        data={T,grad,H,heatRate};
        limits={[-25 5],[-10 10],robustLimits(H,[1 99],false), ...
            robustLimits(heatRate,[2 98],true)};
        cmaps={vik,vik,oslo,oslo};

        manual=readManualPicks(file,ref);
        curves={zeros(0,2),zeros(0,2),zeros(0,2)};
        endTimes=nan(1,3);
        for j=1:3
            if ~isempty(manual{j}), endTimes(j)=manual{j}(end,1); end
        end
        latestEnd=max(endTimes,[],'omitnan');
        if isfinite(latestEnd)
            endTimes(endTimes>=latestEnd-3)=latestEnd;
        end
        firstTime=min([min(tT),min(tH)]);
        for j=1:3
            if isempty(manual{j})||~isfinite(endTimes(j))||endTimes(j)<firstTime, continue; end
            curveStart=min(firstTime,manual{j}(1,1));
            curves{j}=interpolateInterface(manual{j},curveStart,endTimes(j));
        end
        curves{1}=limitAirSnowToSnowIce(curves{1},curves{2});
        initial=initialInterfaces(file,ref);
        depths=initial(isfinite(initial));
        for j=1:3
            if ~isempty(manual{j}), depths=[depths,manual{j}(:,2)']; end %#ok<AGROW>
        end
        if isempty(depths), yMax=max(z); else, yMax=max(depths)+0.5; end
        yLimits=[0,max(yMax,0.5)];

        fig=figure('Visible','off','Color','w','Position',[60 60 1600 960]);
        layout=tiledlayout(fig,2,2,'TileSpacing','compact','Padding','compact');
        % Leave room for the figure title, month labels, caption and the
        % tick labels on the colorbars at the right edge.
        layout.Units='normalized'; layout.Position=[0.055 0.11 0.84 0.77];
        for k=1:4
            ax=nexttile(layout,k);
            plotInterpolatedSamples(ax,times{k},z,data{k}');
            hold(ax,'on'); set(ax,'YDir','reverse','Color',[0.88 0.88 0.88]);
            ylim(ax,yLimits); xlim(ax,[min(times{k})-3,max(times{k})]);
            colormap(ax,cmaps{k}); clim(ax,limits{k}); colorbar(ax);
            ylabel(ax,'Distance below sensor 1 (m)');
            title(ax,titles{k},'Interpreter','tex');
            datetick(ax,'x','mmm','keeplimits'); ax.XTickLabelRotation=0;
            for j=1:3
                if ~isempty(curves{j})
                    plot(ax,curves{j}(:,1),curves{j}(:,2),':','Color',colors{j}, ...
                        'LineWidth',3.0,'HandleVisibility','off');
                end
                if isfinite(initial(j))
                    scatter(ax,times{k}(1),initial(j),58,'d','MarkerFaceColor','w', ...
                        'MarkerEdgeColor',colors{j},'LineWidth',1.4,'HandleVisibility','off');
                end
            end
        end
        legendText='Interpolated interfaces: dotted lines';
        if any(isfinite(initial))
            legendText=[legendText '   |   Initial deployment interfaces: open diamonds'];
        end
        annotation(fig,'textbox',[0.03 0.015 0.94 0.04], ...
            'String',legendText, ...
            'EdgeColor','none','HorizontalAlignment','center','FontSize',10);
        annotation(fig,'textbox',[0.07 0.935 0.86 0.045], ...
            'String',sprintf('%s | SIMBA thermistor chain | sensor 1 at z=0; positive downward',buoyID), ...
            'EdgeColor','none','HorizontalAlignment','center', ...
            'VerticalAlignment','middle','FontSize',14,'Interpreter','none');
        outFile=fullfile(plotDir,buoyID+'_netcdf_interfaces.png');
        exportgraphics(fig,outFile,'Resolution',180); close(fig);
        fprintf('[%d/%d] %s: saved %s\n',ib,numel(files),buoyID,outFile);
    catch ME
        if exist('fig','var')&&isgraphics(fig), close(fig); end
        warning('%s: NetCDF plot failed: %s',buoyID,ME.message);
    end
end
fprintf('NetCDF overview plots are in %s\n',plotDir);
end

function t=ncTime(file,name)
% A06 time variables are days since 1970-01-01 00:00:00 UTC.
t=double(ncread(file,name));
t=datenum(1970,1,1)+t(:);
end

function value=readAttribute(file,name)
try, value=double(ncreadatt(file,'/',name));
catch, value=NaN; end
end

function points=readManualPicks(file,ref)
points={zeros(0,2),zeros(0,2),zeros(0,2)};
try, t=ncTime(file,'time_manual');
catch, return; end
names={'manual_air_snow_interface_depth','manual_snow_ice_interface_depth', ...
    'manual_ice_water_interface_depth'};
for j=1:3
    try
        y=double(ncread(file,names{j}));
        y=y(:)+ref;
        good=isfinite(t)&isfinite(y);
        q=sortrows([t(good),y(good)],1);
        if ~isempty(q)
            [uniqueTime,~,group]=unique(q(:,1),'stable');
            points{j}=[uniqueTime,accumarray(group,q(:,2),[],@mean)];
        end
    catch
        % An interface with no manual picks has no variable in the NC file.
    end
end
end

function initial=initialInterfaces(file,referenceDepth)
% Place initial deployment thicknesses relative to the snow-ice interface.
% The plot uses sensor 1 as z=0, so convert the NetCDF snow-ice reference
% back to that coordinate system before applying thickness offsets.
initial=nan(1,3);
snow=readAttribute(file,'initial_snow_depth_m');
ice=readAttribute(file,'initial_ice_thickness_m');
freeboard=readAttribute(file,'initial_ice_freeboard_m');
seaID=readAttribute(file,'initial_sea_surface_sensor_id');
airID=readAttribute(file,'initial_air_snow_sensor_id');
snowIceID=readAttribute(file,'initial_snow_ice_sensor_id');
iceWaterID=readAttribute(file,'initial_ice_water_sensor_id');
if isfinite(seaID)
    seaZ=(seaID-1)*0.02;
    if isfinite(freeboard), initial(2)=seaZ-freeboard; end
    if isfinite(freeboard)&&isfinite(snow), initial(1)=seaZ-freeboard-snow; end
    if isfinite(ice), initial(3)=seaZ+ice; end
end
if isfinite(airID), initial(1)=(airID-1)*0.02; end
if isfinite(snowIceID), initial(2)=(snowIceID-1)*0.02; end
if isfinite(iceWaterID), initial(3)=(iceWaterID-1)*0.02; end
if ~isfinite(initial(2))&&isfinite(referenceDepth)
    initial(2)=referenceDepth;
end
if ~isfinite(initial(1))&&isfinite(initial(2))&&isfinite(snow)
    initial(1)=initial(2)-snow;
end
if ~isfinite(initial(3))&&isfinite(initial(2))&&isfinite(ice)
    initial(3)=initial(2)+ice;
end
end

function curve=interpolateInterface(points,startTime,endTime)
% Same PCHIP and linear endpoint extrapolation as A05.
x=points(:,1); y=points(:,2);
if numel(x)==1
    grid=[startTime;x;endTime];
    curve=[grid,repmat(y,3,1)];
    curve=unique(curve,'rows','stable');
    return
end
n=max(2,ceil((endTime-startTime)*4)+1);
xq=linspace(startTime,endTime,n)';
xq=unique([xq;x(x>=startTime & x<=endTime)],'sorted');
yq=nan(size(xq)); inside=xq>=x(1)&xq<=x(end);
yq(inside)=interp1(x,y,xq(inside),'pchip');
left=xq<x(1); right=xq>x(end);
leftSlope=(y(2)-y(1))/(x(2)-x(1));
rightSlope=(y(end)-y(end-1))/(x(end)-x(end-1));
yq(left)=y(1)+(xq(left)-x(1))*leftSlope;
yq(right)=y(end)+(xq(right)-x(end))*rightSlope;
curve=[xq,yq];
end

function airSnow=limitAirSnowToSnowIce(airSnow,snowIce)
if isempty(airSnow)||isempty(snowIce), return; end
snowKnots=snowIce(:,1);
snowKnots=snowKnots(snowKnots>=airSnow(1,1)&snowKnots<=airSnow(end,1));
x=unique([airSnow(:,1);snowKnots]);
airDepth=interp1(airSnow(:,1),airSnow(:,2),x,'linear');
snowDepth=interp1(snowIce(:,1),snowIce(:,2),x,'linear',NaN);
overlap=isfinite(snowDepth);
airDepth(overlap)=min(airDepth(overlap),snowDepth(overlap));
airSnow=[x,airDepth];
end

function grad=verticalGradient(T,z)
% Reproduce A01's constant thermistor offset correction and gradient.
local=movmedian(T,9,2,'omitnan','Endpoints','shrink');
offset=median(T-local,1,'omitnan');
corrected=T-offset;
grad=nan(size(T));
for it=1:size(T,1)
    good=isfinite(corrected(it,:));
    if nnz(good)>=2
        grad(it,good)=gradient(corrected(it,good),z(good));
    end
end
end

function D=timeDerivative(X,t)
% Derivative uses the actual, possibly irregular, NetCDF time axis.
x=t-t(1); D=nan(size(X));
if numel(x)<2, return; end
for j=1:size(X,2)
    good=isfinite(x)&isfinite(X(:,j));
    if nnz(good)>=2, D(good,j)=gradient(X(good,j),x(good)); end
end
end

function limits=robustLimits(X,pct,symmetric)
v=X(isfinite(X));
if isempty(v), limits=[-1 1]; return; end
if symmetric
    a=prctile(abs(v),pct(2));
    if ~isfinite(a)||a==0, a=max(abs(v)); end
    if a==0, a=1; end
    limits=[-a a];
else
    limits=prctile(v,pct);
    if limits(1)==limits(2), limits=limits+[-0.5 0.5]; end
end
end

function plotInterpolatedSamples(ax,timeCenters,depthCenters,C)
% Interpolate only the displayed colors. Surface vertices use the true
% observation times and sensor depths; the NetCDF samples are unchanged.
t=double(timeCenters(:)'); z=double(depthCenters(:)');
if size(C,2)~=numel(t)||size(C,1)~=numel(z)
    error('Data matrix size does not match the time/depth vectors.');
end
xEdges=centersToEdges(t);
zEdges=centersToEdges(z);
xNodes=[xEdges(1),t,xEdges(end)];
zNodes=[zEdges(1),z,zEdges(end)];
values=C([1,1:size(C,1),size(C,1)], ...
    [1,1:size(C,2),size(C,2)]);
surfaceHandle=pcolor(ax,xNodes,zNodes,values);
set(surfaceHandle,'FaceColor','interp','EdgeColor','none');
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

function map=decodeMap(hex)
bytes=sscanf(hex,'%2x');
map=reshape(double(bytes)/255,3,[])';
end
