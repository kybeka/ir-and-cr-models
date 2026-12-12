function file = writeCoursePresentation(report,file)
% A standalone HTML file uses the same validated payload as the MATLAB view.
webDir=fullfile(fileparts(mfilename('fullpath')),'web');
template=fileread(fullfile(webDir,'presentation.html'));
css=fileread(fullfile(webDir,'presentation.css'));
script=fileread(fullfile(webDir,'presentation.js'));
fonts={'PUBLIC_REGULAR','PublicSans-Regular.ttf'; ...
    'PUBLIC_SEMIBOLD','PublicSans-Semibold.ttf';'LITERATA','Literata-Medium.ttf'};
for k=1:size(fonts,1)
    handle=fopen(fullfile(webDir,'fonts',fonts{k,2}),'rb');
    assert(handle>=0,'Cannot read an offline presentation font.');
    bytes=fread(handle,Inf,'*uint8'); fclose(handle);
    css=strrep(css,['{{',fonts{k,1},'}}'],char(matlab.net.base64encode(bytes)));
end
json=jsonencode(report);
% A data string must not close its script element, even in an imported run.
safeJSON=strrep(json,'<','\u003c');
html=strrep(template,'{{STYLES}}',css);
html=strrep(html,'{{SCRIPT}}',script); html=strrep(html,'{{DATA}}',safeJSON);
licenses=[fileread(fullfile(webDir,'fonts','PublicSans-LICENSE.txt')),newline, ...
    fileread(fullfile(webDir,'fonts','Literata-LICENSE.txt'))];
html=strrep(html,'{{FONT_LICENSES}}',licenses);
assert(~contains(html,{'{{STYLES}}','{{SCRIPT}}','{{DATA}}','{{PUBLIC_','{{LITERATA}}'}),'The HTML template is incomplete.');
folder=fileparts(file); if isempty(folder), folder=pwd; file=fullfile(folder,file); end
if ~isfolder(folder), mkdir(folder); end
temporary=[tempname(folder),'.html']; writeText(temporary,html);
[ok,message]=movefile(temporary,file,'f'); assert(ok,message);
writeText(fullfile(folder,'presentation-data.json'),json);
end

function writeText(path,text)
handle=fopen(path,'w','n','UTF-8'); assert(handle>=0,'Cannot write the presentation file.');
cleanup=onCleanup(@() fclose(handle));
fwrite(handle,unicode2native(text,'UTF-8'),'uint8');
end
