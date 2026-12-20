function a = nextAnswer(kind)
% Next scripted answer for a dialog stand-in (tests/test_smoke.m). Errors if the queue is empty, so an unexpected dialog fails the test.
    q = getappdata(0, 'dlgQueue');
    if isempty(q), error('dialogStub:empty', 'unexpected %s dialog (no scripted answer left)', kind); end
    a = q{1}; setappdata(0, 'dlgQueue', q(2:end));
    log = getappdata(0, 'dlgLog'); setappdata(0, 'dlgLog', [log, {kind}]);
end
