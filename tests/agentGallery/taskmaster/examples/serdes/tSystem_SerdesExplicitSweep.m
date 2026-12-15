classdef tSystem_SerdesExplicitSweep < matlab.unittest.TestCase
%TSYSTEM_SERDESEXPLICITSWEEP  An agent sweeps a SerDes parameter over listed values.
%   Test procedure: design-artifacts/test-artifacts/TP-LLMToolArgument-Array-Support.md

% Copyright 2026 The MathWorks, Inc.

    properties (Constant)
        SweepValues = [0 3 6 9 12]
    end

    methods (TestClassSetup)
        function addToPath(testCase)
            testCase.assumeNotEmpty(ver("serdes"), "Requires SerDes Toolbox");
            repoRoot = fileparts(mfilename("fullpath"));
            for i = 1:5
                repoRoot = fileparts(repoRoot);
            end
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture( ...
                fullfile(repoRoot, "agentGallery", "taskmaster", "examples", "serdes", "tools")));
        end
    end

    methods (Test, TestTags = {'System', 'Live'})
        function run_withExplicitSweepValues_sweepsEveryValue(testCase)
            % The system and channel are set up directly, so the agent's
            % only job is the vector input under test.
            [~, workspace] = createSerdesSystem(struct());
            [~, workspace] = configureChannel(workspace, Loss=5);
            sweepTool = aisdk.LLMTool(@sweepParameter, Workspace="agent", ApprovalRequest="never");
            agent = aisdk.AIAgent(aisdk.LLMClient("openai", "gpt-6-luna", ReasoningEffort="none"), ...
                Tools=sweepTool, Workspace=workspace, DisplayMode="off");

            run(agent, "Sweep the CTLE AC gain (CTLEACGain) over exactly " + ...
                "these values in dB: 0, 3, 6, 9, and 12.", ToolChoice="required");

            testCase.assertTrue(isfield(agent.Workspace, "sweep"), "Sweep did not run");
            testCase.verifyEqual(agent.Workspace.sweep.parameter, "CTLEACGain");
            testCase.verifyEqual(agent.Workspace.sweep.values, testCase.SweepValues);
            testCase.verifyNumElements(agent.Workspace.sweep.EH, numel(testCase.SweepValues));
        end
    end
end
