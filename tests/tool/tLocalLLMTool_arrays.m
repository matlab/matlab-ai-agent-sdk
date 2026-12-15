classdef tLocalLLMTool_arrays < matlab.unittest.TestCase
% Tests for array input schemas and MATLAB vector conversion.
% Copyright 2026 The MathWorks, Inc.

    properties (TestParameter)
        Declaration = struct( ...
            "row",struct("Fcn",@rowInput,"Schema",struct("type","array","items",struct("type","number"))), ...
            "column",struct("Fcn",@columnInput,"Schema",struct("type","array","items",struct("type","number"))), ...
            "fixed",struct("Fcn",@fixedInput,"Schema",struct("type","array","items",struct("type","number"),"minItems",3,"maxItems",3)), ...
            "logical",struct("Fcn",@logicalVectorInput,"Schema",struct("type","array","items",struct("type","boolean"))), ...
            "string",struct("Fcn",@stringVectorInput,"Schema",struct("type","array","items",struct("type","string"))), ...
            "integerScalar",struct("Fcn",@integerScalarInput,"Schema",struct("type","integer")), ...
            "integerArray",struct("Fcn",@integerArrayInput,"Schema",struct("type","array","items",struct("type","integer"))));
        Array = struct("double",struct("Value",[1 2],"Type","number"), ...
            "single",struct("Value",single([1 2]),"Type","number"), ...
            "integer",struct("Value",int32([1 2]),"Type","integer"), ...
            "logical",struct("Value",[true false],"Type","boolean"), ...
            "string",struct("Value",["a" "b"],"Type","string"));
        Shape = struct( ...
            "fixedRow",struct("Size",[1 3],"ExpectedSchema",struct("type","array", ...
                "items",struct("type","number"),"minItems",3,"maxItems",3)), ...
            "variableColumn",struct("Size",[NaN 1],"ExpectedSchema",struct("type","array", ...
                "items",struct("type","number"))));
        TextShape = struct( ...
            "row",struct("Size",[1 NaN],"Expected",["a" "b"]), ...
            "column",struct("Size",[NaN 1],"Expected",["a";"b"]));
        TypedEmpty = struct( ...
            "booleanRow",struct("Type","boolean","Size",[1 NaN],"Expected",false(1,0)), ...
            "stringColumn",struct("Type","string","Size",[NaN 1],"Expected",strings(0,1)));
        Mismatch = struct("numericDefinition",struct("Prototype",[1 2],"JSON",'["hello","world"]',"Expected",["hello" "world"]), ...
            "stringDefinition",struct("Prototype",["a" "b"],"JSON",'[1,2]',"Expected",[1 2]));
        Vector = struct( ...
            "numericRow",struct("Fcn",@rowInput,"JSON",'[1,2]',"Expected",[1 2]), ...
            "numericColumn",struct("Fcn",@columnInput,"JSON",'[1,2]',"Expected",[1;2]), ...
            "logicalRow",struct("Fcn",@logicalVectorInput,"JSON",'[true,false]',"Expected",[true false]), ...
            "logicalColumn",struct("Fcn",@logicalColumnInput,"JSON",'[true,false]',"Expected",[true;false]), ...
            "nameValue",struct("Fcn",@nameValueInput,"JSON",'[1,2]',"Expected",[1 2]));
        Boundary = struct( ...
            "emptyRow",struct("Prototype",[0 0],"JSON",'[]',"Expected",zeros(1,0)), ...
            "emptyColumn",struct("Prototype",[0;0],"JSON",'[]',"Expected",zeros(0,1)), ...
            "singletonRow",struct("Prototype",[0 0],"JSON",'[3]',"Expected",3), ...
            "singletonString",struct("Prototype",["a" "b"],"JSON",'["x"]',"Expected","x"));
        InvalidJSON = struct("matrix",'[[1,2],[3,4]]',"ragged",'[[1],[2,3]]', ...
            "mixed",'[1,"a"]',"object",'{"x":1}');
        UnsupportedDeclaration = struct("matrix",@matrixInput,"higherDimensional",@higherDimensionalInput);
        UnsupportedCharacterDeclaration = struct("column",@charColumnInput,"matrix",@charMatrixInput);
        UntypedDeclaration = struct( ...
            "row",struct("Fcn",@untypedRowInput,"Expected",[1 2]), ...
            "column",struct("Fcn",@untypedColumnInput,"Expected",[1;2]));
        ExplicitUnsupportedDeclaration = struct( ...
            "requiredUnspecified",struct("Fcn",@matrixInput,"ArgName","values","Size",[],"NameValue",false), ...
            "requiredVector",struct("Fcn",@matrixInput,"ArgName","values","Size",[1 NaN],"NameValue",false), ...
            "optionalDefaultUnspecified",struct("Fcn",@optionalMatrixInput,"ArgName","x","Size",[],"NameValue",false), ...
            "optionalDefaultVector",struct("Fcn",@optionalMatrixInput,"ArgName","M","Size",[1 NaN],"NameValue",true));
    end

    methods (Test, TestTags = {'Unit'})
        function inputSchema_typedDeclaration_preservesScalarAndArrayTypes(testCase, Declaration)
            tool = aisdk.LLMTool(Declaration.Fcn);
            schema = tool.inputSchema();
            testCase.verifyEqual(schema.properties.values, Declaration.Schema);
        end

        function inputSchema_charDeclaration_remainsScalarString(testCase)
            tool = aisdk.LLMTool(@textInput);
            schema = tool.inputSchema();
            testCase.verifyEqual(schema.properties.values.type,"string");
        end

        function charRowDeclaration_receivesCharacterRow(testCase)
            tool = aisdk.LLMTool(@textInput);
            result = tool.evaluate(struct(values='beta'));
            testCase.verifyEqual(result.result,'beta');
        end

        function untypedVectorDeclaration_preservesOrientation(testCase, UntypedDeclaration)
            tool = aisdk.LLMTool(UntypedDeclaration.Fcn);
            result = tool.evaluate(jsondecode('{"values":[1,2]}'));
            testCase.verifyEqual(result.result,UntypedDeclaration.Expected);
        end

        function inputSchema_untypedDeclaration_emitsArray(testCase, UntypedDeclaration)
            tool = aisdk.LLMTool(UntypedDeclaration.Fcn);
            schema = tool.inputSchema();
            testCase.verifyEqual(schema.properties.values,struct("type","array"));
        end

        function characterNonRowDeclaration_errors(testCase, UnsupportedCharacterDeclaration)
            testCase.verifyError(@() aisdk.LLMTool(UnsupportedCharacterDeclaration), ...
                "aisdk:llmToolArgument:characterShapeNotSupported");
        end

        function decodedVector_usesDeclaredOrientation(testCase, Vector)
            tool = aisdk.LLMTool(Vector.Fcn);
            result = tool.evaluate(struct("values",jsondecode(Vector.JSON)));
            testCase.verifyEqual(result.result,Vector.Expected);
        end

        function inputSchema_arrayPrototype_emitsTypedItems(testCase, Array)
            tool = aisdk.LLMTool(@identityInput,InputArguments=struct("values",Array.Value));
            schema = tool.inputSchema();
            testCase.verifyEqual(schema.properties.values, ...
                struct("type","array","items",struct("type",Array.Type)));
        end

        function inputSchema_explicitSize_controlsLengthBounds(testCase, Shape)
            arg = aisdk.LLMToolArgument("values",DataType="number",Size=Shape.Size);
            tool = aisdk.LLMTool(@identityInput,InputArguments=arg);
            schema = tool.inputSchema();
            testCase.verifyEqual(schema.properties.values,Shape.ExpectedSchema);
        end

        function inputSchema_singletonSize_isScalar(testCase)
            arg = aisdk.LLMToolArgument("values",DataType="number",Size=[1 1]);
            tool = aisdk.LLMTool(@identityInput,InputArguments=arg);
            schema = tool.inputSchema();
            testCase.verifyEqual(schema.properties.values,struct("type","number"));
        end

        function inputSchema_editedSingletonSize_isScalar(testCase)
            arg = aisdk.LLMToolArgument("values",DataType="number",Size=[1 3]);
            arg.Size = [1 1];
            tool = aisdk.LLMTool(@identityInput,InputArguments=arg);
            schema = tool.inputSchema();
            testCase.verifyEqual(schema.properties.values,struct("type","number"));
        end

        function inputSchema_untypedFixedArray_emitsLengthWithoutItems(testCase)
            arg = aisdk.LLMToolArgument("values",DataType="",Size=[1 2]);
            tool = aisdk.LLMTool(@identityInput,InputArguments=arg);
            schema = tool.inputSchema();
            testCase.verifyEqual(schema.properties.values, ...
                struct("type","array","minItems",2,"maxItems",2));
        end

        function editedArraySize_controlsInvocationOrientation(testCase)
            arg = aisdk.LLMToolArgument(struct(values=[1 2]));
            arg.Size = [NaN 1];
            tool = aisdk.LLMTool(@identityInput,InputArguments=arg);
            result = tool.evaluate(jsondecode('{"values":[1,2]}'));
            testCase.verifyEqual(result.result,[1;2]);
        end

        function decodedTextList_becomesStringVector(testCase, TextShape)
            arg = aisdk.LLMToolArgument("values",DataType="string",Size=TextShape.Size);
            tool = aisdk.LLMTool(@identityInput,InputArguments=arg);
            result = tool.evaluate(jsondecode('{"values":["a","b"]}'));
            testCase.verifyEqual(result.result,TextShape.Expected);
        end

        function bareTextVector_isOneElement(testCase, TextShape)
            arg = aisdk.LLMToolArgument("values",DataType="string",Size=TextShape.Size);
            tool = aisdk.LLMTool(@identityInput,InputArguments=arg);
            result = tool.evaluate(jsondecode('{"values":"beta"}'));
            testCase.verifyEqual(result.result,"beta");
        end

        function schemaTypeMismatch_reachesFunction(testCase, Mismatch)
            tool = aisdk.LLMTool(@identityInput,InputArguments=struct("values",Mismatch.Prototype));
            result = tool.evaluate(struct("values",{jsondecode(Mismatch.JSON)}));
            testCase.verifyEqual(result.result,Mismatch.Expected);
        end

        function multipleFields_keepIndependentVectorOrientation(testCase)
            tool = aisdk.LLMTool(@twoInputs, ...
                InputArguments=struct("a",[0 0],"b",[0;0]));
            result = tool.evaluate(jsondecode('{"a":[1,2],"b":[3,4]}'));
            testCase.verifyEqual(result.result,struct("a",[1 2],"b",[3;4]));
        end

        function emptyOrSingletonVector_usesArgumentMetadata(testCase, Boundary)
            tool = aisdk.LLMTool(@identityInput, ...
                InputArguments=struct("values",Boundary.Prototype));
            result = tool.evaluate(jsondecode('{"values":'+string(Boundary.JSON)+'}'));
            testCase.verifyEqual(result.result,Boundary.Expected);
        end

        function emptyTypedVector_usesDeclaredClass(testCase, TypedEmpty)
            arg = aisdk.LLMToolArgument("values",DataType=TypedEmpty.Type,Size=TypedEmpty.Size);
            tool = aisdk.LLMTool(@identityInput,InputArguments=arg);
            result = tool.evaluate(jsondecode('{"values":[]}'));
            testCase.verifyEqual(result.result,TypedEmpty.Expected);
        end

        function cellOfStringObjects_errors(testCase)
            tool = aisdk.LLMTool(@identityInput, ...
                InputArguments=aisdk.LLMToolArgument("values",DataType="string",Size=[1 NaN]));
            testCase.verifyError(@() tool.evaluate(struct("values",{{"a","b"}})), ...
                "aisdk:invalidArrayArgument");
        end

        function nonconvertibleVector_errors(testCase, InvalidJSON)
            tool = aisdk.LLMTool(@identityInput,InputArguments=struct("values",[0 0]));
            testCase.verifyError(@() tool.evaluate(jsondecode('{"values":'+string(InvalidJSON)+'}')), ...
                "aisdk:invalidArrayArgument");
        end

        function declaredLengthMismatch_reachesFunction(testCase)
            arg = aisdk.LLMToolArgument("values",DataType="number",Size=[1 3]);
            tool = aisdk.LLMTool(@identityInput,InputArguments=arg);
            result = tool.evaluate(jsondecode('{"values":[1,2]}'));
            testCase.verifyEqual(result.result,[1 2]);
        end

        function optionalVector_omittedUsesDefault(testCase)
            tool = aisdk.LLMTool(@nameValueInput);
            result = tool.evaluate(struct());
            testCase.verifyEqual(result.result,[7 8]);
        end

        function workspaceTool_convertsVectorInput(testCase)
            tool = aisdk.LLMTool(@workspaceInput,Workspace="agent");
            [result,workspace] = tool.evaluate(jsondecode('{"values":[1,2]}'),struct("count",3));
            testCase.verifyEqual(result.result,[1 2]);
            testCase.verifyEqual(workspace.count,5);
        end

        function matrixOutput_isPreservedWithVectorInput(testCase)
            tool = aisdk.LLMTool(@matrixOutput);
            result = tool.evaluate(jsondecode('{"values":[1,2]}'));
            testCase.verifyEqual(result.result,[1 2;1 2]);
        end

        function matrixOutputPrototype_errorsDuringToolConstruction(testCase)
            testCase.verifyError(@() aisdk.LLMTool(@matrixOutput, ...
                OutputArguments=struct(result=ones(2))), ...
                "aisdk:llmToolArgument:arrayShapeNotSupported");
        end

        function unsupportedArrayDeclaration_errors(testCase, UnsupportedDeclaration)
            testCase.verifyError(@() aisdk.LLMTool(UnsupportedDeclaration), ...
                "aisdk:llmToolArgument:arrayShapeNotSupported");
        end

        function matrixDeclaration_explicitInputs_errors(testCase, ExplicitUnsupportedDeclaration)
            arg = aisdk.LLMToolArgument(ExplicitUnsupportedDeclaration.ArgName, ...
                Size=ExplicitUnsupportedDeclaration.Size, ...
                NameValue=ExplicitUnsupportedDeclaration.NameValue);
            testCase.verifyError(@() aisdk.LLMTool(ExplicitUnsupportedDeclaration.Fcn, ...
                InputArguments=arg), ...
                "aisdk:llmToolArgument:arrayShapeNotSupported");
        end

        function arrayOutputPrototype_preservesReturnedShape(testCase)
            tool = aisdk.LLMTool(@identityInput, ...
                InputArguments=struct("values",[0 0]),OutputArguments=struct("result",[1;2]));
            result = tool.evaluate(jsondecode('{"values":[3,4]}'));
            testCase.verifyEqual(result.result,[3 4]);
        end

    end
end

function result = rowInput(values)
arguments
    values (1,:) double
end
result = values;
end

function result = columnInput(values)
arguments
    values (:,1) double
end
result = values;
end

function result = untypedRowInput(values)
arguments
    values (1,:)
end
result = values;
end

function result = untypedColumnInput(values)
arguments
    values (:,1)
end
result = values;
end

function result = fixedInput(values)
arguments
    values (1,3) double
end
result = values;
end

function result = logicalVectorInput(values)
arguments
    values (1,:) logical
end
result = values;
end

function result = logicalColumnInput(values)
arguments
    values (:,1) logical
end
result = values;
end

function result = stringVectorInput(values)
arguments
    values (1,:) string
end
result = values;
end

function result = textInput(values)
arguments
    values (1,:) char
end
result = values;
end

function result = nameValueInput(options)
arguments
    options.values (1,:) double = [7 8]
end
result = options.values;
end

function result = identityInput(values)
result = values;
end

function result = twoInputs(a,b)
result = struct("a",a,"b",b);
end

function [result,workspace] = workspaceInput(workspace,values)
arguments
    workspace (1,1) struct
    values (1,:) double
end
result = values;
workspace.count = workspace.count + numel(values);
end

function result = matrixOutput(values)
arguments (Input)
    values (1,:) double
end
arguments (Output)
    result (2,:) double
end
result = [values;values];
end

function result = matrixInput(values)
arguments
    values (:,:) double
end
result = values;
end

function result = optionalMatrixInput(x,opts)
arguments
    x (1,1) double
    opts.M (:,:) double = eye(2)
end
result = x + opts.M;
end

function result = higherDimensionalInput(values)
arguments
    values (1,1,:) double
end
result = values;
end

function result = integerScalarInput(values)
arguments
    values (1,1) int32
end
result = values;
end

function result = integerArrayInput(values)
arguments
    values (1,:) int32
end
result = values;
end

function result = charMatrixInput(values)
arguments
    values (2,2) char
end
result = values;
end

function result = charColumnInput(values)
arguments
    values (:,1) char
end
result = values;
end
