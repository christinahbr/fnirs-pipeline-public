Stand-ins for MATLAB's dialog functions (inputdlg, listdlg, uigetdir, uigetfile, questdlg), used by tests/test_smoke.m to run the
pop-up scripts without a screen. Each returns the next answer from a queue set with `setappdata(0, 'dlgQueue', {...})`. Only on the
path while a test runs; never add this folder to the path yourself.
