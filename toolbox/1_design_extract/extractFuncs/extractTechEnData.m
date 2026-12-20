%-----------------------------------------------
%step 1 - subfunctions for extracting data
%-----------------------------------------------

function [d, samprate, s, SD, aux, t] = extractTechEnData(subjpath)
% subjpath: either a folder containing a .nirs file (the first
% .nirs file is used) or the path of a .nirs file itself.
    if isfolder(subjpath)
        nirsfile = dataFiles(fullfile(subjpath,'*.nirs'));
        subjfile = fullfile(subjpath, nirsfile(1).name);
    else
        subjfile = subjpath;
    end
    loadedsubjfile = load(subjfile,'-mat');
    d = loadedsubjfile.d;
    s = loadedsubjfile.s;
    SD = loadedsubjfile.SD;
    aux = loadedsubjfile.aux;
    t = loadedsubjfile.t;
    samprate = 1/mean(diff(t(:)));
end