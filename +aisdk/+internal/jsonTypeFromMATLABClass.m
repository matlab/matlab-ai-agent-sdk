function jsonType = jsonTypeFromMATLABClass(matlabClass)
%jsonTypeFromMATLABClass Map a primitive MATLAB class name to its JSON type.
% Copyright 2026 The MathWorks, Inc.
    switch string(matlabClass)
        case {"double","single"}
            jsonType = "number";
        case {"int8","int16","int32","int64","uint8","uint16","uint32","uint64"}
            jsonType = "integer";
        case "logical"
            jsonType = "boolean";
        case {"char","string"}
            jsonType = "string";
        otherwise
            aisdk.internal.throwError("aisdk:unsupportedMATLABType",matlabClass);
    end
end
