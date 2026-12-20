This folder contains stand-ins for MATLAB's dialog functions (inputdlg, listdlg, uigetdir, uigetfile, questdlg). tests/test_smoke.m
uses them to run the pop-up scripts without a screen. Each returns the next answer from a queue set with
`setappdata(0, 'dlgQueue', {...})`. The folder is on the path only while a test runs. Never add it to the path yourself.
