function check_dependencies()
% Lists functions that the main scripts call but that are not in the toolbox.
here = fileparts(mfilename('fullpath'));
addpath(genpath(fullfile(here,'..','toolbox')));
for f = {'preprocessStudy.m','preprocessScan.m','fNIRSFilterPipeline.m'}
    p = which(f{1});
    [files, prods] = matlab.codetools.requiredFilesAndProducts(p);
    miss = {}; 
    fprintf('%s: %d files resolved\n', f{1}, numel(files));
    fprintf('  toolboxes needed: %s\n', strjoin({prods.Name}, ', '));
end
end
