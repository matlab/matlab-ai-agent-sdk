classdef tSystem_ArrayToolArgs < matlab.unittest.TestCase
% tSystem_ArrayToolArgs - An agent passes a list to a vector tool input.
%   Test procedure: design-artifacts/test-artifacts/TP-LLMToolArgument-Array-Support.md

%   Copyright 2026 The MathWorks, Inc.

    properties
        Client = aisdk.LLMClient("openai", "gpt-6-luna", ReasoningEffort="none")
    end

    methods (TestClassSetup)
        function addToPath(testCase)
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture( ...
                fullfile(fileparts(mfilename("fullpath")), "resources", "functions")));
        end
    end

    methods (Test, TestTags = {'System', 'Live'})
        function run_withRowVectorDeclaration_passesListAsRow(testCase)
            tool = aisdk.LLMTool(@describeRowVector, ApprovalRequest="never");
            agent = aisdk.AIAgent(testCase.Client, Tools=tool, DisplayMode="off");

            run(agent, "Use describeRowVector on the values 4, 5, 6, and 7.", ...
                ToolChoice="required");

            result = firstToolResult(testCase, agent);
            testCase.verifySubstring(result, "size=[1 4]");
            testCase.verifySubstring(result, "sum=22");
        end
    end
end

function result = firstToolResult(testCase, agent)
toolResults = agent.Messages([agent.Messages.Role] == "tool");
testCase.assertNotEmpty(toolResults, "Tool was not called");
result = toolResults(1).Result;
end
