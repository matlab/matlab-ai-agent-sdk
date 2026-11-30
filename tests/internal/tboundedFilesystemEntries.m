classdef tboundedFilesystemEntries < matlab.unittest.TestCase
% Tests for bounded filesystem enumeration.

%   Copyright 2026 The MathWorks, Inc.

    methods (Test, TestTags = {'Unit'})
        function boundedFilesystemEntries_withResolvedEntryPaths_returnsTraversalDepth(testCase)
            % root/alias/skill/SKILL.md          traversal depth 2
            % Metadata reports root/resolved/deeper/target/skill/SKILL.md (depth 4).
            % Its spelling must not replace the counted traversal depth.
            root = string(testCase.createTemporaryFolder());
            alias = fullfile(root, "alias");
            skill = fullfile(alias, "skill");
            resolved = fullfile(root, "resolved", "deeper", "target");
            tree = dictionary;
            tree(root) = {struct('name', 'alias', 'folder', char(root), 'isdir', true)};
            tree(alias) = {struct('name', 'skill', 'folder', char(resolved), 'isdir', true)};
            tree(skill) = {struct('name', 'SKILL.md', ...
                'folder', char(fullfile(resolved, "skill")), 'isdir', false)};

            [entries, folderDepths] = aisdk.internal.boundedFilesystemEntries(root, 2, ...
                DirectoryReadFcn=@(folder) tree{string(folder)});

            files = entries(~[entries.isdir]);
            testCase.verifyEqual(string(files.folder), fullfile(resolved, "skill"));
            testCase.verifyEqual(folderDepths(~[entries.isdir]), 2);
        end

        function boundedFilesystemEntries_withDepthLimit_returnsOnlyEntriesWithinLimit(testCase)
            % root/                 depth 0
            %   a/b/c/d/e/f/        depth 6
            %     included.md
            %     g/                depth 7
            %       excluded.md
            root = testCase.createTemporaryFolder();
            boundary = fullfile(root, "a", "b", "c", "d", "e", "f");
            mkdir(fullfile(boundary, "g"));
            writelines("included", fullfile(boundary, "included.md"));
            writelines("excluded", fullfile(boundary, "g", "excluded.md"));

            [entries, folderDepths] = aisdk.internal.boundedFilesystemEntries(string(root), 6);

            files = entries(~[entries.isdir]);
            testCase.verifyEqual(folderDepths(~[entries.isdir]), 6);
            testCase.verifyEqual(string(fullfile({files.folder}, {files.name})), ...
                string(fullfile(boundary, "included.md")));
            testCase.verifyEqual(sort(string({entries([entries.isdir]).name})), ...
                ["a", "b", "c", "d", "e", "f"]);
        end
    end
end
