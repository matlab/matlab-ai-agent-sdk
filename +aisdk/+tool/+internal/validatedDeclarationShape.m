function shape = validatedDeclarationShape(declaration)
%validatedDeclarationShape Return a supported scalar or vector declaration shape.
% Copyright 2026 The MathWorks, Inc.
    validation = declaration.Validation;
    shape = [];
    if isempty(validation)
        return
    end
    dimensions = validation.Size;
    if isnumeric(dimensions)
        shape = double(dimensions);
    else
        % Metadata dimensions can be objects; an unspecified length stays NaN.
        shape = NaN(1,numel(dimensions));
        for i = 1:numel(dimensions)
            dimension = dimensions(i);
            if (isobject(dimension) && isprop(dimension,"Length")) ...
                    || (isstruct(dimension) && isfield(dimension,"Length"))
                shape(i) = dimension.Length;
            end
        end
    end
    if isempty(shape)
        return
    end
    isCharacter = ~isempty(validation.Class) ...
        && string(validation.Class.Name) == "char";
    if isCharacter
        % A character column is text split across rows, not a string vector.
        supported = numel(shape) == 2 && shape(1) == 1;
        errorId = "aisdk:llmToolArgument:characterShapeNotSupported";
    else
        supported = numel(shape) == 2 && any(shape == 1);
        errorId = "aisdk:llmToolArgument:arrayShapeNotSupported";
    end
    if ~supported
        aisdk.internal.throwError(errorId,declaration.Identifier.Name);
    end
end
