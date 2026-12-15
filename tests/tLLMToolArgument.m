classdef tLLMToolArgument < matlab.unittest.TestCase
% Tests for LLMToolArgument.

%   Copyright 2026 The MathWorks, Inc.

    properties (TestParameter)
        ArrayPrototype = struct( ...
            "numericRow",struct("Prototype",[1 2],"ExpectedType","number","ExpectedSize",[1 NaN]), ...
            "numericColumn",struct("Prototype",[1;2],"ExpectedType","number","ExpectedSize",[NaN 1]), ...
            "single",struct("Prototype",single([1 2]),"ExpectedType","number","ExpectedSize",[1 NaN]), ...
            "integer",struct("Prototype",int32([1 2]),"ExpectedType","integer","ExpectedSize",[1 NaN]), ...
            "logicalRow",struct("Prototype",[true false],"ExpectedType","boolean","ExpectedSize",[1 NaN]), ...
            "logicalColumn",struct("Prototype",[true;false],"ExpectedType","boolean","ExpectedSize",[NaN 1]), ...
            "stringRow",struct("Prototype",["a" "b"],"ExpectedType","string","ExpectedSize",[1 NaN]), ...
            "stringColumn",struct("Prototype",["a";"b"],"ExpectedType","string","ExpectedSize",[NaN 1]));
        ExplicitPrototypeType = struct("matchingNumber","number","conflictingString","string");
        EmptyPrototype = struct( ...
            "bareEmpty",struct("Prototype",[],"Options",{{}}), ...
            "emptyColumn",struct("Prototype",zeros(0,1),"Options",{{}}), ...
            "emptyIntegerColumn",struct("Prototype",int32.empty(0,1),"Options",{{}}), ...
            "emptyCharacterRow",struct("Prototype",char.empty(1,0),"Options",{{}}), ...
            "emptyCharacterNonRow",struct("Prototype",char.empty(2,0),"Options",{{}}), ...
            "emptyWithExplicitSize",struct("Prototype",[],"Options",{{"Size",[1 NaN]}}));
        DisplayPrototype = struct("row",struct("Prototype",[1 2],"ExpectedSize",[1 NaN]), ...
            "column",struct("Prototype",[1;2],"ExpectedSize",[NaN 1]));
        ScalarPrototype = struct("wholeDouble",3,"single",single(3));
        ExplicitShape = struct("fixedRow",[1 3], ...
            "variableColumn",[NaN 1],"scalar",[1 1]);
        InvalidSize = struct("negative",[-1 1],"infinite",[1 Inf], ...
            "fractional",[1 1.5],"noOrientation",[NaN NaN],"matrix",[2 3], ...
            "higherDimensional",[1 2 3],"text","row", ...
            "emptyRow",[1 0],"emptyColumn",[0 1]);
        UnsupportedArray = struct("matrix",zeros(2,2), ...
            "higherDimensional",zeros(2,2,2),"logicalMatrix",true(2),"stringMatrix",strings(2));
    end

    methods (Test, TestTags = {'Unit'})
        function constructorSetsName(testCase)
            arg = aisdk.LLMToolArgument("x");
            testCase.verifyEqual(arg.Name, "x");
        end

        function defaultDescription(testCase)
            arg = aisdk.LLMToolArgument("x");
            testCase.verifyEqual(arg.Description, "");
        end

        function defaultType(testCase)
            arg = aisdk.LLMToolArgument("x");
            testCase.verifyEqual(arg.DataType, "");
        end

        function positional_defaultsToRequiredTrue(testCase)
            arg = aisdk.LLMToolArgument("x");
            testCase.verifyTrue(arg.Required);
        end

        function noExplicitNameValue_defaultsToFalse(testCase)
            arg = aisdk.LLMToolArgument("x");
            testCase.verifyFalse(arg.NameValue);
        end


        function customValues(testCase)
            arg = aisdk.LLMToolArgument("city", ...
                Description="City name", DataType="string", ...
                Required=false, NameValue=true);
            testCase.verifyEqual(arg.Description, "City name");
            testCase.verifyEqual(arg.DataType, "string");
            testCase.verifyFalse(arg.Required);
            testCase.verifyTrue(arg.NameValue);
        end

        function summaryReturnsTable(testCase)
            args = [aisdk.LLMToolArgument("a", DataType="number", Description="First"), ...
                   aisdk.LLMToolArgument("b", DataType="string", Description="Second")];
            tbl = args.summary;
            testCase.verifyClass(tbl, "table");
            testCase.verifyEqual(height(tbl), 2);
            testCase.verifyEqual(tbl.Name, ["a"; "b"]);
        end

        function summary_mixedSizes_displaysStoredShapes(testCase)
            args = [aisdk.LLMToolArgument("row",Size=[1 NaN]), ...
                aisdk.LLMToolArgument("scalar",Size=[1 1]), ...
                aisdk.LLMToolArgument("unspecified")];
            tbl = args.summary;
            testCase.verifyClass(tbl.Size,"categorical");
            testCase.verifyEqual(string(tbl.Size),["[1 NaN]";"[1 1]";"[]"]);
        end

        function fromPrototypeInfersNumber(testCase)
            args = aisdk.LLMToolArgument(struct("x", pi));
            testCase.verifyEqual(args.DataType, "number");
        end

        function fromPrototypeInfersInteger(testCase)
            args = aisdk.LLMToolArgument(struct("n", int32(5)));
            testCase.verifyEqual(args.DataType, "integer");
        end

        function scalarPrototype_infersTypeFromClass(testCase, ScalarPrototype)
            arg = aisdk.LLMToolArgument(struct("value", ScalarPrototype));
            testCase.verifyEqual(arg.DataType, "number");
        end

        function fromPrototypeInf_infersNumber(testCase)
            args = aisdk.LLMToolArgument(struct("val", Inf));
            testCase.verifyEqual(args.DataType, "number");
        end

        function fromPrototypeNaN_infersNumber(testCase)
            args = aisdk.LLMToolArgument(struct("val", NaN));
            testCase.verifyEqual(args.DataType, "number");
        end

        function arrayPrototype_exposesTypeAndSize(testCase, ArrayPrototype)
            arg = aisdk.LLMToolArgument(struct("values",ArrayPrototype.Prototype));
            testCase.verifyEqual(arg.DataType,ArrayPrototype.ExpectedType);
            testCase.verifyEqual(arg.Size,ArrayPrototype.ExpectedSize);
        end

        function unsupportedArrayPrototype_errors(testCase, UnsupportedArray)
            testCase.verifyError(@() aisdk.LLMToolArgument(struct("values", UnsupportedArray)), ...
                "aisdk:llmToolArgument:arrayShapeNotSupported");
        end

        function characterColumnPrototype_errors(testCase)
            testCase.verifyError(@() aisdk.LLMToolArgument(struct(values=['a';'b'])), ...
                "aisdk:llmToolArgument:characterShapeNotSupported");
        end

        function emptyCharacterPrototype_isScalarString(testCase)
            arg = aisdk.LLMToolArgument(struct(name=''));
            testCase.verifyEqual(arg.DataType,"string");
            testCase.verifyEqual(arg.Size,[1 1]);
        end

        function sizeWithMultipleFields_errors(testCase)
            testCase.verifyError(@() aisdk.LLMToolArgument(struct("a",0,"b",0), Size=[1 3]), ...
                "aisdk:llmToolArgument:sizeRequiresSingleFieldPrototype");
        end

        function unsupportedSize_errors(testCase, InvalidSize)
            testCase.verifyError(@() aisdk.LLMToolArgument(struct("values",0), Size=InvalidSize), ...
                "aisdk:llmToolArgument:invalidSize");
        end

        function explicitTypeAndSize_setsTypeAndDimensions(testCase, ExplicitShape)
            arg = aisdk.LLMToolArgument("x",DataType="number",Size=ExplicitShape);
            testCase.verifyEqual(arg.DataType,"number");
            testCase.verifyEqual(arg.Size,ExplicitShape);
        end

        function prototypeWithExplicitDataType_errors(testCase, ExplicitPrototypeType)
            testCase.verifyError(@() aisdk.LLMToolArgument(struct(x=3),DataType=ExplicitPrototypeType), ...
                "aisdk:llmToolArgument:prototypeWithDataType");
        end

        function scalarDataTypeAssignment_remainsSupported(testCase)
            arg = aisdk.LLMToolArgument("x",DataType="number");
            arg.DataType = "string";
            testCase.verifyEqual(arg.DataType,"string");
        end

        function arrayDataType_errors(testCase)
            testCase.verifyError(@() aisdk.LLMToolArgument("x",DataType="array"), ...
                "aisdk:llmToolArgument:invalidDataType");
        end

        function invalidArrayMetadataAssignment_errors(testCase)
            arg = aisdk.LLMToolArgument(struct(x=[1 2]));
            testCase.verifyError(@() assignProperty(arg,"Size",[2 2]), ...
                "aisdk:llmToolArgument:invalidSize");
        end

        function sizeAssignment_changesScalarArrayShape(testCase)
            arg = aisdk.LLMToolArgument("x",DataType="number");
            arg.Size = [1 3];
            testCase.verifyEqual(arg.Size,[1 3]);
            arg.Size = [];
            testCase.verifyEmpty(arg.Size);
            testCase.verifyEqual(arg.DataType,"number");
        end

        function emptyArrayPrototype_errors(testCase, EmptyPrototype)
            testCase.verifyError(@() aisdk.LLMToolArgument( ...
                struct(x=EmptyPrototype.Prototype),EmptyPrototype.Options{:}), ...
                "aisdk:llmToolArgument:emptyPrototype");
        end

        function arrayArgument_displaysMetadata(testCase, DisplayPrototype)
            arg = aisdk.LLMToolArgument(struct(x=DisplayPrototype.Prototype));
            output = formattedDisplayText(arg);
            testCase.verifySubstring(output,"DataType");
            testCase.verifySubstring(output,"number");
            testCase.verifySubstring(output,"Size");
            testCase.verifySubstring(regexprep(output,"\s+",""), ...
                regexprep(string(mat2str(DisplayPrototype.ExpectedSize)),"\s+",""));
        end

        function scalarArgument_omitsArrayMetadata(testCase)
            arg = aisdk.LLMToolArgument("x",DataType="number");
            output = formattedDisplayText(arg);
            testCase.verifySubstring(output,"DataType");
            testCase.verifyThat(output,~matlab.unittest.constraints.ContainsSubstring("Size"));
        end

        function fromPrototypeInfersString(testCase)
            args = aisdk.LLMToolArgument(struct("s", "hello"));
            testCase.verifyEqual(args.DataType, "string");
        end

        function fromPrototypeInfersBoolean(testCase)
            args = aisdk.LLMToolArgument(struct("flag", true));
            testCase.verifyEqual(args.DataType, "boolean");
        end

        function fromPrototypeMultipleFields(testCase)
            args = aisdk.LLMToolArgument(struct("a", 1, "b", pi));
            testCase.verifyLength(args, 2);
            testCase.verifyEqual(args(1).Name, "a");
            testCase.verifyEqual(args(2).Name, "b");
        end

        function fromPrototype_scalarRequired_appliesToAll(testCase)
            args = aisdk.LLMToolArgument(struct("x", 1, "y", "hi"), Required=false);
            testCase.verifyFalse(args(1).Required);
            testCase.verifyFalse(args(2).Required);
        end

        function fromPrototype_arrayRequired_appliesPerField(testCase)
            args = aisdk.LLMToolArgument(struct("a", 1, "b", 2), Required=[true, false]);
            testCase.verifyTrue(args(1).Required);
            testCase.verifyFalse(args(2).Required);
        end

        function arrayConstruction(testCase)
            args = [aisdk.LLMToolArgument("a"), aisdk.LLMToolArgument("b")];
            testCase.verifyLength(args, 2);
        end

        function emptyArray(testCase)
            args = aisdk.LLMToolArgument.empty(1, 0);
            testCase.verifyEmpty(args);
        end

        function errorOnNumericInput(testCase)
            testCase.verifyError(@() aisdk.LLMToolArgument(42), ...
                "aisdk:llmToolArgument:invalidInput");
        end

        function errorOnLogicalInput(testCase)
            testCase.verifyError(@() aisdk.LLMToolArgument(true), ...
                "aisdk:llmToolArgument:invalidInput");
        end

        function errorOnStringArray(testCase)
            testCase.verifyError(@() aisdk.LLMToolArgument(["a", "b"]), ...
                "aisdk:llmToolArgument:invalidInput");
        end

        function errorOnStructArray(testCase)
            s = [struct("a", 1), struct("a", 2)];
            testCase.verifyError(@() aisdk.LLMToolArgument(s), ...
                "aisdk:llmToolArgument:invalidInput");
        end

        function nonScalarRequired_errors(testCase)
            testCase.verifyError( ...
                @() aisdk.LLMToolArgument("x", Required=[true, false]), ...
                "aisdk:llmToolArgument:nonScalarRequired");
        end

        function nonScalarNameValue_errors(testCase)
            testCase.verifyError( ...
                @() aisdk.LLMToolArgument("x", NameValue=[true, false]), ...
                "aisdk:llmToolArgument:nonScalarNameValue");
        end

        function nameValue_noExplicitRequired_defaultsToFalse(testCase)
            arg = aisdk.LLMToolArgument("x", NameValue=true);
            testCase.verifyFalse(arg.Required);
        end

        function nameValue_explicitRequiredTrue_succeeds(testCase)
            arg = aisdk.LLMToolArgument("x", Required=true, NameValue=true);
            testCase.verifyTrue(arg.Required);
            testCase.verifyTrue(arg.NameValue);
        end

        function positional_explicitRequiredFalse_succeeds(testCase)
            arg = aisdk.LLMToolArgument("x", Required=false);
            testCase.verifyFalse(arg.Required);
            testCase.verifyFalse(arg.NameValue);
        end

        function errorOnComplexNumericInPrototype(testCase)
            testCase.verifyError(@() aisdk.LLMToolArgument(struct("z", 1+2i)), ...
                "aisdk:llmToolArgument:complexValueInPrototype");
        end

        function errorOnNestedStructInPrototype(testCase)
            testCase.verifyError(@() aisdk.LLMToolArgument(struct("s", struct("a", 1))), ...
                "aisdk:unsupportedMATLABType");
        end

        function fromPrototypeNonBaseNumeric_errors(testCase)
            testCase.verifyError(@() aisdk.LLMToolArgument(struct("x", dlarray(0))), ...
                "aisdk:unsupportedMATLABType");
        end
    end

end

function assignProperty(arg,name,value)
arg.(name) = value;
end
