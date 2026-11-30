classdef tAIAgent_display < matlab.unittest.TestCase
% Tests for agent display modes, tool results, and approval messages.

%   Copyright 2026 The MathWorks, Inc.

    properties (TestParameter)
        TextResult = struct( ...
            'quoted', "Use ""IRMonteCarlo"".", ...
            'multiline', "First line" + newline + "Second line", ...
            'characterVector', 'A "quoted" character vector')
    end

    methods (TestClassSetup)
        function addHelpersToPath(testCase)
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture( ...
                fullfile(fileparts(mfilename("fullpath")), "helpers")));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture( ...
                fullfile(fileparts(mfilename("fullpath")), "resources", "functions")));
        end
    end

    methods (Test, TestTags = {'Unit'})
        function run_withTextToolResult_displaysTextDirectly(testCase, TextResult)
            agent = testCase.createAgentWithToolResult(TextResult); %#ok<NASGU> Used by evalc.

            output = evalc('agent.run("Run the tool");');

            testCase.verifySubstring(output, "[function return] " + string(TextResult) + newline);
        end

        function run_withTextToolResult_preservesTextInHistory(testCase, TextResult)
            agent = testCase.createAgentWithToolResult(TextResult);

            evalc('agent.run("Run the tool");');

            results = agent.Messages([agent.Messages.Role] == "tool");
            testCase.verifyEqual(results.Result, string(TextResult));
        end

        function run_withStructuredToolResult_displaysJSON(testCase)
            agent = testCase.createAgentWithToolResult(struct('price', 42)); %#ok<NASGU> Used by evalc.

            output = evalc('agent.run("Run the tool");');

            testCase.verifySubstring(output, "[function return] {""price"":42}" + newline);
        end

        function run_withStructuredToolResult_preservesJSONInHistory(testCase)
            agent = testCase.createAgentWithToolResult(struct('price', 42));

            evalc('agent.run("Run the tool");');

            results = agent.Messages([agent.Messages.Role] == "tool");
            testCase.verifyEqual(results.Result, "{""price"":42}");
        end

        function run_withToolError_displaysMessageWithoutEscapes(testCase)
            tool = aisdk.LLMTool(@failTool, ...
                Name="example", Description="Throws a fixture error", ...
                InputArguments=aisdk.LLMToolArgument.empty(1, 0), ...
                OutputArguments=aisdk.LLMToolArgument.empty(1, 0), ApprovalRequest="never");
            agent = testCase.createAgentWithTool(tool); %#ok<NASGU> Used by evalc.

            output = evalc('agent.run("Run the tool");');

            testCase.verifySubstring(output, "[function return] Error: Missing ""guide.md""." + newline);
        end

        function run_withUnknownTool_displaysLookupMessageWithoutEscapes(testCase)
            agent = testCase.createAgentWithTool(aisdk.tool.LLMTool.empty(1, 0)); %#ok<NASGU> Used by evalc.
            expected = aisdk.internal.MessageCatalog.getMessage("aisdk:invalidFunctionCall", "example");

            output = evalc('agent.run("Run the tool");');

            testCase.verifySubstring(output, "[function return] Error: " + expected + newline);
        end
    end

    methods (Test, TestTags = {'Unit'})
        function displayMode_default_isDetailed(testCase)
            client = MockClient();
            agent = aisdk.AIAgent(client);

            testCase.verifyEqual(agent.DisplayMode, "detailed");
        end

        function displayMode_withDetailed_printsOutput(testCase)
            client = MockClient();
            client.GenerateOutputs = {
                {"Hello!", aisdk.LLMTextMessage("Hello!", Role="assistant"), ...
                 struct("Tokens", struct("NumInputTokens", 10, "NumOutputTokens", 5, ...
                        "NumTotalTokens", 15, "NumCachedInputTokens", 0))}
            };

            agent = aisdk.AIAgent(client, DisplayMode="detailed"); %#ok<NASGU>
            output = evalc('agent.run("Hi");');

            testCase.verifyNotEmpty(output);
            testCase.verifySubstring(output, "Hello!");
        end

        function displayMode_withOff_suppressesOutput(testCase)
            client = MockClient();
            client.GenerateOutputs = {
                {"Hello!", aisdk.LLMTextMessage("Hello!", Role="assistant"), ...
                 struct("Tokens", struct("NumInputTokens", 10, "NumOutputTokens", 5, ...
                        "NumTotalTokens", 15, "NumCachedInputTokens", 0))}
            };

            agent = aisdk.AIAgent(client, DisplayMode="off"); %#ok<NASGU>
            output = evalc('agent.run("Hi");');

            testCase.verifyEmpty(output);
        end

        function displayMode_withInvalidValue_throwsError(testCase)
            client = MockClient();
            testCase.verifyError( ...
                @() aisdk.AIAgent(client, DisplayMode="someNonExistentMode"), ...
                "MATLAB:validators:mustBeMember");
        end

    end

    methods (Test, TestTags = {'Integration'})
        function displayMode_withDetailed_printsToolCallInfo(testCase)
            tool = aisdk.LLMTool(@addTwoNumbers, ApprovalRequest="never");

            tokens = struct("Tokens", struct("NumInputTokens", 10, "NumOutputTokens", 5, ...
                "NumTotalTokens", 15, "NumCachedInputTokens", 0));

            client = MockClient();
            client.GenerateOutputs = {
                {"", aisdk.LLMToolCallMessage("addTwoNumbers", struct("a", 2, "b", 3), ToolCallID="call_1"), tokens}
                {"5.", aisdk.LLMTextMessage("5.", Role="assistant"), tokens}
            };

            agent = aisdk.AIAgent(client, Tools=tool, DisplayMode="detailed"); %#ok<NASGU>
            output = evalc('agent.run("Add 2+3.");');

            testCase.verifySubstring(output, "addTwoNumbers");
        end

    end

    methods (Test, TestTags = {'Unit'})
        function run_displayModeDetailed_overridesAgentOff(testCase)
            client = MockClient();
            client.GenerateOutputs = {
                {"Hello!", aisdk.LLMTextMessage("Hello!", Role="assistant"), ...
                 struct("Tokens", struct("NumInputTokens", 10, "NumOutputTokens", 5, ...
                        "NumTotalTokens", 15, "NumCachedInputTokens", 0))}
            };

            agent = aisdk.AIAgent(client, DisplayMode="off"); %#ok<NASGU>
            output = evalc('agent.run("Hi", DisplayMode="detailed");');

            testCase.verifySubstring(output, "Hello!");
        end

        function run_displayModeOff_overridesAgentDetailed(testCase)
            client = MockClient();
            client.GenerateOutputs = {
                {"Hello!", aisdk.LLMTextMessage("Hello!", Role="assistant"), ...
                 struct("Tokens", struct("NumInputTokens", 10, "NumOutputTokens", 5, ...
                        "NumTotalTokens", 15, "NumCachedInputTokens", 0))}
            };

            agent = aisdk.AIAgent(client, DisplayMode="detailed"); %#ok<NASGU>
            output = evalc('agent.run("Hi", DisplayMode="off");');

            testCase.verifyEmpty(output);
        end

        function run_displayModeOverride_restoresAfterRun(testCase)
            client = MockClient();
            client.GenerateOutputs = {
                {"Hello!", aisdk.LLMTextMessage("Hello!", Role="assistant"), ...
                 struct("Tokens", struct("NumInputTokens", 10, "NumOutputTokens", 5, ...
                        "NumTotalTokens", 15, "NumCachedInputTokens", 0))}
            };

            agent = aisdk.AIAgent(client, DisplayMode="off");
            evalc('agent.run("Hi", DisplayMode="detailed");');

            testCase.verifyEqual(agent.DisplayMode, "off");
        end

        function displayMode_withDeniedCallAndMessage_printsDeniedWithMessage(testCase)
            agent = agentWithGatedTool( ...
                @(~,~) struct("Approved", false, "Permanent", false, ...
                    "Reason", "not safe")); %#ok<NASGU>

            output = evalc('agent.run("Add 2+3.");');

            expected = aisdk.internal.MessageCatalog.getMessage( ...
                "aisdk:agent:approvalDisplayDeniedWithMessage", ...
                "addTwoNumbers", "not safe");
            testCase.verifySubstring(output, expected);
        end

        function displayMode_withDeniedCallAndNoMessage_printsDeniedAlone(testCase)
            agent = agentWithGatedTool( ...
                @(~,~) struct("Approved", false, "Permanent", false, ...
                    "Reason", "")); %#ok<NASGU>

            output = evalc('agent.run("Add 2+3.");');

            expected = aisdk.internal.MessageCatalog.getMessage( ...
                "aisdk:agent:approvalDisplayDenied", "addTwoNumbers");
            testCase.verifySubstring(output, expected);
        end

        function displayMode_withApprovedCallAndMessage_printsApprovedWithMessage(testCase)
            agent = agentWithGatedTool( ...
                @(~,~) struct("Approved", true, "Permanent", false, ...
                    "Reason", "looks fine")); %#ok<NASGU>

            output = evalc('agent.run("Add 2+3.");');

            expected = aisdk.internal.MessageCatalog.getMessage( ...
                "aisdk:agent:approvalDisplayApprovedWithMessage", ...
                "addTwoNumbers", "looks fine");
            testCase.verifySubstring(output, expected);
        end

        function displayMode_withApprovedCallAndNoMessage_printsApprovedAlone(testCase)
            agent = agentWithGatedTool( ...
                @(~,~) struct("Approved", true, "Permanent", false, ...
                    "Reason", "")); %#ok<NASGU>

            output = evalc('agent.run("Add 2+3.");');

            expected = aisdk.internal.MessageCatalog.getMessage( ...
                "aisdk:agent:approvalDisplayApproved", "addTwoNumbers");
            testCase.verifySubstring(output, expected);
        end

        function displayMode_withPermanentApproval_printsPermanently(testCase)
            agent = agentWithGatedTool( ...
                @(~,~) struct("Approved", true, "Permanent", true, ...
                    "Reason", "trusted"), "once"); %#ok<NASGU>

            output = evalc('agent.run("Add 2+3.");');

            expected = aisdk.internal.MessageCatalog.getMessage( ...
                "aisdk:agent:approvalDisplayApprovedPermanentlyWithMessage", ...
                "addTwoNumbers", "trusted");
            testCase.verifySubstring(output, expected);
        end

        function displayMode_withPermanentApprovalOfAlwaysTool_omitsPermanently(testCase)
            agent = agentWithGatedTool( ...
                @(~,~) struct("Approved", true, "Permanent", true, ...
                    "Reason", ""), "always"); %#ok<NASGU>

            output = evalc('agent.run("Add 2+3.");');

            expected = aisdk.internal.MessageCatalog.getMessage( ...
                "aisdk:agent:approvalDisplayApproved", "addTwoNumbers");
            testCase.verifySubstring(output, expected);

            permanentLine = aisdk.internal.MessageCatalog.getMessage( ...
                "aisdk:agent:approvalDisplayApprovedPermanently", "addTwoNumbers");
            testCase.verifyThat(output, ...
                ~matlab.unittest.constraints.ContainsSubstring(permanentLine));
        end

        function displayMode_withThrowingCallback_printsApprovalUnavailable(testCase)
            agent = agentWithGatedTool(@failToApprove); %#ok<NASGU>

            output = evalc('agent.run("Add 2+3.");');

            reason = aisdk.internal.MessageCatalog.getMessage( ...
                "aisdk:agent:approvalFcnFailed", "callback exploded");
            expected = aisdk.internal.MessageCatalog.getMessage( ...
                "aisdk:agent:approvalDisplayUnavailableWithMessage", ...
                "addTwoNumbers", reason);
            testCase.verifySubstring(output, expected);

            deniedLine = aisdk.internal.MessageCatalog.getMessage( ...
                "aisdk:agent:approvalDisplayDeniedWithMessage", "addTwoNumbers", reason);
            testCase.verifyThat(output, ...
                ~matlab.unittest.constraints.ContainsSubstring(deniedLine));
        end


    end

    methods (Access = private)
        function agent = createAgentWithToolResult(testCase, toolResult)
            tool = aisdk.LLMTool(@() toolResult, ...
                Name="example", Description="Returns a fixture result", ...
                InputArguments=aisdk.LLMToolArgument.empty(1, 0), ...
                OutputArguments=aisdk.LLMToolArgument.empty(1, 0), ApprovalRequest="never");
            agent = testCase.createAgentWithTool(tool);
        end

        function agent = createAgentWithTool(~, tool)
            client = MockClient();
            tokenInfo = struct('Tokens', struct('NumInputTokens', 0, ...
                'NumOutputTokens', 0, 'NumTotalTokens', 0, 'NumCachedInputTokens', 0));
            client.GenerateOutputs = {
                {"", aisdk.LLMToolCallMessage("example", struct(), ToolCallID="call_1"), tokenInfo}
                {"Done", aisdk.LLMTextMessage("Done", Role="assistant"), tokenInfo}
            };
            agent = aisdk.AIAgent(client, Tools=tool, DisplayMode="detailed");
        end
    end
end

function output = failTool() %#ok<STOUT>
    error("test:toolFailure", 'Missing "guide.md".');
end

function agent = agentWithGatedTool(approvalFcn, approvalRequest)
    % An agent with one approval-gated tool call followed by a final text
    % response, with the detailed display on.
    arguments
        approvalFcn     (1,1) function_handle
        approvalRequest (1,1) string = "always"
    end

    tool = aisdk.LLMTool(@addTwoNumbers, ApprovalRequest=approvalRequest);

    tokens = struct("Tokens", struct("NumInputTokens", 10, "NumOutputTokens", 5, ...
        "NumTotalTokens", 15, "NumCachedInputTokens", 0));

    client = MockClient();
    client.GenerateOutputs = {
        {"", aisdk.LLMToolCallMessage("addTwoNumbers", struct("a", 2, "b", 3), ToolCallID="call_1"), tokens}
        {"Done.", aisdk.LLMTextMessage("Done.", Role="assistant"), tokens}
    };

    agent = aisdk.AIAgent(client, Tools=tool, ApprovalFcn=approvalFcn, ...
        DisplayMode="detailed");
end

function result = failToApprove(~, ~) %#ok<STOUT>
    % A named function is needed: an anonymous @(~,~) error(...) raises an
    % output-count error rather than this one, because the body of an
    % anonymous function must be an expression that produces a value.
    error("test:approvalFailed", "callback exploded");
end
