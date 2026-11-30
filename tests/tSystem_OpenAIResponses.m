classdef tSystem_OpenAIResponses < hSystemOpenAICommon
% tSystem_OpenAIResponses - Tests verifying the high-level requirements for the OpenAI Responses API.

%   Copyright 2026 The MathWorks, Inc.

    properties (Constant)
        Provider = "openai-responses"
        ModelName = "gpt-6-luna"
        ClientClass = "aisdk.client.OpenAIResponsesClient"
        EndpointPath = "responses"
    end

    properties (Constant, Access=private)
        %ReasoningModel   Reasoning model the chained tool case runs against.
        %   Kept as a constant rather than written inline so that retargeting
        %   the case at a newer reasoning model is a one-line change.
        ReasoningModel = "gpt-6-luna"
    end

    properties (TestParameter)
        Streaming = struct( ...
            "nonStreaming", struct("streamArgs", {{}}), ...
            "streaming", struct("streamArgs", {{"StreamFcn", @(~) []}}))
    end

    methods (Test, TestTags = {'System'})

        %% The Responses API runs a reasoning model through a chained tool loop

        function run_withReasoningModelAndChainedTools_completesToolLoop(testCase, Streaming)
            client = aisdk.LLMClient(testCase.Provider, testCase.ReasoningModel, ...
                "ReasoningEffort", "low", Streaming.streamArgs{:});
            tool = aisdk.LLMTool(@addTwoNumbers, ApprovalRequest="never");
            agent = aisdk.AIAgent(client, ...
                SystemPrompt="Use the provided tool for every addition, one addition per call.", ...
                Tools=tool, DisplayMode="off");

            response = run(agent, "Compute (1234 + 5678) + 4321.");

            % The second addition needs the first result, so the two calls
            % arrive in separate turns of the tool loop.
            toolResults = testCase.verifyHasRole(agent.Messages, "tool");
            testCase.assertGreaterThanOrEqual(numel(toolResults), 2, ...
                "Expected one tool call per addition");
            testCase.verifySubstring(toolResults(end).Result, "11233");
            testCase.verifyNonEmptyResponse(response);
        end
    end
end
