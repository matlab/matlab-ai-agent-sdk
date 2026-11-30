classdef tAIAgent_Skills < matlab.unittest.TestCase
% Tests for AIAgent skills integration.

%   Copyright 2026 The MathWorks, Inc.

    properties (TestParameter)
        ResourceIdentifier = struct( ...
            'skillNamePrefixedPath', "my-skill/references/guide.md", ...
            'folderPath', "parent/skill-folder/references/guide.md")
    end

    methods (TestClassSetup)
        function addResourcesToPath(testCase)
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture( ...
                fullfile(fileparts(mfilename('fullpath')), "helpers")));
        end
    end

    % Tests that exercise AIAgent alone, with no SkillRegistry involved.
    methods (Test, TestTags = {'Unit'})

        function constructWithoutSkillDirectories_hasNoLoadSkillTool(testCase)
            agent = aisdk.AIAgent(MockClient());
            testCase.verifyError( ...
                @() agent.Tools.select("loadSkill"), ...
                "aisdk:invalidFunctionCall");
        end

        function skills_withoutSkillDirectories_returnsEmpty(testCase)
            agent = aisdk.AIAgent(MockClient());
            testCase.verifyEqual(agent.Skills, string.empty(0, 1));
        end

        function loadSkill_noRegistry_throwsNoSkillsConfigured(testCase)
            agent = aisdk.AIAgent(MockClient(), DisplayMode="off");
            testCase.verifyError( ...
                @() agent.loadSkill("anything"), ...
                "aisdk:skills:NoSkillsConfigured");
        end

    end

    % Tests that pair a real AIAgent with a real SkillRegistry, and in many
    % cases drive the full run loop or touch the filesystem.
    methods (Test, TestTags = {'Integration'})

        %% Construction & tool wiring

        function constructWithSkillDirectories_addsLoadSkillToTools(testCase)
            tmpDir = testCase.createTemporaryFolder();
            skillDir = fullfile(tmpDir, "my-skill");
            mkdir(skillDir);
            writelines(["---"; "name: my-skill"; "description: desc"; "---"; "Body"], ...
                fullfile(skillDir, "SKILL.md"));

            agent = aisdk.AIAgent(MockClient(), SkillDirectories=tmpDir);
            tool = agent.Tools.select("loadSkill");
            testCase.verifyEqual(tool.Name, "loadSkill");
        end

        function constructWithMismatchedFolderName_loadsByFrontmatterName(testCase)
            tmpDir = testCase.createTemporaryFolder();
            skillDir = fullfile(tmpDir, "prism_naming");
            mkdir(skillDir);
            writelines(["---"; "name: prism-name-forge"; ...
                "description: Name things"; "---"; "Skill body"], ...
                fullfile(skillDir, "SKILL.md"));

            agent = aisdk.AIAgent(MockClient(), SkillDirectories=tmpDir, ...
                DisplayMode="off");
            testCase.verifyEqual(agent.Skills, "prism-name-forge");
            agent.loadSkill("prism-name-forge");
            results = testCase.getToolResults(agent);
            testCase.verifyEqual(results(end).Result, "Skill body" + newline);
        end

        function constructWithSkillRegistry_addsLoadSkillToTools(testCase)
            reg = testCase.createStubRegistry();
            agent = aisdk.AIAgent(MockClient());
            agent.SkillRegistry = reg;
            tool = agent.Tools.select("loadSkill");
            testCase.verifyEqual(tool.Name, "loadSkill");
        end

        function setSkillDirectoriesAfterConstruction_addsLoadSkillTool(testCase)
            tmpDir = testCase.createTemporaryFolder();
            skillDir = fullfile(tmpDir, "my-skill");
            mkdir(skillDir);
            writelines(["---"; "name: my-skill"; "description: desc"; "---"; "Body"], ...
                fullfile(skillDir, "SKILL.md"));

            agent = aisdk.AIAgent(MockClient());
            agent.SkillDirectories = tmpDir;
            tool = agent.Tools.select("loadSkill");
            testCase.verifyEqual(tool.Name, "loadSkill");
        end

        function setSkillDirectoriesToInvalidPath_preservesPreviousConfiguration(testCase)
            tmpDir = testCase.createTemporaryFolder();
            skillDir = fullfile(tmpDir, "my-skill");
            mkdir(skillDir);
            writelines(["---"; "name: my-skill"; "description: desc"; "---"; "Body"], ...
                fullfile(skillDir, "SKILL.md"));

            agent = aisdk.AIAgent(MockClient(), SkillDirectories=tmpDir);
            missingDir = replace(fullfile(tmpDir, "missing"), filesep, "/");
            testCase.verifyError( ...
                @() testCase.assignSkillDirectories(agent, missingDir), ...
                "aisdk:skills:DirectoryNotFound");
            testCase.verifyEqual(agent.SkillDirectories, string(tmpDir));
            testCase.verifyEqual(agent.Skills, "my-skill");
            testCase.verifyEqual(agent.Tools.select("loadSkill").Name, "loadSkill");
        end

        %% Skills property

        function skills_withSkillDirectories_returnsSkillNames(testCase)
            reg = testCase.createStubRegistry();
            agent = aisdk.AIAgent(MockClient());
            agent.SkillRegistry = reg;
            testCase.verifyEqual(sort(agent.Skills), sort(["valid-skill"; "another-skill"]));
        end

        function skills_afterSettingSkillDirectoriesToEmpty_returnsEmpty(testCase)
            tmpDir = testCase.createTemporaryFolder();
            skillDir = fullfile(tmpDir, "my-skill");
            mkdir(skillDir);
            writelines(["---"; "name: my-skill"; "description: desc"; "---"; "Body"], ...
                fullfile(skillDir, "SKILL.md"));

            agent = aisdk.AIAgent(MockClient(), SkillDirectories=tmpDir);
            testCase.verifyNotEmpty(agent.Skills);
            agent.SkillDirectories = string.empty(1, 0);
            testCase.verifyEmpty(agent.Skills);
        end

        function skills_registryWithNoSkills_returnsEmptyColumn(testCase)
            emptyDiscoverFcn = @(~) deal(string.empty(1,0), zeros(1, 0));
            tmpDir = testCase.createTemporaryFolder();
            reg = aisdk.internal.SkillRegistry(tmpDir, ...
                DiscoverSkillsFcn=emptyDiscoverFcn);
            agent = aisdk.AIAgent(MockClient());
            agent.SkillRegistry = reg;
            testCase.verifyEqual(agent.Skills, string.empty(0, 1));
        end

        %% System prompt

        function systemPrompt_includesSkillCatalog(testCase)
            reg = testCase.createStubRegistry();
            client = MockClient();
            client.GenerateOutputs = {testCase.textResponse("Hello")};
            agent = aisdk.AIAgent(client, SystemPrompt="You are helpful.", ...
                DisplayMode="off");
            agent.SkillRegistry = reg;
            run(agent, "hi");
            msgs = client.GenerateInputs{1};
            systemContent = msgs(1).Text;
            testCase.verifySubstring(systemContent, "valid-skill");
            testCase.verifySubstring(systemContent, "another-skill");
        end

        function systemPrompt_namesLoadSkillTool(testCase)
            client = MockClient();
            client.GenerateOutputs = {testCase.textResponse("Hello")};
            agent = aisdk.AIAgent(client, DisplayMode="off");
            agent.SkillRegistry = testCase.createStubRegistry();
            run(agent, "hi");
            msgs = client.GenerateInputs{1};
            testCase.verifySubstring(msgs(1).Text, "loadSkill tool");
        end

        %% run -- LLM-triggered loadSkill

        function run_llmCallsLoadSkillWithName_returnsSkillBody(testCase)
            reg = testCase.createStubRegistry();
            client = MockClient();
            client.GenerateOutputs = {
                testCase.toolCallResponse("loadSkill", struct('name', 'valid-skill'), "call_1")
                testCase.textResponse("Done.")
            };
            agent = aisdk.AIAgent(client, DisplayMode="off");
            agent.SkillRegistry = reg;
            run(agent, "help");
            toolResults = testCase.getToolResults(agent);
            testCase.verifySubstring(toolResults(1).Result, ...
                "This is the body of the valid skill");
        end

        function run_withSkillNameResourcePath_passesResourceContentToModel(testCase)
            root = testCase.createTemporaryFolder();
            testCase.writeSkillWithGuide(root, "skill-folder", "my-skill", "guide content");
            client = MockClient();
            client.GenerateOutputs = {
                testCase.toolCallResponse("loadSkill", ...
                    struct('name', 'my-skill/references/guide.md'), "call_1")
                testCase.textResponse("Done.")
            };
            agent = aisdk.AIAgent(client, SkillDirectories=root, DisplayMode="off");

            run(agent, "help");

            messages = client.GenerateInputs{2};
            results = messages([messages.Role] == "tool");
            testCase.assertNumElements(results, 1);
            testCase.verifyEqual(results.Result, "guide content");
            testCase.verifyEqual(results.ToolCallID, "call_1");
        end

        function run_llmCallsLoadSkillUnknownName_returnsErrorResultToLLM(testCase)
            reg = testCase.createStubRegistry();
            client = MockClient();
            client.GenerateOutputs = {
                testCase.toolCallResponse("loadSkill", struct('name', 'nonexistent'), "call_1")
                testCase.textResponse("Sorry.")
            };
            agent = aisdk.AIAgent(client, DisplayMode="off");
            agent.SkillRegistry = reg;
            response = run(agent, "help");
            toolResults = testCase.getToolResults(agent);
            testCase.verifyNotEmpty(toolResults);
            testCase.verifyFalse(contains(toolResults(1).Result, ...
                "This is the body of the valid skill"));
            testCase.verifyEqual(response, "Sorry.");
        end

        %% loadSkill method

        function loadSkill_injectsSkillBodyAsToolResult(testCase)
            reg = testCase.createStubRegistry();
            agent = aisdk.AIAgent(MockClient(), DisplayMode="off");
            agent.SkillRegistry = reg;
            agent.loadSkill("valid-skill");
            toolResults = testCase.getToolResults(agent);
            testCase.verifySubstring(toolResults(1).Result, ...
                "This is the body of the valid skill");
        end

        function loadSkill_withDetailedDisplay_printsLoadSkillCall(testCase)
            reg = testCase.createStubRegistry();
            agent = aisdk.AIAgent(MockClient(), DisplayMode="detailed");
            agent.SkillRegistry = reg;
            output = evalc('agent.loadSkill("valid-skill")');
            testCase.verifySubstring(output, "[call function loadSkill");
            testCase.verifySubstring(output, "[function return]");
        end

        function loadSkill_unknownName_throwsSkillNotFound(testCase)
            reg = testCase.createStubRegistry();
            agent = aisdk.AIAgent(MockClient(), DisplayMode="off");
            agent.SkillRegistry = reg;
            testCase.verifyError( ...
                @() agent.loadSkill("nonexistent"), ...
                "aisdk:skills:SkillNotFound");
        end

        function loadSkill_calledTwice_isAdditive(testCase)
            reg = testCase.createStubRegistry();
            agent = aisdk.AIAgent(MockClient(), DisplayMode="off");
            agent.SkillRegistry = reg;
            agent.loadSkill("valid-skill");
            agent.loadSkill("another-skill");
            toolResults = testCase.getToolResults(agent);
            testCase.verifyLength(toolResults, 2);
            testCase.verifySubstring(toolResults(1).Result, ...
                "This is the body of the valid skill");
            testCase.verifySubstring(toolResults(2).Result, ...
                "Body of another skill");
        end

        function loadSkill_calledTwiceWithSameName_hasUniqueToolCallIDs(testCase)
            reg = testCase.createStubRegistry();
            agent = aisdk.AIAgent(MockClient(), DisplayMode="off");
            agent.SkillRegistry = reg;
            agent.loadSkill("valid-skill");
            agent.loadSkill("valid-skill");
            msgs = agent.Messages;
            callMsgs = msgs(arrayfun(@(m) isa(m, 'aisdk.LLMToolCallMessage'), msgs));
            ids = [callMsgs.ToolCallID];
            testCase.verifyEqual(numel(ids), numel(unique(ids)));
        end

        function loadSkill_recordsCallUnderToolName(testCase)
            % A manual load looks to the model like a call of the tool it
            % would use itself, so the history stays consistent with Tools.
            agent = aisdk.AIAgent(MockClient(), DisplayMode="off");
            agent.SkillRegistry = testCase.createStubRegistry();
            agent.loadSkill("valid-skill");
            msgs = agent.Messages;
            callMsg = msgs(arrayfun(@(m) isa(m, 'aisdk.LLMToolCallMessage'), msgs));
            resultMsg = msgs(arrayfun(@(m) isa(m, 'aisdk.LLMToolResultMessage'), msgs));
            testCase.verifyEqual(callMsg.Name, "loadSkill");
            testCase.verifyEqual(resultMsg.Name, "loadSkill");
        end

        function loadSkill_withMismatchedFolderName_injectsRequestedResource(testCase)
            % root/parent/skill-folder/
            %   SKILL.md                    name: my-skill
            %   references/guide.md
            root = testCase.createTemporaryFolder();
            testCase.writeSkillWithGuide(root, "parent/skill-folder", "my-skill", "guide content");
            agent = aisdk.AIAgent(MockClient(), SkillDirectories=root, DisplayMode="off");

            agent.loadSkill("my-skill", "references/guide.md");

            results = testCase.getToolResults(agent);
            testCase.assertNumElements(results, 1);
            testCase.verifyEqual(results.Result, "guide content");
        end

        function loadSkill_withNestedSkillResource_recordsResourceContentInHistory(testCase)
            % root/matlab/
            %   SKILL.md                    name: matlab
            %   signal/
            %     SKILL.md                  name: signal
            %     references/details.md
            root = testCase.createTemporaryFolder();
            parent = fullfile(root, "matlab");
            child = fullfile(parent, "signal");
            mkdir(fullfile(child, "references"));
            writelines(["---"; "name: matlab"; "description: parent"; "---"; "Parent"], ...
                fullfile(parent, "SKILL.md"));
            writelines(["---"; "name: signal"; "description: child"; "---"; "Child"], ...
                fullfile(child, "SKILL.md"));
            resourceFile = fullfile(child, "references", "details.md");
            writelines("Details", resourceFile);
            expected = string(fileread(resourceFile));
            agent = aisdk.AIAgent(MockClient(), SkillDirectories=root, DisplayMode="off");

            agent.loadSkill("signal", "references/details.md");

            results = testCase.getToolResults(agent);
            testCase.assertNumElements(results, 1);
            testCase.verifyEqual(results.Result, expected);
        end

        function loadSkill_withNestedSkillResourceRequestedFromParent_throwsResourceNotFound(testCase)
            % root/matlab/
            %   SKILL.md                    name: matlab
            %   signal/
            %     SKILL.md                  name: signal
            %     guide.md                  belongs to signal, not matlab
            root = testCase.createTemporaryFolder();
            parent = fullfile(root, "matlab");
            child = fullfile(parent, "signal");
            mkdir(child);
            writelines(["---"; "name: matlab"; "description: parent"; "---"; "Parent"], ...
                fullfile(parent, "SKILL.md"));
            writelines(["---"; "name: signal"; "description: child"; "---"; "Child"], ...
                fullfile(child, "SKILL.md"));
            writelines("Guide", fullfile(child, "guide.md"));
            agent = aisdk.AIAgent(MockClient(), SkillDirectories=root, DisplayMode="off");

            testCase.verifyError(@() agent.loadSkill("matlab", "signal/guide.md"), ...
                "aisdk:skills:ResourceNotFound");
        end

        function loadSkill_withResourceAtDepthSix_loadsResourceContent(testCase)
            % root/                               depth 0
            %   category/skill-folder/            depth 2
            %     SKILL.md                        name: my-skill
            %     scripts/+module/+backgroundtask/templates/  depth 6
            %       template.m
            root = testCase.createTemporaryFolder();
            skillFolder = fullfile(root, "category", "skill-folder");
            folder = fullfile(skillFolder, "scripts", "+module", "+backgroundtask", "templates");
            mkdir(folder);
            writelines(["---"; "name: my-skill"; "description: desc"; "---"; "Body"], ...
                fullfile(skillFolder, "SKILL.md"));
            testCase.writeExactText(fullfile(folder, "template.m"), "Template content");
            agent = aisdk.AIAgent(MockClient(), SkillDirectories=root, DisplayMode="off");

            agent.loadSkill("my-skill", "scripts/+module/+backgroundtask/templates/template.m");

            results = testCase.getToolResults(agent);
            testCase.verifyEqual(results.Result, "Template content");
        end

        function loadSkill_withDetailedDisplay_printsResourceTextWithoutEscapes(testCase)
            root = testCase.createTemporaryFolder();
            content = "Use ""IRMonteCarlo""." + newline + "See the example.";
            testCase.writeSkillWithGuide(root, "skill-folder", "my-skill", content);
            agent = aisdk.AIAgent(MockClient(), SkillDirectories=root, DisplayMode="detailed"); %#ok<NASGU> Used by evalc.

            output = evalc('agent.loadSkill("my-skill", "references/guide.md");');

            testCase.verifySubstring(output, "[function return] " + content + newline);
        end

        function loadSkill_withUnknownSkill_reportsErrorAtCaller(testCase)
            root = testCase.createTemporaryFolder();
            skillFolder = fullfile(root, "my-skill");
            mkdir(skillFolder);
            writelines(["---"; "name: my-skill"; "description: desc"; "---"; "Body"], ...
                fullfile(skillFolder, "SKILL.md"));
            agent = aisdk.AIAgent(MockClient(), SkillDirectories=root, DisplayMode="off");

            % Lookup errors must point to this caller rather than registry internals.
            % The identifier stays the same even if the error points to the wrong location.
            caught = MException.empty;
            try
                agent.loadSkill("unknown-skill");
            catch exception
                caught = exception;
            end

            testCase.assertNotEmpty(caught, "Expected a skill lookup error.");
            testCase.verifyEqual(caught.identifier, 'aisdk:skills:SkillNotFound');
            testCase.assertNotEmpty(caught.stack);
            testCase.verifySubstring(caught.stack(1).name, ...
                'loadSkill_withUnknownSkill_reportsErrorAtCaller');
        end

        function loadSkill_withUnexpectedScanError_preservesOriginatingFrame(testCase)
            callbacks = containers.Map({'snapshot'}, {@() table()});
            registry = aisdk.internal.SkillRegistry(pwd, ...
                DiscoverSkillsFcn=@(~) deal(strings(1, 0), zeros(1, 0)), ...
                SnapshotFcn=@(~) feval(callbacks('snapshot')));
            agent = aisdk.AIAgent(MockClient(), DisplayMode="off");
            agent.SkillRegistry = registry;
            callbacks('snapshot') = @failToReadSnapshot; %#ok<NASGU> Handle captured by SnapshotFcn.

            % Unexpected failures must retain their originating frame for diagnosis.
            % The identifier stays the same even if the original failure location is lost.
            caught = MException.empty;
            try
                agent.loadSkill("valid-skill");
            catch exception
                caught = exception;
            end

            testCase.assertNotEmpty(caught, "Expected the injected scan failure.");
            testCase.verifyEqual(caught.identifier, 'test:scanFailure');
            testCase.verifyTrue(any(contains(string({caught.stack.name}), ...
                "failToReadSnapshot")));
        end

        function loadSkill_withResourcePath_recordsSkillNamePrefixedResourcePathInHistory(testCase)
            root = testCase.createTemporaryFolder();
            testCase.writeSkillWithGuide(root, "skill-folder", "my-skill", "guide content");
            agent = aisdk.AIAgent(MockClient(), SkillDirectories=root, DisplayMode="off");

            agent.loadSkill("my-skill", "references/guide.md");

            messages = agent.Messages;
            calls = messages(arrayfun(@(message) isa(message, 'aisdk.LLMToolCallMessage'), messages));
            testCase.assertNumElements(calls, 1);
            testCase.verifyEqual(calls.Arguments, ...
                struct('name', 'my-skill/references/guide.md'));
        end

        function loadSkill_withResourcePathAsSkillName_throwsSkillNotFound(testCase, ResourceIdentifier)
            % root/parent/skill-folder/
            %   SKILL.md                    name: my-skill
            %   references/guide.md
            root = testCase.createTemporaryFolder();
            testCase.writeSkillWithGuide(root, "parent/skill-folder", "my-skill", "guide content");
            agent = aisdk.AIAgent(MockClient(), SkillDirectories=root, DisplayMode="off");

            testCase.verifyError(@() agent.loadSkill(ResourceIdentifier), ...
                "aisdk:skills:SkillNotFound");
        end

        function loadSkill_withUnregisteredResource_throwsResourceNotFound(testCase)
            root = testCase.createTemporaryFolder();
            testCase.writeSkillWithGuide(root, "skill-folder", "my-skill", "guide content");
            agent = aisdk.AIAgent(MockClient(), SkillDirectories=root, DisplayMode="off");

            testCase.verifyError(@() agent.loadSkill("my-skill", "references/missing.md"), ...
                "aisdk:skills:ResourceNotFound");
        end

        function loadSkill_withEmptyResourcePath_throwsValidationError(testCase)
            root = testCase.createTemporaryFolder();
            testCase.writeSkillWithGuide(root, "skill-folder", "my-skill", "guide content");
            agent = aisdk.AIAgent(MockClient(), SkillDirectories=root, DisplayMode="off");

            testCase.verifyError(@() agent.loadSkill("my-skill", ""), ...
                "aisdk:skills:EmptyResourcePath");
        end

        function loadSkill_afterCurrentFolderChanges_loadsRegisteredResource(testCase)
            % parent/
            %   skills/skill-folder/
            %     SKILL.md                  name: my-skill
            %     references/guide.md
            % Register relative to parent, then change to an unrelated folder.
            parent = testCase.createTemporaryFolder();
            root = fullfile(parent, "skills");
            testCase.writeSkillWithGuide(root, "skill-folder", "my-skill", "guide content");
            testCase.applyFixture(matlab.unittest.fixtures.CurrentFolderFixture(parent));
            root = "skills";
            agent = aisdk.AIAgent(MockClient(), SkillDirectories=root, DisplayMode="off");
            testCase.applyFixture(matlab.unittest.fixtures.CurrentFolderFixture( ...
                testCase.createTemporaryFolder()));

            agent.loadSkill("my-skill", "references/guide.md");

            results = testCase.getToolResults(agent);
            testCase.verifyEqual(results.Result, "guide content");
        end

        function loadSkill_withResourceAddedAfterConstruction_loadsResourceContent(testCase)
            % root/skill-folder/
            %   SKILL.md                    name: my-skill
            %   references/
            %     guide.md
            %     added.md                  created after agent construction
            root = testCase.createTemporaryFolder();
            testCase.writeSkillWithGuide(root, "skill-folder", "my-skill", "guide content");
            agent = aisdk.AIAgent(MockClient(), SkillDirectories=root, DisplayMode="off");
            testCase.writeExactText(fullfile(root, "skill-folder", "references", "added.md"), "new guide");

            agent.loadSkill("my-skill", "references/added.md");

            results = testCase.getToolResults(agent);
            testCase.verifyEqual(results.Result, "new guide");
        end

        function loadSkill_withResourcePath_toolCallIDHasNoPathSeparators(testCase)
            % Bedrock's toolUseId pattern allows only a-zA-Z0-9_.:- so the
            % generated ID must not carry separators from the resource path.
            reg = testCase.createRegistryWithResource();
            agent = aisdk.AIAgent(MockClient(), DisplayMode="off");
            agent.SkillRegistry = reg;
            agent.loadSkill("valid-skill", "references/guide.md");
            msgs = agent.Messages;
            callMsgs = msgs(arrayfun(@(m) isa(m, 'aisdk.LLMToolCallMessage'), msgs));
            testCase.verifyMatches(callMsgs(1).ToolCallID, "^[a-zA-Z0-9_.:-]+$");
        end

        function loadSkill_afterStale_rescansAndFindsNewSkill(testCase)
            % run rescans a stale registry, so loadSkill must too — otherwise
            % a skill added after construction errors here but resolves in run.
            callCount = containers.Map('KeyType', 'char', 'ValueType', 'double');
            callCount('n') = 0;
            discoverFcn = @(~) testCase.discoverMoreOnRescan(callCount);

            contents = dictionary( ...
                ["/path/skill-a/SKILL.md", "/path/skill-b/SKILL.md"], ...
                [sprintf("---\nname: skill-a\ndescription: Skill A\n---\nBody A"), ...
                 sprintf("---\nname: skill-b\ndescription: Skill B\n---\nBody B")]);
            fileReadFcn = @(p) contents(string(p));

            snapshotCounter = containers.Map('KeyType', 'char', 'ValueType', 'double');
            snapshotCounter('n') = 0;
            snapshotFcn = @(~) testCase.advancingSnapshot(snapshotCounter);

            reg = aisdk.internal.SkillRegistry(pwd, ...
                DiscoverSkillsFcn=discoverFcn, FileReadFcn=fileReadFcn, SnapshotFcn=snapshotFcn);

            agent = aisdk.AIAgent(MockClient(), DisplayMode="off");
            agent.SkillRegistry = reg;
            agent.loadSkill("skill-b");

            toolResults = testCase.getToolResults(agent);
            testCase.verifyLength(toolResults, 1);
            testCase.verifySubstring(toolResults(1).Result, "Body B");
        end

        function loadSkill_emptyRegistry_throwsSkillNotFound(testCase)
            emptyDiscoverFcn = @(~) deal(string.empty(1,0), zeros(1, 0));
            tmpDir = testCase.createTemporaryFolder();
            reg = aisdk.internal.SkillRegistry(tmpDir, ...
                DiscoverSkillsFcn=emptyDiscoverFcn);
            agent = aisdk.AIAgent(MockClient(), DisplayMode="off");
            agent.SkillRegistry = reg;
            testCase.verifyError( ...
                @() agent.loadSkill("anything"), ...
                "aisdk:skills:SkillNotFound");
        end

        %% run -- auto-add on Tools override

        function run_withToolsOverride_stillHasLoadSkillTool(testCase)
            reg = testCase.createStubRegistry();
            client = MockClient();
            client.GenerateOutputs = {testCase.textResponse("Done")};
            agent = aisdk.AIAgent(client, DisplayMode="off");
            agent.SkillRegistry = reg;

            userTool = aisdk.LLMTool(@(x) x, Name="myTool", ...
                Description="test", ...
                InputArguments=aisdk.LLMToolArgument("x", DataType="string"), ...
                OutputArguments=aisdk.LLMToolArgument("out", DataType="string"));
            run(agent, "do something", Tools=userTool);

            toolsUsed = client.getGenerateTools(1);
            toolNames = [toolsUsed.Name];
            testCase.verifyTrue(ismember("loadSkill", toolNames));
            testCase.verifyTrue(ismember("myTool", toolNames));
        end

        function run_withEmptyToolsOverride_stillHasLoadSkillTool(testCase)
            reg = testCase.createStubRegistry();
            client = MockClient();
            client.GenerateOutputs = {testCase.textResponse("Done")};
            agent = aisdk.AIAgent(client, DisplayMode="off");
            agent.SkillRegistry = reg;
            run(agent, "do something", Tools=aisdk.tool.LLMTool.empty(1,0));

            toolsUsed = client.getGenerateTools(1);
            toolNames = [toolsUsed.Name];
            testCase.verifyTrue(ismember("loadSkill", toolNames));
        end

        %% Construction edge cases

        function constructWithSkillRegistryAndUserTools_preservesBoth(testCase)
            reg = testCase.createStubRegistry();
            userTool = aisdk.LLMTool(@(x) x, Name="myTool", ...
                Description="A user tool", ...
                InputArguments=aisdk.LLMToolArgument("x", DataType="string"), ...
                OutputArguments=aisdk.LLMToolArgument("out", DataType="string"));
            agent = aisdk.AIAgent(MockClient(), Tools=userTool);
            agent.SkillRegistry = reg;
            testCase.verifyEqual(agent.Tools.select("loadSkill").Name, "loadSkill");
            testCase.verifyEqual(agent.Tools.select("myTool").Name, "myTool");
        end

        function setTools_agentToolsPlusOne_keepsOneLoadSkillTool(testCase)
            % agent.Tools includes the agent's own loadSkill tool, so adding a
            % tool by assigning [agent.Tools, newTool] hands it back. The agent
            % keeps only the loadSkill tool it manages itself.
            agent = aisdk.AIAgent(MockClient());
            agent.SkillRegistry = testCase.createStubRegistry();
            agent.Tools = [agent.Tools, testCase.createUserTool()];
            testCase.verifyEqual([agent.Tools.Name], ["myTool", "loadSkill"]);
        end

        function construct_withToolsOfAgentWithSkills_dropsLoadSkillTool(testCase)
            % Skills come from the agent's own configuration, not from a
            % loadSkill tool taken from another agent.
            other = aisdk.AIAgent(MockClient(), Tools=testCase.createUserTool());
            other.SkillRegistry = testCase.createStubRegistry();
            agent = aisdk.AIAgent(MockClient(), Tools=other.Tools);
            testCase.verifyEqual([agent.Tools.Name], "myTool");
        end

        function run_withAgentToolsOverride_includesOneLoadSkillTool(testCase)
            client = MockClient();
            client.GenerateOutputs = {testCase.textResponse("Done")};
            agent = aisdk.AIAgent(client, Tools=testCase.createUserTool(), DisplayMode="off");
            agent.SkillRegistry = testCase.createStubRegistry();
            run(agent, "do something", Tools=agent.Tools);

            toolsUsed = client.getGenerateTools(1);
            testCase.verifyEqual([toolsUsed.Name], ["myTool", "loadSkill"]);
        end

        function setSkillDirectoriesToEmpty_removesLoadSkillTool(testCase)
            tmpDir = testCase.createTemporaryFolder();
            skillDir = fullfile(tmpDir, "my-skill");
            mkdir(skillDir);
            writelines(["---"; "name: my-skill"; "description: desc"; "---"; "Body"], ...
                fullfile(skillDir, "SKILL.md"));

            agent = aisdk.AIAgent(MockClient(), SkillDirectories=tmpDir);
            agent.SkillDirectories = string.empty(1, 0);
            testCase.verifyError( ...
                @() agent.Tools.select("loadSkill"), ...
                "aisdk:invalidFunctionCall");
        end

        %% System prompt edge cases

        function systemPrompt_noSystemPromptNVP_stillIncludesCatalog(testCase)
            reg = testCase.createStubRegistry();
            client = MockClient();
            client.GenerateOutputs = {testCase.textResponse("Hello")};
            agent = aisdk.AIAgent(client, DisplayMode="off");
            agent.SkillRegistry = reg;
            run(agent, "hi");
            msgs = client.GenerateInputs{1};
            systemContent = msgs(1).Text;
            testCase.verifySubstring(systemContent, "valid-skill");
        end

        %% run -- no rescan when not stale

        function run_notStale_doesNotRescan(testCase)
            callCount = containers.Map('KeyType', 'char', 'ValueType', 'double');
            callCount('n') = 0;
            discoverFcn = @(~) testCase.trackingDiscoverFcn(callCount);
            fileReadFcn = @(~) sprintf("---\nname: skill\ndescription: d\n---\nBody");
            snapshotFcn = @(~) table();

            reg = aisdk.internal.SkillRegistry(pwd, ...
                DiscoverSkillsFcn=discoverFcn, FileReadFcn=fileReadFcn, SnapshotFcn=snapshotFcn);

            client = MockClient();
            client.GenerateOutputs = {
                testCase.textResponse("First")
                testCase.textResponse("Second")
            };
            agent = aisdk.AIAgent(client, DisplayMode="off");
            agent.SkillRegistry = reg;
            run(agent, "first");
            agent.Messages = aisdk.message.LLMMessage.empty(1, 0);
            run(agent, "second");
            testCase.verifyEqual(callCount('n'), 1);
        end

        %% run -- rescan

        function run_afterStale_rescansAndUpdatesCatalog(testCase)
            callCount = containers.Map('KeyType', 'char', 'ValueType', 'double');
            callCount('n') = 0;
            discoverFcn = @(~) testCase.discoverMoreOnRescan(callCount);

            contents = dictionary( ...
                ["/path/skill-a/SKILL.md", "/path/skill-b/SKILL.md"], ...
                [sprintf("---\nname: skill-a\ndescription: Skill A\n---\nBody A"), ...
                 sprintf("---\nname: skill-b\ndescription: Skill B\n---\nBody B")]);
            fileReadFcn = @(p) contents(string(p));

            snapshotCounter = containers.Map('KeyType', 'char', 'ValueType', 'double');
            snapshotCounter('n') = 0;
            snapshotFcn = @(~) testCase.advancingSnapshot(snapshotCounter);

            reg = aisdk.internal.SkillRegistry(pwd, ...
                DiscoverSkillsFcn=discoverFcn, FileReadFcn=fileReadFcn, SnapshotFcn=snapshotFcn);

            client = MockClient();
            client.GenerateOutputs = {
                testCase.textResponse("First")
                testCase.textResponse("Second")
            };
            agent = aisdk.AIAgent(client, DisplayMode="off");
            agent.SkillRegistry = reg;
            run(agent, "first");

            agent.Messages = aisdk.message.LLMMessage.empty(1, 0);
            run(agent, "second");
            msgs = client.GenerateInputs{2};
            systemContent = msgs(1).Text;
            testCase.verifySubstring(systemContent, "skill-b");
        end

        function run_withToolsNVPAfterRescan_preservesUserTools(testCase)
            contents = dictionary( ...
                "/path/my-skill/SKILL.md", ...
                sprintf("---\nname: my-skill\ndescription: A skill\n---\nBody"));
            fileReadFcn = @(p) contents(string(p));

            snapshotCounter = containers.Map('KeyType', 'char', 'ValueType', 'double');
            snapshotCounter('n') = 0;
            snapshotFcn = @(~) testCase.advancingSnapshot(snapshotCounter);

            reg = aisdk.internal.SkillRegistry(pwd, ...
                DiscoverSkillsFcn=@(~) deal("/path/my-skill/SKILL.md", 0), ...
                FileReadFcn=fileReadFcn, SnapshotFcn=snapshotFcn);

            client = MockClient();
            client.GenerateOutputs = {
                testCase.textResponse("First")
                testCase.textResponse("Second")
            };
            agent = aisdk.AIAgent(client, DisplayMode="off");
            agent.SkillRegistry = reg;

            userTool = aisdk.LLMTool(@(x) x, Name="myTool", ...
                Description="test", ...
                InputArguments=aisdk.LLMToolArgument("x", DataType="string"), ...
                OutputArguments=aisdk.LLMToolArgument("out", DataType="string"));
            run(agent, "first", Tools=userTool);
            run(agent, "second", Tools=userTool);

            toolsUsed = client.getGenerateTools(2);
            toolNames = [toolsUsed.Name];
            testCase.verifyTrue(ismember("myTool", toolNames));
            testCase.verifyTrue(ismember("loadSkill", toolNames));
        end
    end

    methods (Access = private, Static)
        function assignSkillDirectories(agent, paths)
            agent.SkillDirectories = paths;
        end

        function tool = createUserTool()
            tool = aisdk.LLMTool(@(x) x, Name="myTool", ...
                Description="A user tool", ...
                InputArguments=aisdk.LLMToolArgument("x", DataType="string"), ...
                OutputArguments=aisdk.LLMToolArgument("out", DataType="string"));
        end

        function row = textResponse(text)
            row = {text, ...
                aisdk.LLMTextMessage(text, Role="assistant"), ...
                struct('Tokens', struct('NumInputTokens', 0, 'NumOutputTokens', 0, ...
                'NumTotalTokens', 0, 'NumCachedInputTokens', 0))};
        end

        function row = toolCallResponse(name, args, callID)
            row = {"", ...
                aisdk.LLMToolCallMessage(name, args, ToolCallID=callID), ...
                struct('Tokens', struct('NumInputTokens', 0, 'NumOutputTokens', 0, ...
                'NumTotalTokens', 0, 'NumCachedInputTokens', 0))};
        end
    end

    methods (Access = private)

        function writeSkillWithGuide(testCase, root, folder, name, content)
            skillDir = fullfile(root, folder);
            mkdir(fullfile(skillDir, "references"));
            writelines(["---"; "name: " + name; "description: desc"; "---"; "Skill body"], ...
                fullfile(skillDir, "SKILL.md"));
            testCase.writeExactText(fullfile(skillDir, "references", "guide.md"), content);
        end

        function writeExactText(~, filename, content)
            file = fopen(filename, 'w');
            cleanup = onCleanup(@() fclose(file));
            fprintf(file, '%s', content);
        end

        function reg = createStubRegistry(testCase) %#ok<MANU>
            paths = ["/path/valid-skill/SKILL.md", "/path/another-skill/SKILL.md"];
            bodyA = sprintf("---\nname: valid-skill\ndescription: A valid skill for testing\n---\nThis is the body of the valid skill.\n\nUse this skill to do valid things.");
            bodyB = sprintf("---\nname: another-skill\ndescription: Another skill without references\n---\nBody of another skill.");
            contents = dictionary(paths, [string(bodyA), string(bodyB)]);
            discoverFcn = @(~) deal(paths, zeros(size(paths)));
            fileReadFcn = @(p) contents(string(p));
            reg = aisdk.internal.SkillRegistry(pwd, ...
                DiscoverSkillsFcn=discoverFcn, FileReadFcn=fileReadFcn, SnapshotFcn=@(~) table());
        end

        function reg = createRegistryWithResource(testCase)
            tmpDir = testCase.createTemporaryFolder();
            skillDir = fullfile(tmpDir, "valid-skill");
            mkdir(skillDir);
            refsDir = fullfile(skillDir, "references");
            mkdir(refsDir);
            writelines(["---"; "name: valid-skill"; "description: A valid skill"; "---"; "Body"], ...
                fullfile(skillDir, "SKILL.md"));
            writelines("This is reference content for the valid skill.", ...
                fullfile(refsDir, "guide.md"));
            reg = aisdk.internal.SkillRegistry(tmpDir);
        end

        function results = getToolResults(~, agent)
            msgs = agent.Messages;
            results = msgs([msgs.Role] == "tool");
        end

        function [skillPaths, skillDepths] = discoverMoreOnRescan(~, counter)
            counter('n') = counter('n') + 1;
            if counter('n') <= 1
                skillPaths = "/path/skill-a/SKILL.md";
            else
                skillPaths = ["/path/skill-a/SKILL.md", "/path/skill-b/SKILL.md"];
            end
            skillDepths = zeros(size(skillPaths));
        end

        function val = advancingSnapshot(~, counter)
            counter('n') = counter('n') + 1;
            val = table(counter('n'), VariableNames="Modified");
        end

        function [skillPaths, skillDepths] = trackingDiscoverFcn(~, counter)
            counter('n') = counter('n') + 1;
            skillPaths = "/path/skill/SKILL.md";
            skillDepths = 0;
        end
    end
end

function snapshot = failToReadSnapshot() %#ok<STOUT>
    error("test:scanFailure", "Unexpected scan failure");
end
