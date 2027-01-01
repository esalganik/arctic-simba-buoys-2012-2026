function S01a_read_deployment_PDFs(sourceRoot)
% Read deployment PDFs separately from the clean CSV importer S01b.
% Writes a complete PDF-only summary and fills missing values in
% deployment_metadata.csv without overwriting existing manual corrections.
clc
outputRoot=fileparts(mfilename('fullpath'));
if nargin<1 || isempty(sourceRoot)
    sourceRoot=getenv('SIMBA_SOURCE_ROOT');
    if isempty(sourceRoot)
        sourceRoot=fullfile(fileparts(outputRoot),'datasets','Sea_ice_portal_SIMBA');
    end
end
dz=0.02;
if ~isfolder(sourceRoot), error('Dataset folder not found: %s',sourceRoot); end
if ~isfolder(outputRoot), mkdir(outputRoot); end
folders=dir(fullfile(sourceRoot,'*_data')); n=numel(folders);
fprintf('Reading deployment PDFs for %d buoy folder(s)...\n',n); totalTimer=tic;
buoyID=strings(n,1); initialSnowDepth_m=nan(n,1); initialIceThickness_m=nan(n,1);
initialFreeboard_m=nan(n,1); sensorSeaSurface_ID=nan(n,1); sensorAirSnow_ID=nan(n,1);
sensorSnowIce_ID=nan(n,1); sensorIceWater_ID=nan(n,1);
initialAirSnow_m=nan(n,1); initialSnowIce_m=nan(n,1); initialWaterline_m=nan(n,1); initialIceWater_m=nan(n,1);
readCount=0; failedCount=0; missingCount=0;
for k=1:n
    buoyID(k)=extractBefore(string(folders(k).name),'_data');
    pdfFile=fullfile(folders(k).folder,folders(k).name,[char(buoyID(k)) '_deployment.pdf']);
    fprintf('[%d/%d] %s: ',k,n,buoyID(k)); oneTimer=tic;
    if ~isfile(pdfFile), missingCount=missingCount+1; fprintf('PDF missing.\n'); continue; end
    try
        D=readDeploymentPDFFields(readDeploymentPDFText(pdfFile));
        readCount=readCount+1;
    catch ME
        failedCount=failedCount+1; fprintf('FAILED after %.2f s: %s\n',toc(oneTimer),ME.message); continue
    end
    initialSnowDepth_m(k)=D.initialSnowDepth_m; initialIceThickness_m(k)=D.initialIceThickness_m;
    initialFreeboard_m(k)=D.initialFreeboard_m; sensorSeaSurface_ID(k)=D.sensorSeaSurface_ID;
    sensorAirSnow_ID(k)=D.sensorAirSnow_ID; sensorSnowIce_ID(k)=D.sensorSnowIce_ID;
    sensorIceWater_ID(k)=D.sensorIceWater_ID;
    I=deploymentInterfaces(D,dz);
    initialAirSnow_m(k)=I.airSnow_m; initialSnowIce_m(k)=I.snowIce_m;
    initialWaterline_m(k)=I.waterline_m; initialIceWater_m(k)=I.iceWater_m;
    fprintf(['read %.2f s | snow=%s m ice=%s m freeboard=%s m | sensors air/snow/sea/ice-water=%s/%s/%s/%s | ' ...
        'interfaces air-snow/snow-ice/waterline/ice-water=%s/%s/%s/%s m\n'], ...
        toc(oneTimer),fmt(D.initialSnowDepth_m,'%.3f'),fmt(D.initialIceThickness_m,'%.3f'),fmt(D.initialFreeboard_m,'%.3f'), ...
        fmt(D.sensorAirSnow_ID,'%.0f'),fmt(D.sensorSnowIce_ID,'%.0f'),fmt(D.sensorSeaSurface_ID,'%.0f'),fmt(D.sensorIceWater_ID,'%.0f'), ...
        fmt(I.airSnow_m,'%.3f'),fmt(I.snowIce_m,'%.3f'),fmt(I.waterline_m,'%.3f'),fmt(I.iceWater_m,'%.3f'));
end
T=table(buoyID,initialSnowDepth_m,initialIceThickness_m,initialFreeboard_m, ...
    sensorSeaSurface_ID,sensorAirSnow_ID,sensorSnowIce_ID,sensorIceWater_ID, ...
    initialAirSnow_m,initialSnowIce_m,initialWaterline_m,initialIceWater_m);
pdfTable=fullfile(outputRoot,'deployment_pdf_metadata.csv'); writetable(T,pdfTable);
fprintf('PDF pass: %d read, %d failed, %d missing. Total %.2f s.\nSaved full PDF table: %s\n', ...
    readCount,failedCount,missingCount,toc(totalTimer),pdfTable);
mergeMissingMetadata(T,fullfile(outputRoot,'deployment_metadata.csv'));
end

function mergeMissingMetadata(T,metadataFile)
fields={'initialSnowDepth_m','initialIceThickness_m','initialFreeboard_m','sensorSeaSurface_ID', ...
    'sensorAirSnow_ID','sensorSnowIce_ID','sensorIceWater_ID'};
if isfile(metadataFile)
    M=readtable(metadataFile,'TextType','string');
else
    M=table(strings(0,1), 'VariableNames',{'buoyID'});
end
if ~ismember('buoyID',M.Properties.VariableNames), M.buoyID=strings(height(M),1); end
for q=1:numel(fields)
    f=fields{q};
    if ~ismember(f,M.Properties.VariableNames), M.(f)=nan(height(M),1); end
end
nFilled=0; nConflict=0;
for k=1:height(T)
    row=find(M.buoyID==T.buoyID(k),1);
    if isempty(row)
        row=height(M)+1; M.buoyID(row,1)=T.buoyID(k);
        for q=1:numel(fields), M.(fields{q})(row,1)=NaN; end
    end
    for q=1:numel(fields)
        f=fields{q}; imported=T.(f)(k);
        if isfinite(imported)
            if ~isfinite(M.(f)(row))
                M.(f)(row)=imported; nFilled=nFilled+1;
            elseif M.(f)(row)~=imported
                nConflict=nConflict+1;
            end
        end
    end
end
writetable(M,metadataFile);
fprintf('Deployment metadata updated: %d missing value(s) filled; %d existing value(s) kept where PDF differs.\n',nFilled,nConflict);
end

function I=deploymentInterfaces(D,dz)
I=struct('airSnow_m',NaN,'snowIce_m',NaN,'waterline_m',NaN,'iceWater_m',NaN);
% Convert sensor IDs to depth below sensor 1 (positive downward). The
% deployment diagram defines sea surface as the waterline; freeboard locates
% the snow-ice interface above it, snow depth locates air-snow, and ice
% thickness locates ice-water below it.
if isfinite(D.sensorAirSnow_ID), I.airSnow_m=(D.sensorAirSnow_ID-1)*dz; end
if isfinite(D.sensorSnowIce_ID), I.snowIce_m=(D.sensorSnowIce_ID-1)*dz; end
if isfinite(D.sensorSeaSurface_ID), I.waterline_m=(D.sensorSeaSurface_ID-1)*dz; end
if isfinite(D.sensorIceWater_ID), I.iceWater_m=(D.sensorIceWater_ID-1)*dz; end
if isfinite(I.waterline_m) && isfinite(D.initialFreeboard_m)
    if ~isfinite(I.snowIce_m), I.snowIce_m=I.waterline_m-D.initialFreeboard_m; end
    if ~isfinite(I.iceWater_m) && isfinite(D.initialIceThickness_m)
        I.iceWater_m=I.waterline_m+D.initialIceThickness_m;
    end
end
if ~isfinite(I.snowIce_m) && isfinite(I.airSnow_m) && isfinite(D.initialSnowDepth_m)
    I.snowIce_m=I.airSnow_m+D.initialSnowDepth_m;
end
if ~isfinite(I.airSnow_m) && isfinite(I.snowIce_m) && isfinite(D.initialSnowDepth_m)
    I.airSnow_m=I.snowIce_m-D.initialSnowDepth_m;
end
if ~isfinite(I.iceWater_m) && isfinite(I.snowIce_m) && isfinite(D.initialIceThickness_m)
    I.iceWater_m=I.snowIce_m+D.initialIceThickness_m;
end
end

function out=fmt(value,spec)
if isfinite(value), out=sprintf(spec,value); else, out='n/a'; end
end
function text=readDeploymentPDFText(pdfFile)
% Use extractFileText when available; otherwise read the PDF text operators
% directly so the CSV importer does not require Text Analytics Toolbox.
if exist('extractFileText','file')==2
    raw=extractFileText(pdfFile);
    text=char(join(string(raw),' '));
    return
end
fid=fopen(pdfFile,'r');
if fid<0, error('Could not open deployment PDF: %s',pdfFile); end
closer=onCleanup(@()fclose(fid));
bytes=fread(fid,Inf,'*uint8')';
raw=char(bytes);
parts={};
[streamStarts,streamEnds]=regexp(raw,'(?m)^stream','start','end');
endStarts=regexp(raw,'endstream','start');
endIndex=1;
for k=1:numel(streamStarts)
    while endIndex<=numel(endStarts) && endStarts(endIndex)<=streamEnds(k), endIndex=endIndex+1; end
    if endIndex>numel(endStarts), continue; end
    i1=streamEnds(k)+1; i2=endStarts(endIndex)-1;
    endIndex=endIndex+1;
    if i2<i1, continue; end
    streamBytes=bytes(i1:i2);
    while ~isempty(streamBytes) && (streamBytes(1)==10 || streamBytes(1)==13), streamBytes(1)=[]; end
    while ~isempty(streamBytes) && (streamBytes(end)==10 || streamBytes(end)==13)
        streamBytes(end)=[];
    end
    dictStart=max(1,streamStarts(k)-1000);
    priorEndObj=strfind(raw(1:streamStarts(k)-1),'endobj');
    if ~isempty(priorEndObj), dictStart=priorEndObj(end)+numel('endobj'); end
    dict=raw(dictStart:streamStarts(k)-1);
    % Skip large streams that cannot contain the report text.
    if contains(dict,'/Subtype /Image') || contains(dict,'/FontFile') || contains(dict,'/Length1') || ...
            contains(dict,'/DCTDecode') || contains(dict,'/JPXDecode') || ...
            contains(dict,'/CCITTFaxDecode') || contains(dict,'/JBIG2Decode')
        continue
    end
    try
        if contains(dict,'/ASCII85Decode')
            streamBytes=decodePdfAscii85(streamBytes);
        end
        if contains(dict,'/FlateDecode')
            streamBytes=inflatePdfStream(streamBytes);
        end
        p=pdfTextOperators(char(streamBytes));
        if ~isempty(p), parts{end+1}=p; end %#ok<AGROW>
    catch
        % Ignore non-text or unsupported streams; continue through the PDF.
    end
end
if isempty(parts)
    error('No readable PDF text operators were found in %s.',pdfFile);
end
text=strjoin(parts,' ');
end

function decoded=decodePdfAscii85(input)
% Decode an ASCII85Decode stream filter (PDF variant, without <~ prefix).
data=uint8(input(:)');
out=uint8([]); group=zeros(1,5,'uint64'); n=0; value=uint64(0);
for k=1:numel(data)
    ch=data(k);
    if ch==9||ch==10||ch==12||ch==13||ch==32, continue; end
    if ch==126, break; end % ~> terminator
    if ch==122 && n==0 % z shorthand for four zero bytes
        out=[out uint8([0 0 0 0])]; %#ok<AGROW>
        continue
    end
    digit=double(ch)-33;
    if digit<0||digit>84, continue; end
    n=n+1; group(n)=uint64(digit);
    if n==5
        value=group(1)*uint64(52200625)+group(2)*uint64(614125)+group(3)*uint64(7225)+group(4)*uint64(85)+group(5);
        out=[out pdfAscii85Bytes(value,4)]; %#ok<AGROW>
        n=0;
    end
end
if n==1, error('Invalid final group in ASCII85 PDF stream.'); end
if n>1
    group(n+1:5)=84;
    value=group(1)*uint64(52200625)+group(2)*uint64(614125)+group(3)*uint64(7225)+group(4)*uint64(85)+group(5);
    out=[out pdfAscii85Bytes(value,n-1)];
end
decoded=out;
end

function bytes=pdfAscii85Bytes(value,count)
allBytes=zeros(1,4,'uint8');
for k=1:4
    shift=24-8*(k-1);
    allBytes(k)=uint8(bitand(bitshift(value,-shift),uint64(255)));
end
bytes=allBytes(1:count);
end

function text=decodePdfHexString(hex)
hex=regexprep(hex,'\s','');
if isempty(hex), text=''; return; end
if mod(numel(hex),2), hex(end+1)='0'; end
bytes=uint8(hex2dec(reshape(hex,2,[])'))';
% Deployment labels and sensor numbers use the ASCII range in these PDFs.
text=char(bytes);
end
function decoded=inflatePdfStream(streamBytes)
% MATLAB's Java bridge does not copy mutated Java byte buffers back to MATLAB.
% Read returned scalar bytes here; only small PDF content streams reach this path.
input=java.io.ByteArrayInputStream(typecast(uint8(streamBytes(:)),'int8'));
zip=java.util.zip.InflaterInputStream(input);
output=java.io.ByteArrayOutputStream();
while true
    value=zip.read();
    if value<0, break; end
    output.write(value);
end
zip.close();
rawBytes=output.toByteArray();
decoded=typecast(rawBytes(:),'uint8')';
end
function text=pdfTextOperators(stream)
% Extract literal strings used by PDF Tj/TJ text-showing operators.
parts={};
shown=regexp(stream,'\((?:\\.|[^\\)])*\)\s*Tj','match');
for k=1:numel(shown)
    item=shown{k};
    parts{end+1}=decodePdfLiteral(item(2:end-4)); %#ok<AGROW>
end
shownHex=regexp(stream,'<([0-9A-Fa-f\s]+)>\s*Tj','tokens');
for k=1:numel(shownHex)
    parts{end+1}=decodePdfHexString(shownHex{k}{1}); %#ok<AGROW>
end
arrays=regexp(stream,'(?s)\[(.*?)\]\s*TJ','tokens');
for k=1:numel(arrays)
    hexStrings=regexp(arrays{k}{1},'<([0-9A-Fa-f\s]+)>','tokens');
    for j=1:numel(hexStrings), parts{end+1}=decodePdfHexString(hexStrings{j}{1}); end %#ok<AGROW>
    literals=regexp(arrays{k}{1},'\((?:\\.|[^\\)])*\)','match');
    for j=1:numel(literals)
        item=literals{j};
        parts{end+1}=decodePdfLiteral(item(2:end-1)); %#ok<AGROW>
    end
end
text=strjoin(parts,' ');
end

function out=decodePdfLiteral(in)
% Decode common PDF string escapes and octal byte escapes.
out=''; i=1;
while i<=numel(in)
    if in(i)~=char(92)
        out(end+1)=in(i); %#ok<AGROW>
        i=i+1;
        continue
    end
    i=i+1;
    if i>numel(in), break; end
    ch=in(i);
    switch ch
        case 'n', out(end+1)=newline; i=i+1;
        case 'r', out(end+1)=char(13); i=i+1;
        case 't', out(end+1)=char(9); i=i+1;
        case 'b', out(end+1)=char(8); i=i+1;
        case 'f', out(end+1)=char(12); i=i+1;
        otherwise
            if ch>='0'&&ch<='7'
                j=i;
                while j<=min(i+2,numel(in))&&in(j)>='0'&&in(j)<='7', j=j+1; end
                out(end+1)=char(base2dec(in(i:j-1),8)); %#ok<AGROW>
                i=j;
            else
                out(end+1)=ch; %#ok<AGROW>
                i=i+1;
            end
    end
end
end
function D=readDeploymentPDFFields(text)
D=struct('initialSnowDepth_m',NaN,'initialIceThickness_m',NaN,'initialFreeboard_m',NaN, ...
    'sensorSeaSurface_ID',NaN,'sensorAirSnow_ID',NaN,'sensorSnowIce_ID',NaN,'sensorIceWater_ID',NaN);
numFields={'Snow depth','Ice thickness','Ice freeboard','Ice types','Sensor spacing', ...
    'Total number of sensors','Chain length','Sensor gps stop','Sensor air snow', ...
    'Sensor snow ice','Sensor ice surface','Sensor sea surface','Sensor ice water'};
D.initialSnowDepth_m=pdfNumber(text,'Snow depth',numFields);
D.initialIceThickness_m=pdfNumber(text,'Ice thickness',numFields);
D.initialFreeboard_m=pdfNumber(text,'Ice freeboard',numFields);
sensorFields={'Sensor air snow','Sensor snow ice','Sensor ice surface','Sensor sea surface', ...
    'Sensor ice water','Sensor gps stop','Sensor spacing','Total number of sensors','Chain length'};
D.sensorSeaSurface_ID=pdfSensorID(text,'Sensor sea surface',sensorFields);
D.sensorAirSnow_ID=pdfSensorID(text,'Sensor air snow',sensorFields);
D.sensorSnowIce_ID=pdfSensorID(text,'Sensor snow ice',sensorFields);
if ~isfinite(D.sensorSnowIce_ID), D.sensorSnowIce_ID=pdfSensorID(text,'Sensor ice surface',sensorFields); end
D.sensorIceWater_ID=pdfSensorID(text,'Sensor ice water',sensorFields);
end

function value=pdfNumber(text,label,boundaries)
value=NaN; segment=pdfFieldSegment(text,label,boundaries);
token=regexp(segment,'[0-9]+(?:[.,][0-9]+)?','match','once');
if ~isempty(token), value=str2double(strrep(token,',','.')); end
end

function value=pdfSensorID(text,label,boundaries)
value=NaN; segment=pdfFieldSegment(text,label,boundaries);
token=regexp(segment,'[0-9]+','match','once');
if ~isempty(token), value=str2double(token); end
end

function segment=pdfFieldSegment(text,label,boundaries)
clean=regexprep(text,'[^\x20-\x7E]',' '); clean=regexprep(clean,'\s+',' ');
low=lower(clean); starts=strfind(low,lower(label)); segment='';
if isempty(starts), return; end
labelEnd=starts(1)+length(label)-1; stopAt=numel(clean)+1;
for q=1:numel(boundaries)
    found=strfind(low,lower(boundaries{q})); found=found(found>labelEnd);
    if ~isempty(found), stopAt=min(stopAt,found(1)); end
end
segment=clean(labelEnd+1:stopAt-1);
end
