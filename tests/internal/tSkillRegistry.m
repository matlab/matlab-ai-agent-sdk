classdef tSkillRegistry < matlab.unittest.TestCase
% Tests for aisdk.internal.SkillRegistry.

%   Copyright 2026 The MathWorks, Inc.

    properties (TestParameter)
        ChangedMetadata = struct( ...
            'nonMaximumTimestamp', struct('Paths', ["a"; "b"], 'Rows', [0 1 15; 0 1 20]), ...
            'sizeOnly', struct('Paths', ["a"; "b"], 'Rows', [0 2 10; 0 1 20]), ...
            'addedEntry', struct('Paths', ["a"; "b"; "c"], 'Rows', [0 1 10; 0 1 20; 0 1 5]), ...
            'deletedEntry', struct('Paths', "b", 'Rows', [0 1 20]), ...
            'changedEntryType', struct('Paths', ["a"; "b"], 'Rows', [1 1 10; 0 1 20]))
        SkillFolderDepth = struct("categorySkill", 2, "boundarySkill", 6)
        ValidFrontmatter = struct( ...
            'nameAtLimit', struct('Name', string(repmat('a', 1, 64)), 'Description', "desc"), ...
            'descriptionAtLimit', struct('Name', "valid-skill", 'Description', string(repmat('d', 1, 1024))))
        InvalidFrontmatter = struct( ...
            'nameTooLong', struct('Name', string(repmat('a', 1, 65)), 'Description', "desc"), ...
            'uppercaseName', struct('Name', "Invalid", 'Description', "desc"), ...
            'leadingHyphen', struct('Name', "-invalid", 'Description', "desc"), ...
            'trailingHyphen', struct('Name', "invalid-", 'Description', "desc"), ...
            'consecutiveHyphens', struct('Name', "invalid--name", 'Description', "desc"), ...
            'descriptionTooLong', struct('Name', "valid-skill", 'Description', string(repmat('d', 1, 1025))), ...
            'unsupportedQuotedEscape', struct('Name', "valid-skill", 'Description', """Use \q"""))
    end

    methods (Test, TestTags = {'Unit'})

        %% Scanning / pre-loading

        function scan_singleSkillPath_populatesSkillsWithNameAndBody(testCase)
            reg = testCase.createRegistry();
            testCase.verifyEqual([reg.Skills.Name], "valid-skill");
            testCase.verifyEqual(reg.Skills(1).Body, "Body of valid-skill.");
        end

        function scan_multiplePaths_aggregatesAllSkills(testCase)
            paths = ["/path1/skill-a/SKILL.md", "/path2/skill-b/SKILL.md"];
            contents = dictionary(paths, ...
                [sprintf("---\nname: skill-a\ndescription: Skill A\n---\nBody A"), ...
                 sprintf("---\nname: skill-b\ndescription: Skill B\n---\nBody B")]);
            discoverFcn = @(~) deal(paths, zeros(size(paths)));
            fileReadFcn = @(p) contents(string(p));
            reg = testCase.createRegistryWith(discoverFcn, fileReadFcn);
            testCase.verifyEqual(sort([reg.Skills.Name]), sort(["skill-a", "skill-b"]));
        end

        function scan_withSharedDepthLimit_preloadsOnlyResourcesWithinSixLevels(testCase, SkillFolderDepth)
            % Each case places SKILL.md at depth 2 or 6:
            % root/                               depth 0
            %   one/two/                          depth 2 (categorySkill)
            %     three/four/five/six/            depth 6 (boundarySkill)
            %       included.md
            %       seven/                        depth 7
            %         excluded.md
            root = testCase.createTemporaryFolder();
            folders = {"one", "two", "three", "four", "five", "six"};
            skillDir = fullfile(root, folders{1:SkillFolderDepth});
            boundary = fullfile(root, folders{:});
            mkdir(fullfile(boundary, "seven"));
            writelines(["---"; "name: my-skill"; "description: desc"; "---"; "Body"], ...
                fullfile(skillDir, "SKILL.md"));
            writelines("included", fullfile(boundary, "included.md"));
            writelines("excluded", fullfile(boundary, "seven", "excluded.md"));
            relativeFolders = string(folders(SkillFolderDepth + 1:end));
            expected = join([relativeFolders, "included.md"], "/");

            registry = aisdk.internal.SkillRegistry(root);

            testCase.verifyEqual(keys(registry.Skills.Resources), expected);
        end

        function scan_withDiscoveredDepth_usesItWithoutMatchingRootPath(testCase)
            % skillDir/                         discovered at depth 6
            %   SKILL.md                        name: my-skill
            %   included.md                     sibling resource
            %   child/excluded.md               outside the shared depth budget
            % The discovery callback returns a path outside the configured root.
            skillDir = string(testCase.createTemporaryFolder());
            scanRoot = string(testCase.createTemporaryFolder());
            mkdir(fullfile(skillDir, "child"));
            skillPath = fullfile(skillDir, "SKILL.md");
            writelines(["---"; "name: my-skill"; "description: desc"; "---"; "Body"], skillPath);
            writelines("included", fullfile(skillDir, "included.md"));
            writelines("excluded", fullfile(skillDir, "child", "excluded.md"));

            registry = aisdk.internal.SkillRegistry(scanRoot, ...
                DiscoverSkillsFcn=@(~) deal(skillPath, 6));

            testCase.verifyEqual(keys(registry.Skills.Resources), "included.md");
        end

        function scan_withSkillsAtDepthBoundary_discoversOnlySkillsWithinSixLevels(testCase)
            % root/                   depth 0
            %   a/b/c/d/e/six/        depth 6
            %     SKILL.md            name: included
            %     seven/              depth 7
            %       SKILL.md          name: excluded
            root = testCase.createTemporaryFolder();
            boundary = fullfile(root, "a", "b", "c", "d", "e", "six");
            mkdir(fullfile(boundary, "seven"));
            writelines(["---"; "name: included"; "description: desc"; "---"; "Body"], ...
                fullfile(boundary, "SKILL.md"));
            writelines(["---"; "name: excluded"; "description: desc"; "---"; "Body"], ...
                fullfile(boundary, "seven", "SKILL.md"));

            registry = aisdk.internal.SkillRegistry(root);

            testCase.verifyEqual([registry.Skills.Name], "included");
        end

        function scan_withNestedHiddenEntries_excludesHiddenResources(testCase)
            % root/my-skill/
            %   SKILL.md
            %   references/
            %     .hidden/guide.md    excluded
            %     visible/
            %       .secret           excluded
            %       guide.md          included
            root = testCase.createTemporaryFolder();
            skillFolder = fullfile(root, "my-skill");
            references = fullfile(skillFolder, "references");
            mkdir(fullfile(references, ".hidden"));
            mkdir(fullfile(references, "visible"));
            writelines(["---"; "name: my-skill"; "description: desc"; "---"; "Body"], ...
                fullfile(skillFolder, "SKILL.md"));
            writelines("hidden folder", fullfile(references, ".hidden", "guide.md"));
            writelines("hidden file", fullfile(references, "visible", ".secret"));
            writelines("visible", fullfile(references, "visible", "guide.md"));

            registry = aisdk.internal.SkillRegistry(root);

            testCase.verifyEqual(keys(registry.Skills.Resources), ...
                "references/visible/guide.md");
        end

        function scan_skillWithDotfile_excludesDotfileFromResources(testCase)
            % root/my-skill/
            %   SKILL.md
            %   .env                  excluded
            %   readme.txt            included
            tmpDir = testCase.createTemporaryFolder();
            skillDir = fullfile(tmpDir, "my-skill");
            mkdir(skillDir);

            writelines(["---"; "name: my-skill"; "description: desc"; "---"; "Body"], fullfile(skillDir, "SKILL.md"));
            writelines("SECRET=abc123", fullfile(skillDir, ".env"));
            writelines("readme content", fullfile(skillDir, "readme.txt"));

            reg = aisdk.internal.SkillRegistry(tmpDir);
            skill = reg.Skills(1);
            testCase.verifyTrue(isKey(skill.Resources, "readme.txt"));
            testCase.verifyFalse(isKey(skill.Resources, ".env"));
        end

        function loadSkillImpl_dotfileInSubfolder_throwsResourceNotFound(testCase)
            % root/my-skill/
            %   SKILL.md
            %   references/.secret    excluded
            tmpDir = testCase.createTemporaryFolder();
            skillDir = fullfile(tmpDir, "my-skill");
            refsDir = fullfile(skillDir, "references");
            mkdir(refsDir);

            writelines(["---"; "name: my-skill"; "description: desc"; "---"; "Body"], fullfile(skillDir, "SKILL.md"));
            writelines("secret content", fullfile(refsDir, ".secret"));

            reg = aisdk.internal.SkillRegistry(tmpDir);
            testCase.verifyError(@() reg.loadSkillImpl("my-skill", "references/.secret"), ...
                "aisdk:skills:ResourceNotFound");
        end

        function scan_nestedCategoryStructure_discoversSkillsAtDepthTwo(testCase)
            % root/matlab-core/
            %   skill-a/SKILL.md
            %   skill-b/SKILL.md
            tmpDir = testCase.createTemporaryFolder();
            categoryDir = fullfile(tmpDir, "matlab-core");
            mkdir(fullfile(categoryDir, "skill-a"));
            mkdir(fullfile(categoryDir, "skill-b"));
            writelines(["---"; "name: skill-a"; "description: A"; "---"; "Body A"], ...
                fullfile(categoryDir, "skill-a", "SKILL.md"));
            writelines(["---"; "name: skill-b"; "description: B"; "---"; "Body B"], ...
                fullfile(categoryDir, "skill-b", "SKILL.md"));

            reg = aisdk.internal.SkillRegistry(tmpDir);
            testCase.verifyEqual(sort([reg.Skills.Name]), sort(["skill-a", "skill-b"]));
        end

        function scan_mixedFlatAndNested_discoversAll(testCase)
            % root/
            %   flat-skill/SKILL.md
            %   category/nested-skill/SKILL.md
            tmpDir = testCase.createTemporaryFolder();
            mkdir(fullfile(tmpDir, "flat-skill"));
            writelines(["---"; "name: flat-skill"; "description: flat"; "---"; "Body"], ...
                fullfile(tmpDir, "flat-skill", "SKILL.md"));
            categoryDir = fullfile(tmpDir, "category");
            mkdir(fullfile(categoryDir, "nested-skill"));
            writelines(["---"; "name: nested-skill"; "description: nested"; "---"; "Body"], ...
                fullfile(categoryDir, "nested-skill", "SKILL.md"));

            reg = aisdk.internal.SkillRegistry(tmpDir);
            testCase.verifyEqual(sort([reg.Skills.Name]), sort(["flat-skill", "nested-skill"]));
        end

        function scan_nestedWithDotfolder_skipsDotfolder(testCase)
            % root/
            %   .git/hooks/SKILL.md            excluded
            %   category/real-skill/SKILL.md   discovered
            tmpDir = testCase.createTemporaryFolder();
            dotDir = fullfile(tmpDir, ".git", "hooks");
            mkdir(dotDir);
            writelines(["---"; "name: hooks"; "description: bad"; "---"; "Body"], ...
                fullfile(dotDir, "SKILL.md"));
            categoryDir = fullfile(tmpDir, "category");
            mkdir(fullfile(categoryDir, "real-skill"));
            writelines(["---"; "name: real-skill"; "description: good"; "---"; "Body"], ...
                fullfile(categoryDir, "real-skill", "SKILL.md"));

            reg = aisdk.internal.SkillRegistry(tmpDir);
            testCase.verifyEqual([reg.Skills.Name], "real-skill");
        end

        function scan_skillWithNoSiblingFiles_hasEmptyResources(testCase)
            discoverFcn = @(~) deal("/path/lonely/SKILL.md", 0);
            fileReadFcn = @(~) sprintf("---\nname: lonely\ndescription: alone\n---\nBody");
            reg = testCase.createRegistryWith(discoverFcn, fileReadFcn);
            testCase.verifyEqual(reg.Skills(1).Resources, dictionary);
        end

        function scan_windowsLineEndings_parsesBodyCorrectly(testCase)
            discoverFcn = @(~) deal("/path/crlf-skill/SKILL.md", 0);
            fileReadFcn = @(~) sprintf("---\r\nname: crlf-skill\r\ndescription: CRLF\r\n---\r\nBody with CRLF");
            reg = testCase.createRegistryWith(discoverFcn, fileReadFcn);
            testCase.verifyEqual(reg.Skills(1).Body, "Body with CRLF");
        end

        function scan_bomPrefixedContent_parsesCorrectly(testCase)
            bom = char(65279);
            discoverFcn = @(~) deal("/path/bom-skill/SKILL.md", 0);
            fileReadFcn = @(~) bom + sprintf("---\nname: bom-skill\ndescription: BOM test\n---\nBody after BOM");
            reg = testCase.createRegistryWith(discoverFcn, fileReadFcn);
            testCase.verifyEqual(reg.Skills(1).Name, "bom-skill");
            testCase.verifyEqual(reg.Skills(1).Body, "Body after BOM");
        end

        %% Construction errors

        function construct_pathDoesNotExist_throwsDirectoryNotFound(testCase)
            testCase.verifyError( ...
                @() aisdk.internal.SkillRegistry("/nonexistent/path"), ...
                "aisdk:skills:DirectoryNotFound");
        end

        function construct_missingNameField_throwsInvalidFrontmatter(testCase)
            discoverFcn = @(~) deal("/path/bad/SKILL.md", 0);
            fileReadFcn = @(~) sprintf("---\ndescription: no name\n---\nBody");
            testCase.verifyError( ...
                @() testCase.createRegistryWith(discoverFcn, fileReadFcn), ...
                "aisdk:skills:InvalidFrontmatter");
        end

        function construct_missingDescriptionField_throwsInvalidFrontmatter(testCase)
            discoverFcn = @(~) deal("/path/bad/SKILL.md", 0);
            fileReadFcn = @(~) sprintf("---\nname: x\n---\nBody");
            testCase.verifyError( ...
                @() testCase.createRegistryWith(discoverFcn, fileReadFcn), ...
                "aisdk:skills:InvalidFrontmatter");
        end

        function construct_validNameAndDescriptionLimits_registersSkill(testCase, ValidFrontmatter)
            input = ValidFrontmatter;
            skillPath = "/path/" + input.Name + "/SKILL.md";
            content = "---" + newline + "name: " + input.Name + newline + ...
                "description: " + input.Description + newline + "---" + newline + "Body";

            reg = testCase.createRegistryWith(@(~) deal(skillPath, 0), @(~) content);

            testCase.verifyEqual([reg.Skills.Name, reg.Skills.Description], ...
                [input.Name, input.Description]);
        end

        function construct_invalidNameOrDescription_throwsInvalidFrontmatter(testCase, InvalidFrontmatter)
            input = InvalidFrontmatter;
            skillPath = "/path/" + input.Name + "/SKILL.md";
            content = "---" + newline + "name: " + input.Name + newline + ...
                "description: " + input.Description + newline + "---" + newline + "Body";

            testCase.verifyError( ...
                @() testCase.createRegistryWith(@(~) deal(skillPath, 0), @(~) content), ...
                "aisdk:skills:InvalidFrontmatter");
        end

        function construct_unclosedFrontmatter_throwsInvalidFrontmatter(testCase)
            discoverFcn = @(~) deal("/path/bad/SKILL.md", 0);
            fileReadFcn = @(~) sprintf("---\nname: x\ndescription: y\n");
            testCase.verifyError( ...
                @() testCase.createRegistryWith(discoverFcn, fileReadFcn), ...
                "aisdk:skills:InvalidFrontmatter");
        end

        function construct_noFrontmatter_throwsInvalidFrontmatter(testCase)
            discoverFcn = @(~) deal("/path/bad/SKILL.md", 0);
            fileReadFcn = @(~) "No frontmatter here";
            testCase.verifyError( ...
                @() testCase.createRegistryWith(discoverFcn, fileReadFcn), ...
                "aisdk:skills:InvalidFrontmatter");
        end

        function construct_duplicateSkillNames_throwsDuplicateSkillName(testCase)
            discoverFcn = @(~) deal(["/path/first-folder/SKILL.md", "/path2/second-folder/SKILL.md"], [0 0]);
            fileReadFcn = @(~) sprintf("---\nname: same-name\ndescription: desc\n---\nBody");
            testCase.verifyError( ...
                @() testCase.createRegistryWith(discoverFcn, fileReadFcn), ...
                "aisdk:skills:DuplicateSkillName");
        end

        function scan_nameMismatchesFolderName_usesFrontmatterName(testCase)
            discoverFcn = @(~) deal("/path/wrong-folder/SKILL.md", 0);
            fileReadFcn = @(~) sprintf("---\nname: right-name\ndescription: desc\n---\nBody");
            reg = testCase.createRegistryWith(discoverFcn, fileReadFcn);
            testCase.verifyEqual(reg.Skills.Name, "right-name");
            testCase.verifyEqual(reg.loadSkillImpl("right-name"), "Body");
        end

        function defaultDiscover_skillMdInRoot_errors(testCase)
            % root/                 configured scan root
            %   SKILL.md            invalid placement
            tmpDir = testCase.createTemporaryFolder();
            writelines(["---"; "name: root-skill"; "description: bad"; "---"; "Body"], ...
                fullfile(tmpDir, "SKILL.md"));
            testCase.verifyError( ...
                @() aisdk.internal.SkillRegistry(tmpDir), ...
                "aisdk:skills:SkillInRootDirectory");
        end

        function defaultDiscover_mixedDepthsUnderSameParent_findsBoth(testCase)
            % root/foo/
            %   SKILL.md            name: foo
            %   bar/SKILL.md        name: bar (independent nested skill)
            tmpDir = testCase.createTemporaryFolder();
            mkdir(fullfile(tmpDir, "foo"));
            mkdir(fullfile(tmpDir, "foo", "bar"));
            writelines(["---"; "name: foo"; "description: depth one"; "---"; "Body"], ...
                fullfile(tmpDir, "foo", "SKILL.md"));
            writelines(["---"; "name: bar"; "description: depth two"; "---"; "Body"], ...
                fullfile(tmpDir, "foo", "bar", "SKILL.md"));
            reg = aisdk.internal.SkillRegistry(tmpDir);
            testCase.verifyEqual(sort([reg.Skills.Name]), ["bar", "foo"]);
        end

        function scan_withLowercaseDeclaration_followsFilesystemLookup(testCase)
            % root/child/skill.md        name: child
            % It declares a skill only if the filesystem resolves it as SKILL.md.
            root = testCase.createTemporaryFolder();
            child = fullfile(root, "child");
            mkdir(child);
            writelines(["---"; "name: child"; "description: desc"; "---"; "Child"], ...
                fullfile(child, "skill.md"));
            expectedCount = double(isfile(fullfile(child, "SKILL.md")));

            registry = aisdk.internal.SkillRegistry(root);

            testCase.verifyNumElements(registry.Skills, expectedCount);
        end

        function scan_withLowercaseNestedDeclaration_assignsResourcesUsingFilesystemLookup(testCase)
            % root/parent/
            %   SKILL.md                 name: parent
            %   overview.md              always a parent resource
            %   child/
            %     skill.md               name: child, if recognised as SKILL.md
            %     guide.md               owned by child only if it is a skill
            root = testCase.createTemporaryFolder();
            parent = fullfile(root, "parent");
            child = fullfile(parent, "child");
            mkdir(child);
            writelines(["---"; "name: parent"; "description: desc"; "---"; "Parent"], ...
                fullfile(parent, "SKILL.md"));
            writelines(["---"; "name: child"; "description: desc"; "---"; "Child"], ...
                fullfile(child, "skill.md"));
            writelines("Overview", fullfile(parent, "overview.md"));
            writelines("Guide", fullfile(child, "guide.md"));
            childIsSkill = isfile(fullfile(child, "SKILL.md"));
            resourcePaths = ["overview.md", "child/skill.md", "child/guide.md"];
            expected = resourcePaths([true, ~childIsSkill, ~childIsSkill]);

            registry = aisdk.internal.SkillRegistry(root);

            parentSkill = registry.Skills([registry.Skills.Name] == "parent");
            actual = keys(parentSkill.Resources);
            % Resource membership matters, regardless of key-array orientation.
            testCase.verifyEqual(sort(actual(:)), sort(expected(:)));
        end

        function scan_withNestedSkill_excludesItsSubtreeFromParentResources(testCase)
            % root/matlab/
            %   SKILL.md                    name: matlab
            %   overview.md                 parent resource
            %   signal/
            %     SKILL.md                  name: signal
            %     guide.md                  child resource
            %     references/details.md     child resource
            root = testCase.createTemporaryFolder();
            parent = fullfile(root, "matlab");
            child = fullfile(parent, "signal");
            mkdir(fullfile(child, "references"));
            writelines(["---"; "name: matlab"; "description: parent"; "---"; "Parent"], ...
                fullfile(parent, "SKILL.md"));
            writelines(["---"; "name: signal"; "description: child"; "---"; "Child"], ...
                fullfile(child, "SKILL.md"));
            writelines("Overview", fullfile(parent, "overview.md"));
            writelines("Guide", fullfile(child, "guide.md"));
            writelines("Details", fullfile(child, "references", "details.md"));

            registry = aisdk.internal.SkillRegistry(root);

            parentSkill = registry.Skills([registry.Skills.Name] == "matlab");
            testCase.verifyEqual(keys(parentSkill.Resources), "overview.md");
        end

        %% Multiline frontmatter

        function parseFrontmatter_withMultilineQuotedDescription_decodesText(testCase)
            % root/my-skill/SKILL.md contains:
            % description: 'Use MATLAB''s
            %   tools.'
            % Decoded: Use MATLAB's tools.
            root = testCase.createTemporaryFolder();
            folder = fullfile(root, "my-skill");
            mkdir(folder);
            writelines(["---"; "name: my-skill"; "description: 'Use MATLAB''s"; "  tools.'"; "---"; "Body"], ...
                fullfile(folder, "SKILL.md"));

            registry = aisdk.internal.SkillRegistry(root);

            testCase.verifyEqual(registry.Skills.Description, "Use MATLAB's tools.");
        end

        function parseFrontmatter_inlineDescription_remainsSingleLine(testCase)
            discoverFcn = @(~) deal("/path/my-skill/SKILL.md", 0);
            fileReadFcn = @(~) sprintf("---\nname: my-skill\ndescription: A short desc\n---\nBody");
            reg = testCase.createRegistryWith(discoverFcn, fileReadFcn);
            testCase.verifyEqual(reg.Skills(1).Description, "A short desc");
        end

        function parseFrontmatter_nestedKeysAfterDescription_ignoredCleanly(testCase)
            discoverFcn = @(~) deal("/path/my-skill/SKILL.md", 0);
            fileReadFcn = @(~) sprintf(join([ ...
                "---", "name: my-skill", "description: A short description", ...
                "license: https://example.com", "metadata:", "  author: MathWorks", ...
                "  version: ""1.4""", "allowed-tools:", "  - Read", "  - Write", ...
                "---", "Body"], "\n"));
            reg = testCase.createRegistryWith(discoverFcn, fileReadFcn);
            testCase.verifyEqual(reg.Skills(1).Description, "A short description");
        end

        %% Catalog

        function catalogText_containsEachSkillNameAndDescription(testCase)
            reg = testCase.createRegistry();
            testCase.verifySubstring(reg.CatalogText, "valid-skill");
            testCase.verifySubstring(reg.CatalogText, "A valid test skill");
        end

        function catalogText_excludesSkillBody(testCase)
            reg = testCase.createRegistry();
            testCase.verifyThat(reg.CatalogText, ...
                ~matlab.unittest.constraints.ContainsSubstring("Body of valid-skill."));
        end

        function catalogText_literalDescription_rendersAsSingleLine(testCase)
            discoverFcn = @(~) deal("/path/multi-skill/SKILL.md", 0);
            fileReadFcn = @(~) sprintf("---\nname: multi-skill\ndescription: |\n  Line one.\n  Line two.\n\n  Triggers include pricing.\n---\nBody");
            reg = testCase.createRegistryWith(discoverFcn, fileReadFcn);
            testCase.verifyEqual(reg.CatalogText, ...
                "- multi-skill: Line one. Line two.  Triggers include pricing.");
        end

        %% Empty registry

        function scan_noSkillsDiscovered_hasEmptyCatalog(testCase)
            discoverFcn = @(~) deal(string.empty(1, 0), zeros(1, 0));
            fileReadFcn = @(~) "";
            reg = testCase.createRegistryWith(discoverFcn, fileReadFcn);
            testCase.verifyEqual(reg.CatalogText, "");
            testCase.verifyEmpty(reg.Skills);
        end

        function loadSkillImpl_emptyRegistry_throwsSkillNotFound(testCase)
            discoverFcn = @(~) deal(string.empty(1, 0), zeros(1, 0));
            fileReadFcn = @(~) "";
            reg = testCase.createRegistryWith(discoverFcn, fileReadFcn);
            testCase.verifyError( ...
                @() reg.loadSkillImpl("anything"), ...
                "aisdk:skills:SkillNotFound");
        end

        %% loadSkillImpl -- dispatch

        function loadSkillImpl_nameOnly_returnsBody(testCase)
            reg = testCase.createRegistry();
            result = reg.loadSkillImpl("valid-skill");
            testCase.verifyEqual(result, "Body of valid-skill.");
        end

        function loadSkillImpl_withResourcePath_returnsResourceContent(testCase)
            reg = testCase.createRegistryWithResource();
            result = reg.loadSkillImpl("res-skill", "references/guide.md");
            testCase.verifyEqual(result, "guide content");
        end

        function loadSkillImpl_withBackslashResourcePath_returnsResourceContent(testCase)
            reg = testCase.createRegistryWithResource();
            result = reg.loadSkillImpl("res-skill", "references\guide.md");
            testCase.verifyEqual(result, "guide content");
        end

        %% loadSkillImpl -- unhappy path

        function loadSkillImpl_unknownSkillName_throwsSkillNotFound(testCase)
            reg = testCase.createRegistry();
            testCase.verifyError( ...
                @() reg.loadSkillImpl("nonexistent"), ...
                "aisdk:skills:SkillNotFound");
        end

        function loadSkillImpl_unknownResourceKey_throwsResourceNotFound(testCase)
            reg = testCase.createRegistryWithResource();
            testCase.verifyError( ...
                @() reg.loadSkillImpl("res-skill", "bad/path.md"), ...
                "aisdk:skills:ResourceNotFound");
        end

        function buildFrontmatterException_withSourcePath_preservesPathAndReason(testCase)
            registry = testCase.createRegistry();
            skillPath = fullfile("skills", "bad-skill", "SKILL.md");
            reason = "Unclosed quoted frontmatter value.";
            original = MException("aisdk:skills:InvalidFrontmatter", "%s", reason);

            actual = registry.buildFrontmatterException(original, skillPath);

            testCase.verifySubstring(actual.message, skillPath);
            testCase.verifySubstring(actual.message, reason);
            testCase.verifyEqual(actual.identifier, original.identifier);
            testCase.verifyEqual(actual.cause, {original});
        end

        function buildResourceNotFoundMessage_manyResources_omitsResourceList(testCase)
            keys = "a.m" + (1:6);
            values = "content" + (1:6);
            resources = dictionary(keys, values);
            skill = aisdk.internal.Skill("big-skill", "desc", "/path", "body", resources);
            reg = testCase.createRegistry();
            msg = reg.buildResourceNotFoundMessage("nonexistent.m", skill);
            testCase.verifySubstring(msg, "nonexistent.m");
            testCase.verifyThat(msg, ...
                ~matlab.unittest.constraints.ContainsSubstring("a.m1"));
        end

        function buildResourceNotFoundMessage_fewResources_includesResourceList(testCase)
            resources = dictionary("guide.md", "content");
            skill = aisdk.internal.Skill("small-skill", "desc", "/path", "body", resources);
            reg = testCase.createRegistry();
            msg = reg.buildResourceNotFoundMessage("bad.md", skill);
            testCase.verifySubstring(msg, "guide.md");
        end

        function buildSkillNotFoundMessage_manySkills_omitsSkillList(testCase)
            % Matches the resource-list behaviour: past the cap, omit the list
            % rather than show a partial one the model could read as complete.
            reg = testCase.createRegistryWithManySkills(6);
            msg = reg.buildSkillNotFoundMessage("nonexistent");
            testCase.verifySubstring(msg, "nonexistent");
            testCase.verifyThat(msg, ...
                ~matlab.unittest.constraints.ContainsSubstring("skill1"));
        end

        function buildSkillNotFoundMessage_fewSkills_includesSkillList(testCase)
            reg = testCase.createRegistryWithManySkills(5);
            msg = reg.buildSkillNotFoundMessage("nonexistent");
            testCase.verifySubstring(msg, "skill1");
        end

        %% isStale / scan -- coherence

        function isStale_withUnchangedSnapshot_returnsFalse(testCase)
            registry = testCase.createRegistryWithSnapshot();

            testCase.verifyFalse(registry.isStale());
        end

        function isStale_withChangedMetadata_returnsTrue(testCase, ChangedMetadata)
            [registry, state] = testCase.createRegistryWithSnapshot();
            rows = ChangedMetadata.Rows;
            state('value') = table(ChangedMetadata.Paths, logical(rows(:, 1)), rows(:, 2), rows(:, 3), ...
                VariableNames=["Path", "IsDirectory", "Bytes", "Modified"]); %#ok<NASGU> Captured by SnapshotFcn.

            testCase.verifyTrue(registry.isStale());
        end

        function scan_withMetadataChangedDuringRead_remainsStale(testCase)
            % Synthetic skill tree: /path/my-skill/SKILL.md.
            % Reading returns the old content, then changes its reported metadata.
            % The next freshness check must detect that the loaded content may be old.
            state = containers.Map({'snapshot'}, {table(10, VariableNames="Modified")});

            registry = aisdk.internal.SkillRegistry(pwd, ...
                DiscoverSkillsFcn=@(~) deal("/path/my-skill/SKILL.md", 0), ...
                FileReadFcn=@(~) testCase.readSkillAndChangeSnapshot(state), ...
                SnapshotFcn=@(~) state('snapshot'));

            testCase.verifyTrue(registry.isStale());
        end

        function scan_afterSnapshotChange_updatesBaseline(testCase)
            [registry, state] = testCase.createRegistryWithSnapshot();
            snapshot = state('value');
            snapshot.Modified(1) = 15;
            state('value') = snapshot; %#ok<NASGU> Captured by SnapshotFcn.

            registry.scan();

            testCase.verifyFalse(registry.isStale());
        end

        function scan_afterStale_rebuildsSkills(testCase)
            callCount = containers.Map('KeyType', 'char', 'ValueType', 'double');
            callCount('n') = 0;
            discoverFcn = @(~) testCase.discoverMoreOnRescan(callCount);
            readMap = containers.Map({ ...
                '/path/skill-a/SKILL.md', ...
                '/path/skill-b/SKILL.md'}, { ...
                sprintf('---\nname: skill-a\ndescription: A\n---\nBody A'), ...
                sprintf('---\nname: skill-b\ndescription: B\n---\nBody B')});
            fileReadFcn = @(p) readMap(char(p));
            snapshotCounter = containers.Map('KeyType', 'char', 'ValueType', 'double');
            snapshotCounter('n') = 0;
            snapshotFcn = @(~) testCase.advancingSnapshot(snapshotCounter);

            reg = aisdk.internal.SkillRegistry(pwd, ...
                DiscoverSkillsFcn=discoverFcn, FileReadFcn=fileReadFcn, SnapshotFcn=snapshotFcn);
            testCase.verifyEqual(numel(reg.Skills), 1);
            testCase.verifyTrue(reg.isStale());
            reg.scan();
            testCase.verifyEqual(numel(reg.Skills), 2);
        end
    end

    methods (Test, TestTags = {'Integration'})

        function scan_fileURIPath_discoversSkills(testCase)
            tmpDir = testCase.createTemporaryFolder();
            skillDir = fullfile(tmpDir, "uri-skill");
            mkdir(skillDir);
            fid = fopen(fullfile(skillDir, "SKILL.md"), "w");
            fprintf(fid, "---\nname: uri-skill\ndescription: File URI test\n---\nURI body");
            fclose(fid);

            fileURI = "file:///" + strrep(tmpDir, "\", "/");
            reg = aisdk.internal.SkillRegistry(fileURI);
            result = reg.loadSkillImpl("uri-skill");
            testCase.verifyEqual(result, "URI body");
        end

    end

    methods (Access = private)
        function reg = createRegistry(testCase) %#ok<MANU>
            discoverFcn = @(~) deal("/path/valid-skill/SKILL.md", 0);
            fileReadFcn = @(~) sprintf("---\nname: valid-skill\ndescription: A valid test skill\n---\nBody of valid-skill.");
            reg = aisdk.internal.SkillRegistry(pwd, ...
                DiscoverSkillsFcn=discoverFcn, FileReadFcn=fileReadFcn, SnapshotFcn=@(~) table());
        end

        function reg = createRegistryWithManySkills(testCase, count)
            names = "skill" + (1:count);
            paths = "/path/" + names + "/SKILL.md";
            contents = dictionary(paths, ...
                "---" + newline + "name: " + names + newline + ...
                "description: D" + newline + "---" + newline + "Body");
            reg = testCase.createRegistryWith(@(~) deal(paths, zeros(size(paths))), @(p) contents(string(p)));
        end

        function reg = createRegistryWith(testCase, discoverFcn, fileReadFcn) %#ok<INUSL>
            reg = aisdk.internal.SkillRegistry(pwd, ...
                DiscoverSkillsFcn=discoverFcn, FileReadFcn=fileReadFcn, SnapshotFcn=@(~) table());
        end

        function reg = createRegistryWithResource(testCase)
            tmpDir = testCase.createTemporaryFolder();
            skillDir = fullfile(tmpDir, "res-skill");
            mkdir(skillDir);
            refsDir = fullfile(skillDir, "references");
            mkdir(refsDir);
            writelines(["---"; "name: res-skill"; "description: has resources"; "---"; "Body of res-skill."], ...
                fullfile(skillDir, "SKILL.md"));
            file = fopen(fullfile(refsDir, "guide.md"), 'w');
            cleanup = onCleanup(@() fclose(file));
            fprintf(file, '%s', "guide content");
            clear cleanup
            reg = aisdk.internal.SkillRegistry(tmpDir);
        end

        function content = readSkillAndChangeSnapshot(~, state)
            content = "---" + newline + "name: my-skill" + newline + ...
                "description: desc" + newline + "---" + newline + "Old body";
            state('snapshot') = table(20, VariableNames="Modified"); %#ok<NASGU> Shared with SnapshotFcn.
        end

        function [registry, state] = createRegistryWithSnapshot(~)
            baseline = table(["a"; "b"], [false; false], [1; 1], [10; 20], ...
                VariableNames=["Path", "IsDirectory", "Bytes", "Modified"]);
            state = containers.Map({'value'}, {baseline});
            registry = aisdk.internal.SkillRegistry(pwd, ...
                DiscoverSkillsFcn=@(~) deal(strings(1, 0), zeros(1, 0)), SnapshotFcn=@(~) state('value'));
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
    end
end
