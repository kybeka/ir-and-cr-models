function inputs = courseInputFingerprint(dataDir,source)
% Saved runs identify their actual data without storing private absolute paths.
files="us_treasury_yields.csv";
if strcmp(source,'GSW'), files=["feds200628.csv";"DGS1MO.csv"]; end
hashes=strings(size(files));
for k=1:numel(files)
    path=fullfile(dataDir,files(k));
    quoted="'"+replace(string(path),"'","'"+char(34)+"'"+char(34)+"'")+"'";
    [status,result]=system("/usr/bin/shasum -a 256 < "+quoted);
    hashes(k)=string(regexp(result,'(?m)^[0-9a-f]{64}(?=\s)','match','once'));
    assert(status==0 && strlength(hashes(k))==64,'Cannot fingerprint the input data.');
end
inputs=table(files,hashes,'VariableNames',{'File','SHA256'});
end
