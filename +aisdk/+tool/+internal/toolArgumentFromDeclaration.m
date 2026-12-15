function argument = toolArgumentFromDeclaration(declaration,options)
%toolArgumentFromDeclaration Translate one MATLAB declaration to a tool argument.
% Copyright 2026 The MathWorks, Inc.
    arguments
        declaration
        options.InferShape(1,1) logical = true
    end
    type = "";
    shape = [];
    validation = declaration.Validation;
    if ~isempty(validation)
        matlabClass = "";
        if ~isempty(validation.Class)
            matlabClass = string(validation.Class.Name);
            type = aisdk.internal.jsonTypeFromMATLABClass(matlabClass);
        end
        if options.InferShape
            shape = aisdk.tool.internal.validatedDeclarationShape(declaration);
        end
        if matlabClass == "char"
            shape = [];
        end
    end
    argument = aisdk.LLMToolArgument(declaration.Identifier.Name, ...
        Description=declaration.Description,NameValue=declaration.NameValue, ...
        Required=declaration.Required,DataType=type,Size=shape);
end
