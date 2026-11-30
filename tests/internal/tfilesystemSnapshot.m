classdef tfilesystemSnapshot < matlab.unittest.TestCase
% Tests for bounded filesystem metadata snapshots.

%   Copyright 2026 The MathWorks, Inc.

    methods (Test, TestTags = {'Unit'})
        function filesystemSnapshot_withNoRoots_returnsTypedEmptyTable(testCase)
            expected = table(strings(0, 1), false(0, 1), zeros(0, 1), zeros(0, 1), ...
                VariableNames=["Path", "IsDirectory", "Bytes", "Modified"]);

            actual = aisdk.internal.filesystemSnapshot(strings(1, 0), 6);

            testCase.verifyEqual(actual, expected);
        end

        function filesystemSnapshot_withNestedEntries_returnsMetadata(testCase)
            % parent/                    excluded
            %   root/                    timestamp 30
            %     skill/
            %       SKILL.md
            %       .guide.md            monitored despite being hidden
            %       empty/               monitored despite having no contents
            root = string(testCase.createTemporaryFolder());
            skill = fullfile(root, "skill");
            tree = dictionary;
            tree(root) = {[ ...
                struct('name', '.', 'folder', char(root), 'isdir', true, 'bytes', 0, 'datenum', 30), ...
                struct('name', '..', 'folder', char(root), 'isdir', true, 'bytes', 0, 'datenum', 100), ...
                struct('name', 'skill', 'folder', char(root), 'isdir', true, 'bytes', 0, 'datenum', 20)]};
            tree(skill) = {[ ...
                struct('name', 'SKILL.md', 'folder', char(skill), 'isdir', false, 'bytes', 10, 'datenum', 11), ...
                struct('name', '.guide.md', 'folder', char(skill), 'isdir', false, 'bytes', 3, 'datenum', 12), ...
                struct('name', 'empty', 'folder', char(skill), 'isdir', true, 'bytes', 0, 'datenum', 13)]};
            tree(fullfile(skill, "empty")) = {tree{skill}([])};
            expected = table([root; skill; fullfile(skill, "SKILL.md"); ...
                fullfile(skill, ".guide.md"); fullfile(skill, "empty")], ...
                [true; true; false; false; true], [0; 0; 10; 3; 0], [30; 20; 11; 12; 13], ...
                VariableNames=["Path", "IsDirectory", "Bytes", "Modified"]);

            actual = aisdk.internal.filesystemSnapshot(root, 6, ...
                DirectoryReadFcn=@(folder) tree{string(folder)});

            testCase.verifyEqual(actual, sortrows(expected, "Path"));
        end

        function filesystemSnapshot_withMultipleRoots_combinesTheirMetadata(testCase)
            % first/                    timestamp 10
            %   guide.md                bytes 3, timestamp 11
            % second/                   timestamp 20
            %   notes.md                bytes 4, timestamp 21
            first = string(testCase.createTemporaryFolder());
            second = string(testCase.createTemporaryFolder());
            tree = dictionary;
            tree(first) = {[ ...
                struct('name', '.', 'folder', char(first), 'isdir', true, 'bytes', 0, 'datenum', 10), ...
                struct('name', 'guide.md', 'folder', char(first), 'isdir', false, 'bytes', 3, 'datenum', 11)]};
            tree(second) = {[ ...
                struct('name', '.', 'folder', char(second), 'isdir', true, 'bytes', 0, 'datenum', 20), ...
                struct('name', 'notes.md', 'folder', char(second), 'isdir', false, 'bytes', 4, 'datenum', 21)]};
            expected = table([first; fullfile(first, "guide.md"); second; fullfile(second, "notes.md")], ...
                [true; false; true; false], [0; 3; 0; 4], [10; 11; 20; 21], ...
                VariableNames=["Path", "IsDirectory", "Bytes", "Modified"]);

            actual = aisdk.internal.filesystemSnapshot([first, second], 6, ...
                DirectoryReadFcn=@(folder) tree{string(folder)});

            testCase.verifyEqual(actual, sortrows(expected, "Path"));
        end

        function filesystemSnapshot_withEntriesBeyondDepthLimit_excludesThem(testCase)
            % root/                   depth 0
            %   a/b/c/d/e/f/          depth 6
            %     included.md         timestamp 10
            %     g/                  depth 7
            %       excluded.md       timestamp 20
            root = string(testCase.createTemporaryFolder());
            boundary = fullfile(root, "a", "b", "c", "d", "e", "f");
            tree = dictionary;
            folders = [root, fullfile(root, "a"), fullfile(root, "a", "b"), ...
                fullfile(root, "a", "b", "c"), fullfile(root, "a", "b", "c", "d"), ...
                fullfile(root, "a", "b", "c", "d", "e")];
            folderNames = 'abcdef';
            for index = 1:numel(folders)
                tree(folders(index)) = {struct('name', folderNames(index), ...
                    'folder', char(folders(index)), 'isdir', true, 'bytes', 0, 'datenum', 1)};
            end
            tree(boundary) = {[ ...
                struct('name', 'included.md', 'folder', char(boundary), 'isdir', false, 'bytes', 1, 'datenum', 10), ...
                struct('name', 'g', 'folder', char(boundary), 'isdir', true, 'bytes', 0, 'datenum', 1)]};
            tree(fullfile(boundary, "g")) = {struct('name', 'excluded.md', ...
                'folder', char(fullfile(boundary, "g")), 'isdir', false, 'bytes', 1, 'datenum', 20)};
            readDirectory = @(folder) tree{string(folder)};

            actual = aisdk.internal.filesystemSnapshot(root, 6, DirectoryReadFcn=readDirectory);

            testCase.verifyEqual(actual.Path(~actual.IsDirectory), fullfile(boundary, "included.md"));
        end
    end
end
