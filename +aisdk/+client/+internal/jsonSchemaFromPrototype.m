function schema = jsonSchemaFromPrototype(prototype)
% This function is undocumented and will change in a future release

%jsonSchemaFromPrototype Create a JSON Schema matching given prototype

% Copyright 2026 The MathWorks, Inc.

if ~isstruct(prototype)
    aisdk.internal.throwError("aisdk:incorrectResponseFormat");
end

% OpenAI requires top-level to be "type":"object"
if ~isscalar(prototype)
    prototype = struct("result",{prototype});
end

schema = recursiveSchemaFromPrototype(prototype);
end

function schema = recursiveSchemaFromPrototype(prototype)
    if ~isscalar(prototype)
        schema = struct("type","array","items",recursiveSchemaFromPrototype(prototype(1)));
    elseif isstruct(prototype)
        schema = schemaFromStruct(prototype);
    elseif isstring(prototype) || iscellstr(prototype)
        schema = struct("type",aisdk.internal.jsonTypeFromMATLABClass("string"));
    elseif isinteger(prototype) || islogical(prototype)
        schema = struct("type",aisdk.internal.jsonTypeFromMATLABClass(class(prototype)));
    elseif isnumeric(prototype) && ~isa(prototype,'dlarray')
        % Structured outputs also accept other numeric classes as JSON numbers.
        schema = struct("type",aisdk.internal.jsonTypeFromMATLABClass("double"));
    elseif iscategorical(prototype)
        schema = struct("type","string", ...
            "enum",{categories(prototype)});
    elseif ismissing(prototype)
        schema = struct("type","null");
    else
        aisdk.internal.throwError("aisdk:unsupportedDatatypeInPrototype", class(prototype));
    end
end

function schema = schemaFromStruct(prototype)
fields = string(fieldnames(prototype));

properties = struct();
for fn=fields(:).'
    properties.(fn) = recursiveSchemaFromPrototype(prototype.(fn));
end

% to make jsonencode encode an array
if isscalar(fields)
    fields = {{fields}};
end

schema = struct( ...
    "type","object", ...
    "properties",properties, ...
    "required",fields, ...
    "additionalProperties",false);
end
