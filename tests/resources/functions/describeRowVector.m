function info = describeRowVector(values)
%describeRowVector Report the size and sum of a numeric row vector.

%   Copyright 2026 The MathWorks, Inc.

    arguments
        values (1,:) double
    end
    info = "size=" + mat2str(size(values)) + " sum=" + sum(values);
end
