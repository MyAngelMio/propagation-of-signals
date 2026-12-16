function q = sampleQuantile(x, probabilities)
x = sort(x(:));
if isempty(x)
    q = NaN(size(probabilities));
    return;
end
q = zeros(size(probabilities));
for k = 1:numel(probabilities)
    position = 1 + (numel(x) - 1) * probabilities(k);
    lower = floor(position);
    upper = ceil(position);
    if lower == upper
        q(k) = x(lower);
    else
        q(k) = x(lower) + (position - lower) * (x(upper) - x(lower));
    end
end
end
