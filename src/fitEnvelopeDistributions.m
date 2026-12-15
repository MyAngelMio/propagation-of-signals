function [summaryTable, fitResults] = fitEnvelopeDistributions(x, scenario, bootstrapReplicates, randomSeed)
%FITENVELOPEDISTRIBUTIONS Fit Rayleigh, Rician, and Nakagami-m envelopes.
%
% x contains one normalized envelope sample per Snapshot. MPCs must not be
% passed here as separate samples. KS p-values are calibrated by a
% parametric bootstrap that re-estimates the distribution parameters for
% every simulated sample.

if nargin < 3 || isempty(bootstrapReplicates)
    bootstrapReplicates = 300;
end
if nargin < 4 || isempty(randomSeed)
    randomSeed = 20261211;
end

x = double(x(:));
if isempty(x) || any(~isfinite(x)) || any(x <= 0)
    error('fitEnvelopeDistributions:InvalidEnvelope', ...
        'Envelope samples must be finite and strictly positive.');
end
if ~isscalar(bootstrapReplicates) || bootstrapReplicates < 100 || ...
        bootstrapReplicates ~= floor(bootstrapReplicates)
    error('fitEnvelopeDistributions:InvalidBootstrapCount', ...
        'Use at least 100 integer bootstrap replicates.');
end

oldRng = rng;
cleanup = onCleanup(@() rng(oldRng)); %#ok<NASGU>

names = ["Rayleigh", "Rician", "Nakagami-m"];
fitResults = cell(numel(names), 1);
rows = cell(numel(names), 1);
for k = 1:numel(names)
    fitResult = fitSingleDistribution(x, names(k));
    observedKS = ksStatistic(x, fitResult.cdfFunction);
    rng(randomSeed + 1000 * k, 'twister');
    bootstrapKS = zeros(bootstrapReplicates, 1);
    for b = 1:bootstrapReplicates
        simulated = fitResult.sampleFunction(numel(x));
        simulatedFit = fitSingleDistribution(simulated, names(k));
        bootstrapKS(b) = ksStatistic(simulated, simulatedFit.cdfFunction);
    end
    bootstrapP = (1 + sum(bootstrapKS >= observedKS)) / (bootstrapReplicates + 1);

    fitResult.observedKS = observedKS;
    fitResult.bootstrapPValue = bootstrapP;
    fitResult.bootstrapReplicates = bootstrapReplicates;
    fitResult.randomSeed = randomSeed + 1000 * k;
    fitResults{k} = fitResult;

    row = fitResultToTableRow(fitResult, scenario, numel(x));
    rows{k} = row;
end
summaryTable = vertcat(rows{:});
end

function result = fitSingleDistribution(x, name)
result = struct();
result.Distribution = name;
switch name
    case "Rayleigh"
        sigma = sqrt(mean(x.^2) / 2);
        result.RayleighSigma = sigma;
        result.RicianSigma = NaN;
        result.RicianS = NaN;
        result.RicianK = NaN;
        result.NakagamiM = NaN;
        result.NakagamiOmega = NaN;
        result.NumParameters = 1;
        result.pdfFunction = @(z) rayleighPDF(z, sigma);
        result.cdfFunction = @(z) rayleighCDF(z, sigma);
        result.logPDF = @(z) log(rayleighPDF(z, sigma));
        result.sampleFunction = @(n) sigma * sqrt(-2 * log(rand(n, 1)));
    case "Rician"
        [sigma, s, converged] = fitRicianMLE(x);
        result.RayleighSigma = NaN;
        result.RicianSigma = sigma;
        result.RicianS = s;
        result.RicianK = s^2 / (2 * sigma^2);
        result.NakagamiM = NaN;
        result.NakagamiOmega = NaN;
        result.NumParameters = 2;
        result.pdfFunction = @(z) ricianPDF(z, sigma, s);
        result.cdfFunction = @(z) ricianCDF(z, sigma, s);
        result.logPDF = @(z) ricianLogPDF(z, sigma, s);
        result.sampleFunction = @(n) abs(s + sigma * ...
            (randn(n, 1) + 1i * randn(n, 1)));
        result.FitConverged = converged;
    case "Nakagami-m"
        omega = mean(x.^2);
        m = estimateNakagamiM(x);
        result.RayleighSigma = NaN;
        result.RicianSigma = NaN;
        result.RicianS = NaN;
        result.RicianK = NaN;
        result.NakagamiM = m;
        result.NakagamiOmega = omega;
        result.NumParameters = 2;
        result.pdfFunction = @(z) nakagamiPDF(z, m, omega);
        result.cdfFunction = @(z) nakagamiCDF(z, m, omega);
        result.logPDF = @(z) nakagamiLogPDF(z, m, omega);
        result.sampleFunction = @(n) nakagamiSample(n, m, omega);
        result.FitConverged = isfinite(m) && m > 0;
    otherwise
        error('fitEnvelopeDistributions:UnknownDistribution', ...
            'Unknown distribution %s.', name);
end

logLikelihood = sum(result.logPDF(x));
result.LogLikelihood = logLikelihood;
result.AIC = 2 * result.NumParameters - 2 * logLikelihood;
result.BIC = result.NumParameters * log(numel(x)) - 2 * logLikelihood;
if ~isfield(result, 'FitConverged')
    result.FitConverged = true;
end
end

function [sigmaBest, sBest, converged] = fitRicianMLE(x)
omega = mean(x.^2);
initialK = [0.01, 0.1, 1, 5, 20];
options = optimset('Display', 'off', 'MaxIter', 2000, ...
    'MaxFunEvals', 5000, 'TolX', 1e-9, 'TolFun', 1e-9);
bestValue = Inf;
sigmaBest = sqrt(omega / 2);
sBest = 0;
converged = false;
for k = 1:numel(initialK)
    K0 = initialK(k);
    sigma0 = sqrt(omega / (2 * (K0 + 1)));
    s0 = sqrt(omega * K0 / (K0 + 1));
    q0 = log(max([sigma0, s0], 1e-8));
    objective = @(q) ricianNegativeLogLikelihood(q, x);
    [q, value, exitFlag] = fminsearch(objective, q0, options);
    if isfinite(value) && value < bestValue
        bestValue = value;
        sigmaBest = exp(q(1));
        sBest = exp(q(2));
        converged = exitFlag > 0;
    end
end
end

function value = ricianNegativeLogLikelihood(q, x)
if any(~isfinite(q)) || any(abs(q) > 20)
    value = 1e100;
    return;
end
sigma = exp(q(1));
s = exp(q(2));
logPDF = ricianLogPDF(x, sigma, s);
if any(~isfinite(logPDF))
    value = 1e100;
else
    value = -sum(logPDF);
end
end

function m = estimateNakagamiM(x)
y = x.^2;
target = log(mean(y)) - mean(log(y));
if target < 1e-10
    m = 1e6;
    return;
end
equation = @(z) log(z) - psi(z) - target;
lower = 1e-8;
upper = 1;
while equation(upper) > 0 && upper < 1e12
    upper = upper * 2;
end
if upper >= 1e12 && equation(upper) > 0
    m = NaN;
else
    m = fzero(equation, [lower, upper]);
end
end

function y = rayleighPDF(x, sigma)
y = zeros(size(x));
valid = x >= 0;
y(valid) = x(valid) ./ sigma.^2 .* exp(-x(valid).^2 ./ (2 * sigma.^2));
end

function y = rayleighCDF(x, sigma)
y = zeros(size(x));
valid = x >= 0;
y(valid) = 1 - exp(-x(valid).^2 ./ (2 * sigma.^2));
end

function y = ricianLogPDF(x, sigma, s)
z = x .* s ./ sigma.^2;
scaledI0 = besseli(0, z, 1);
logI0 = log(max(scaledI0, realmin)) + abs(z);
y = log(x) - 2 * log(sigma) - (x.^2 + s.^2) ./ (2 * sigma.^2) + logI0;
end

function y = ricianPDF(x, sigma, s)
y = exp(ricianLogPDF(x, sigma, s));
y(x < 0) = 0;
end

function y = ricianCDF(x, sigma, s)
y = zeros(size(x));
valid = x >= 0;
if ~any(valid)
    return;
end

% A fixed numerical grid keeps the bootstrap affordable without requiring
% a Statistics Toolbox noncentral-chi-square CDF implementation.
maxX = max(x(valid));
if maxX == 0
    return;
end
grid = linspace(0, maxX, 2000).';
pdfGrid = ricianPDF(grid, sigma, s);
cdfGrid = cumtrapz(grid, pdfGrid);
cdfGrid = min(max(cdfGrid, 0), 1);
y(valid) = interp1(grid, cdfGrid, x(valid), 'linear', 'extrap');
y = min(max(y, 0), 1);
end

function y = nakagamiLogPDF(x, m, omega)
y = log(2) + m * log(m) - gammaln(m) - m * log(omega) + ...
    (2 * m - 1) .* log(x) - m .* x.^2 ./ omega;
end

function y = nakagamiPDF(x, m, omega)
y = exp(nakagamiLogPDF(x, m, omega));
y(x < 0) = 0;
end

function y = nakagamiCDF(x, m, omega)
y = zeros(size(x));
valid = x >= 0;
y(valid) = gammainc(m .* x(valid).^2 ./ omega, m, 'lower');
end

function x = nakagamiSample(n, m, omega)
%NAKAGAMISAMPLE Generate Nakagami-m envelopes without Statistics Toolbox.
% If R is Nakagami(m, omega), then R^2 is Gamma(shape=m, scale=omega/m).
shape = m;
scale = omega / m;
g = gammaSample(shape, scale, n);
x = sqrt(g);
end

function x = gammaSample(shape, scale, n)
%GAMMASAMPLE Marsaglia-Tsang Gamma generator using only rand/randn.
if shape < 1
    x = gammaSample(shape + 1, 1, n) .* rand(n, 1) .^ (1 / shape) * scale;
    return;
end

d = shape - 1 / 3;
c = 1 / sqrt(9 * d);
x = zeros(n, 1);
filled = false(n, 1);
while ~all(filled)
    remaining = find(~filled);
    z = randn(numel(remaining), 1);
    v = (1 + c * z) .^ 3;
    u = rand(numel(remaining), 1);
    accepted = (v > 0) & (log(u) < 0.5 * z.^2 + d .* (1 - v + log(v)));
    accepted = accepted & isfinite(v);
    x(remaining(accepted)) = d .* v(accepted);
    filled(remaining(accepted)) = true;
end
x = scale * x;
end

function D = ksStatistic(x, cdfFunction)
x = sort(x(:));
n = numel(x);
F = min(max(cdfFunction(x), 0), 1);
upper = (1:n).' / n - F;
lower = F - (0:n-1).' / n;
D = max([upper; lower]);
end

function row = fitResultToTableRow(result, scenario, n)
row = table(scenario, result.Distribution, n, ...
    result.RayleighSigma, result.RicianSigma, result.RicianS, result.RicianK, ...
    result.NakagamiM, result.NakagamiOmega, result.NumParameters, ...
    result.LogLikelihood, result.AIC, result.BIC, result.observedKS, ...
    result.bootstrapPValue, result.bootstrapReplicates, result.FitConverged, ...
    "measured_alpha_coherent_sum_normalized_by_phase3_relative_model", ...
    'VariableNames', {'Scenario', 'Distribution', 'NumSamples', ...
    'RayleighSigma', 'RicianSigma', 'RicianS', 'RicianK', ...
    'NakagamiM', 'NakagamiOmega', 'NumParameters', 'LogLikelihood', ...
    'AIC', 'BIC', 'KSStatistic', 'KSParametricBootstrapPValue', ...
    'BootstrapReplicates', 'FitConverged', 'DataOrigin'});
end
