function result = wien_filter_solve_b_range(params)
%WIEN_FILTER_SOLVE_B_RANGE Solve feasible B intervals for an inclined Wien filter.
%
%   result = wien_filter_solve_b_range(params)
%
% Required params fields:
%   m, q, U, L, d1, d2, thetaDeg, E, BMin, BMax, scanSamples
%
% All quantities use SI units except thetaDeg, which is in degrees.

p = completeParams(params);
validateParams(p);

BGrid = linspace(p.BMin, p.BMax, p.scanSamples);
isValid = false(size(BGrid));
evaluations = cell(size(BGrid));

for k = 1:numel(BGrid)
    [isValid(k), evaluations{k}] = evaluateCandidate(BGrid(k), p);
end

starts = find(diff([false, isValid]) == 1);
ends = find(diff([isValid, false]) == -1);

intervals = zeros(0, 2);
representatives = struct( ...
    'B', {}, 'tExit', {}, 'zExit', {}, 'maxAbsZ', {}, ...
    't', {}, 'y', {}, 'z', {}, 'vy', {}, 'vz', {});

for k = 1:numel(starts)
    s = starts(k);
    e = ends(k);

    if s == 1
        leftB = BGrid(1);
    else
        leftB = refineBoundary(BGrid(s - 1), false, BGrid(s), true, p);
    end

    if e == numel(BGrid)
        rightB = BGrid(end);
    else
        rightB = refineBoundary(BGrid(e), true, BGrid(e + 1), false, p);
    end

    intervals(end + 1, :) = [leftB, rightB]; %#ok<AGROW>

    midB = 0.5 * (leftB + rightB);
    [okMid, midEval] = evaluateCandidate(midB, p);
    if ~okMid
        validIndex = s + floor((e - s) / 2);
        midB = BGrid(validIndex);
        [~, midEval] = evaluateCandidate(midB, p);
    end

    traj = trajectoryAtB(midB, p, midEval.tExit);
    representatives(end + 1) = struct( ... %#ok<AGROW>
        'B', midB, ...
        'tExit', midEval.tExit, ...
        'zExit', midEval.zExit, ...
        'maxAbsZ', midEval.maxAbsZ, ...
        't', traj.t, ...
        'y', traj.y, ...
        'z', traj.z, ...
        'vy', traj.vy, ...
        'vz', traj.vz);
end

result = struct();
result.params = p;
result.BGrid = BGrid;
result.isValid = isValid;
result.evaluations = evaluations;
result.intervals = intervals;
result.representatives = representatives;
result.summaryText = makeSummaryText(result);
end

function p = completeParams(params)
p = params;

defaults = struct();
defaults.exitSearchSamples = 3000;
defaults.trajectorySamples = 1200;
defaults.refineIterations = 45;
defaults.maxTimeFactor = 80;
defaults.minScanSamples = 200;
defaults.omegaTol = 1e-12;

names = fieldnames(defaults);
for k = 1:numel(names)
    name = names{k};
    if ~isfield(p, name) || isempty(p.(name))
        p.(name) = defaults.(name);
    end
end

if ~isfield(p, 'thetaDeg') && isfield(p, 'theta')
    p.thetaDeg = p.theta;
end

p.thetaRad = deg2rad(p.thetaDeg);
p.v0 = sqrt(2 * p.q * p.U / p.m);
p.vy0 = p.v0 * cos(p.thetaRad);
p.vz0 = -p.v0 * sin(p.thetaRad);
p.aE = p.q * p.E / p.m;
p.velocityTol = max(p.v0, 1) * 1e-9;
p.positionTol = max([p.d1, p.d2, p.L, 1]) * 1e-10;
end

function validateParams(p)
mustHave = {'m', 'q', 'U', 'L', 'd1', 'd2', 'thetaDeg', 'E', ...
    'BMin', 'BMax', 'scanSamples'};
for k = 1:numel(mustHave)
    if ~isfield(p, mustHave{k})
        error('Missing required parameter "%s".', mustHave{k});
    end
end

if ~(isfinite(p.m) && p.m > 0)
    error('m must be positive.');
end
if ~(isfinite(p.q) && p.q > 0)
    error('q must be positive in the first model version.');
end
if ~(isfinite(p.U) && p.U > 0)
    error('U must be positive.');
end
if ~(isfinite(p.L) && p.L > 0)
    error('L must be positive.');
end
if ~(isfinite(p.d1) && p.d1 > 0)
    error('d1 must be positive.');
end
if ~(isfinite(p.d2) && p.d2 > 0)
    error('d2 must be positive.');
end
if ~(isfinite(p.thetaDeg) && abs(p.thetaDeg) < 89.9)
    error('thetaDeg must be finite and keep cos(theta) positive.');
end
if ~(isfinite(p.E))
    error('E must be finite.');
end
if ~(isfinite(p.BMin) && isfinite(p.BMax) && p.BMin >= 0 && p.BMax > p.BMin)
    error('BMin and BMax must satisfy 0 <= BMin < BMax.');
end
if ~(isfinite(p.scanSamples) && p.scanSamples >= p.minScanSamples)
    error('scanSamples must be at least %d.', p.minScanSamples);
end
if p.vy0 <= 0
    error('Initial axial velocity vy0 must be positive.');
end
end

function [ok, info] = evaluateCandidate(B, p)
info = struct();
info.B = B;
info.ok = false;
info.reason = "";
info.tExit = NaN;
info.zExit = NaN;
info.maxAbsZ = NaN;

[foundExit, tExit, reason] = findExitTime(B, p);
if ~foundExit
    info.reason = reason;
    ok = false;
    return;
end

traj = trajectoryAtB(B, p, tExit);

if any(~isfinite(traj.y)) || any(~isfinite(traj.z))
    info.reason = "non-finite trajectory";
    ok = false;
    return;
end

if min(traj.vy) < -p.velocityTol
    info.reason = "axial velocity reversed before exit";
    ok = false;
    return;
end

maxAbsZ = max(abs(traj.z));
zExit = traj.z(end);

if maxAbsZ > p.d1 / 2 + p.positionTol
    info.reason = "hit upper/lower plate";
    ok = false;
    info.tExit = tExit;
    info.zExit = zExit;
    info.maxAbsZ = maxAbsZ;
    return;
end

if abs(zExit) > p.d2 / 2 + p.positionTol
    info.reason = "missed detector aperture";
    ok = false;
    info.tExit = tExit;
    info.zExit = zExit;
    info.maxAbsZ = maxAbsZ;
    return;
end

info.ok = true;
info.reason = "valid";
info.tExit = tExit;
info.zExit = zExit;
info.maxAbsZ = maxAbsZ;
ok = true;
end

function [found, tExit, reason] = findExitTime(B, p)
found = false;
tExit = NaN;
reason = "";

omega = p.q * B / p.m;
if abs(omega) < p.omegaTol
    if p.vy0 <= 0
        reason = "initial axial velocity is non-positive";
        return;
    end
    tExit = p.L / p.vy0;
    found = true;
    return;
end

tRef = p.L / max(p.vy0, p.v0 * 1e-3);
tMax = p.maxTimeFactor * tRef;
period = 2 * pi / abs(omega);
if period < tMax
    tMax = max(tMax, 2 * period);
end

t = linspace(0, tMax, p.exitSearchSamples);
state = stateAt(B, t, p);
y = state.y;

idx = find(y >= p.L, 1, 'first');
if isempty(idx)
    reason = "no exit-plane crossing found inside search time";
    return;
end
if idx == 1
    tExit = 0;
    reason = "exit crossing occurred at t=0";
    return;
end

tA = t(idx - 1);
tB = t(idx);
fun = @(tt) stateAt(B, tt, p).y - p.L;

try
    tExit = fzero(fun, [tA, tB]);
catch
    yA = y(idx - 1);
    yB = y(idx);
    frac = (p.L - yA) / max(yB - yA, eps);
    tExit = tA + frac * (tB - tA);
end

exitState = stateAt(B, tExit, p);
if tExit <= 0 || exitState.vy <= 0
    reason = "exit crossing is not a forward crossing";
    tExit = NaN;
    return;
end

found = true;
end

function boundary = refineBoundary(bA, validA, bB, validB, p)
if validA == validB
    boundary = 0.5 * (bA + bB);
    return;
end

a = bA;
b = bB;
okA = validA;

for k = 1:p.refineIterations
    mid = 0.5 * (a + b);
    okMid = evaluateCandidate(mid, p);
    if okMid == okA
        a = mid;
        okA = okMid;
    else
        b = mid;
    end
end

boundary = 0.5 * (a + b);
end

function traj = trajectoryAtB(B, p, tExit)
t = linspace(0, tExit, p.trajectorySamples);
state = stateAt(B, t, p);
traj = state;
traj.t = t;
end

function state = stateAt(B, t, p)
omega = p.q * B / p.m;

if abs(omega) < p.omegaTol
    y = p.vy0 .* t;
    z = p.vz0 .* t - 0.5 * p.aE .* t.^2;
    vy = p.vy0 + zeros(size(t));
    vz = p.vz0 - p.aE .* t;
else
    c = cos(omega .* t);
    s = sin(omega .* t);
    drift = p.aE / omega;
    axialAmp = p.vy0 - drift;

    vy = drift + axialAmp .* c - p.vz0 .* s;
    vz = axialAmp .* s + p.vz0 .* c;
    y = drift .* t + (axialAmp / omega) .* s ...
        + (p.vz0 / omega) .* (c - 1);
    z = (axialAmp / omega) .* (1 - c) ...
        + (p.vz0 / omega) .* s;
end

state = struct('y', y, 'z', z, 'vy', vy, 'vz', vz);
end

function text = makeSummaryText(result)
p = result.params;
lines = strings(0, 1);
lines(end + 1) = "Inclined Wien filter B range solver";
lines(end + 1) = sprintf("v0 = %.9g m/s, vy0 = %.9g m/s, vz0 = %.9g m/s", ...
    p.v0, p.vy0, p.vz0);
lines(end + 1) = sprintf("Detector criterion: |z_exit| <= %.9g m", p.d2 / 2);
lines(end + 1) = sprintf("Tube wall criterion: |z(t)| <= %.9g m", p.d1 / 2);

if p.d2 > p.d1
    lines(end + 1) = "Note: d2 > d1, so tube wall clearance is stricter than detector height.";
end

if isempty(result.intervals)
    lines(end + 1) = "No feasible B interval was found in the requested search range.";
else
    lines(end + 1) = sprintf("Found %d feasible B interval(s):", size(result.intervals, 1));
    for k = 1:size(result.intervals, 1)
        rep = result.representatives(k);
        lines(end + 1) = sprintf( ...
            "%d) B = [%.12g, %.12g] T, center %.12g T, z_exit %.9g m, max|z| %.9g m, t_exit %.9g s", ...
            k, result.intervals(k, 1), result.intervals(k, 2), ...
            rep.B, rep.zExit, rep.maxAbsZ, rep.tExit);
    end
end

text = strjoin(lines, newline);
end
