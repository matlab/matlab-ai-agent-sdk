classdef LLMToolArgument < matlab.mixin.CustomDisplay
%LLMToolArgument Description of a function parameter for tool definitions.

% Copyright 2026 The MathWorks, Inc.

    properties
        %Name   Name of the parameter.
        Name(1,1) string

        %Description   Description of the parameter.
        Description(1,1) string

        %Required   Whether the LLM must provide this parameter (JSON Schema "required").
        Required(1,1) logical

        %NameValue   Whether to pass this parameter as a name-value pair to the MATLAB function.
        NameValue(1,1) logical
    end

    properties (Dependent)
        %DataType   JSON type of a scalar or of array elements.
        DataType(1,1) string

        %Size   Vector dimensions; NaN is variable and [] is unspecified.
        Size double
    end

    properties (Access = private)
        DataTypeValue(1,1) string = ""
        SizeValue double = []
    end

    methods
        function this = LLMToolArgument(nameOrPrototype, NVPairs)
            arguments
                nameOrPrototype {mustBeTextOrStruct}
                NVPairs.Description = ""
                NVPairs.DataType = ""
                NVPairs.Required = []
                NVPairs.NameValue = false
                NVPairs.Size = []
            end
            validateDefinitionOptions(nameOrPrototype,NVPairs);
            if isstruct(nameOrPrototype)
                opts = rmfield(NVPairs, ["DataType","Size"]);
                this = aisdk.LLMToolArgument.fromPrototype(nameOrPrototype, opts, NVPairs.Size);
            else
                validateRequiredForDirectConstruction(NVPairs.Required);
                validateNameValueForDirectConstruction(NVPairs.NameValue);
                if isempty(NVPairs.Required)
                    NVPairs.Required = ~NVPairs.NameValue;
                end
                this.Name = string(nameOrPrototype);
                this.Description = NVPairs.Description;
                this.DataType = string(NVPairs.DataType);
                this.Size = NVPairs.Size;
                this.Required = NVPairs.Required;
                this.NameValue = NVPairs.NameValue;
            end
        end

        function value = get.DataType(this)
            value = this.DataTypeValue;
        end

        function value = get.Size(this)
            value = this.SizeValue;
        end

        function this = set.DataType(this,value)
            if ~ismember(value,["","number","integer","boolean","string"])
                aisdk.internal.throwError("aisdk:llmToolArgument:invalidDataType");
            end
            this.DataTypeValue = value;
        end

        function this = set.Size(this,value)
            if ~isempty(value)
                validateArraySize(value);
            end
            this.SizeValue = value;
        end

        function tbl = summary(these)
            arguments
                these(1,:) aisdk.LLMToolArgument
            end
            tbls = arrayfun(@(pd)pd.summaryImpl, these, UniformOutput=false);
            tbl = vertcat(tbls{:});
        end

    end

    methods (Access = protected)
        function groups = getPropertyGroups(this)
            % Show Size for vector arguments; scalar arguments need only DataType.
            names = {'Name','Description','DataType','Required','NameValue'};
            if isscalar(this) && ~isempty(this.Size) && ~isequal(this.Size,[1 1])
                names = [names,{'Size'}];
            end
            groups = matlab.mixin.util.PropertyGroup(names);
        end
    end

    methods (Static, Access = private)
        function params = fromPrototype(str, options, explicitSize)
            % Create one argument definition per prototype field, applying option overrides.
            % Example: struct(a=[1 2],b=true) defines an array a and a scalar b.
            names = fieldnames(str);
            params = aisdk.LLMToolArgument.empty(numel(names), 0);
            extraParams = fieldnames(options);
            for i = 1:numel(names)
                value = str.(names{i});
                elementType = aisdk.LLMToolArgument.getType(value,names{i});
                paramArgs = {names{i}, "DataType", elementType};
                % Scalar options apply to every field; vector options apply per field.
                for j = 1:numel(extraParams)
                    jParamName = extraParams{j};
                    jValues = options.(jParamName);
                    paramArgs{end+1} = jParamName; %#ok<*AGROW>
                    if isempty(jValues)
                        paramArgs{end+1} = jValues;
                    elseif isscalar(jValues)
                        paramArgs{end+1} = jValues;
                    else
                        paramArgs{end+1} = jValues(i);
                    end
                end
                % Prototype lengths are examples; only explicit Size fixes a length.
                if ~isempty(explicitSize)
                    validateArraySize(explicitSize);
                    shape = double(explicitSize);
                elseif ischar(value) || isscalar(value)
                    shape = [1 1];
                elseif size(value,1) == 1
                    shape = [1 NaN];
                else
                    shape = [NaN 1];
                end
                params(i) = aisdk.LLMToolArgument(paramArgs{:},Size=shape);
            end
        end

        function t = getType(x,name)
            % Determine the JSON element type and reject unsupported prototype values.
            % Example: [1 2] gives "number"; int32([1 2]) gives "integer".
            t = aisdk.internal.jsonTypeFromMATLABClass(class(x));
            if isnumeric(x) && ~isreal(x)
                aisdk.internal.throwError("aisdk:llmToolArgument:complexValueInPrototype");
            end
            isEmptyCharacterScalar = ischar(x) && isequal(size(x),[0 0]);
            if isempty(x) && ~isEmptyCharacterScalar
                aisdk.internal.throwError("aisdk:llmToolArgument:emptyPrototype");
            end
            if ischar(x) && ~isrow(x) && ~isEmptyCharacterScalar
                aisdk.internal.throwError("aisdk:llmToolArgument:characterShapeNotSupported",name);
            end
            if ~isvector(x) && ~isEmptyCharacterScalar
                aisdk.internal.throwError("aisdk:llmToolArgument:arrayShapeNotSupported",name);
            end
        end
    end

    methods (Access = private)
        function tbl = summaryImpl(this)
            sizeText = string(mat2str(this.Size));
            sizeLabel = categorical(sizeText);
            tbl = table(this.Name, this.Description, this.DataType, sizeLabel, ...
                this.Required, this.NameValue, ...
                'VariableNames', {'Name', 'Description', 'DataType', 'Size', 'Required', 'NameValue'});
        end
    end
end

function validateDefinitionOptions(nameOrPrototype,options)
% Reject competing definitions and Size applied to multiple prototype fields.
% Example: struct(a=0,b=0) cannot share a single explicit Size override.
hasPrototype = isstruct(nameOrPrototype);
if hasPrototype && strlength(string(options.DataType)) > 0
    aisdk.internal.throwError("aisdk:llmToolArgument:prototypeWithDataType");
end
if ~isempty(options.Size)
    if hasPrototype && numel(fieldnames(nameOrPrototype)) ~= 1
        aisdk.internal.throwError("aisdk:llmToolArgument:sizeRequiresSingleFieldPrototype");
    end
    validateArraySize(options.Size);
end
end

function validateArraySize(value)
% Check that Size describes a fixed or variable row or column vector.
% Example: [1 3] and [NaN 1] are valid; [2 3] is a matrix and is rejected.
% A vector has two dimensions, one fixed at 1; NaN leaves the other variable.
if ~(isnumeric(value) && isreal(value) && isequal(size(value),[1 2]) ...
        && all(isnan(value) | (isfinite(value) & value >= 1 & fix(value) == value)) ...
        && any(value == 1))
    aisdk.internal.throwError("aisdk:llmToolArgument:invalidSize");
end
end

function mustBeTextOrStruct(x)
if ~((isstruct(x) && isscalar(x)) || ischar(x) || (isstring(x) && isscalar(x)))
    aisdk.internal.throwError("aisdk:llmToolArgument:invalidInput");
end
end

function validateRequiredForDirectConstruction(value)
if ~isempty(value) && ~isscalar(value)
    aisdk.internal.throwError("aisdk:llmToolArgument:nonScalarRequired");
end
end

function validateNameValueForDirectConstruction(value)
if ~isscalar(value)
    aisdk.internal.throwError("aisdk:llmToolArgument:nonScalarNameValue");
end
end
