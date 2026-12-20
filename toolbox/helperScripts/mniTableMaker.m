%% mniTableMaker: make a table of MNI coordinates for every channel of a probe designed in NIRSite (NIRx's montage software)
% The folder you choose must hold the montage's Standard_probeInfo.mat and digpts.txt files. NIRx keeps them in
% NIRx > Configurations > Montages > <your montage>. The script uses getMNIcoords.m (toolbox/1_design_extract/extractFuncs/), so
% the toolbox must be on the MATLAB path. The table is written to channel_mnicoords.csv in the same folder.

%Select the folder that holds the montage's probeInfo file
probedir=uigetdir('','Choose the montage folder (with Standard_probeInfo.mat and digpts.txt)');
probeloc=load(strcat(probedir,filesep,'Standard_probeInfo.mat'));
probeInfo=probeloc.probeInfo;
digfile = strcat(probedir,filesep,'digpts.txt');

%Grab info from probe file for SD
nSrcs = probeInfo.probes.nSource0;
nDets = probeInfo.probes.nDetector0;
numchannels = probeInfo.probes.nChannel0;
MeasList = [probeInfo.probes.index_c ones(numchannels,1)];
WavelengthColumn = ones(numchannels,1);
MeasList1 = [MeasList WavelengthColumn];
WavelengthColumn(:)=2;
MeasList2 = [MeasList WavelengthColumn];

%Make the SD structure
SD.MeasList = [MeasList1; MeasList2];
SD.SrcPos = probeInfo.probes.coords_s3;
SD.nSrcs = nSrcs;
SD.SrcAmp = ones(nSrcs,1);
SD.DetPos = probeInfo.probes.coords_d3;
SD.nDets = nDets;
SD.DetAmp = ones(nDets,1);
SD.SpatialUnit = 'cm';

mni_ch_table = getMNIcoords(digfile, SD);

%Write the MNI coordinates as a csv
writetable(mni_ch_table,strcat(probedir,filesep,'channel_mnicoords.csv'),'Delimiter',',');
