classdef SkillRegistry < handle
% SkillRegistry Scans, caches, and serves skill content from disk.

%   Copyright 2026 The MathWorks, Inc.

    properties (SetAccess = private)
        ScanPaths (1,:) string
        Skills (1,:) aisdk.internal.Skill
        CatalogText (1,1) string = ""
    end

    properties (SetAccess = private)
        DiscoverSkillsFcn  = @aisdk.internal.SkillRegistry.defaultDiscoverSkills
        FileReadFcn        = @fileread
        SnapshotFcn       = @aisdk.internal.SkillRegistry.defaultSnapshot
    end

    properties (Access = private)
        LastSnapshot = []
    end

    properties (Constant, Access = private)
        %MaxListedInError   Above this many candidates, "not found" errors omit
        %the list entirely rather than truncate it, so the model is never shown
        %a partial list it could mistake for the full set.
        MaxListedInError = 5
        MaxFolderDepth = 6
    end

    methods
        function this = SkillRegistry(paths, nvp)
            arguments
                paths (1,:) string
                nvp.DiscoverSkillsFcn = @aisdk.internal.SkillRegistry.defaultDiscoverSkills
                nvp.FileReadFcn = @fileread
                nvp.SnapshotFcn = @aisdk.internal.SkillRegistry.defaultSnapshot
            end
            for index = 1:numel(paths)
                path = paths(index);
                if ~isfolder(path)
                    aisdk.internal.throwError("aisdk:skills:DirectoryNotFound", path);
                end
                % Anchor relative directories before the current folder changes.
                % dir resolves both ordinary folder paths and file URIs.
                entries = dir(path);
                if ~isempty(entries)
                    paths(index) = string(entries(1).folder);
                end
            end
            this.ScanPaths = paths;
            this.DiscoverSkillsFcn = nvp.DiscoverSkillsFcn;
            this.FileReadFcn = nvp.FileReadFcn;
            this.SnapshotFcn = nvp.SnapshotFcn;
            this.scan();
        end

        function tf = isStale(this)
        % Has the filesystem changed since last scan?
            current = this.SnapshotFcn(this.ScanPaths);
            tf = ~isequal(current, this.LastSnapshot);
        end

        function scan(this)
        % Rebuild skills from disk and record the filesystem metadata baseline.
            % Changes during discovery or reads must remain visible to isStale.
            snapshot = this.SnapshotFcn(this.ScanPaths);
            [skillPaths, skillDepths] = this.DiscoverSkillsFcn(this.ScanPaths);
            skills = aisdk.internal.Skill.empty(1, 0);

            for index = 1:numel(skillPaths)
                skillPath = skillPaths(index);
                % Normalize Windows line endings (CRLF \r\n) to LF (\n).
                content = replace(string(this.FileReadFcn(skillPath)), string(char([13 10])), newline);
                % Strip BOM (U+FEFF).
                content = erase(content, char(0xFEFF));
                [name, description] = this.parseFrontmatter(content, skillPath);

                skillDir = fileparts(skillPath);
                % Error if a skill with this name was already discovered.
                if ~isempty(skills) && any([skills.Name] == name)
                    existing = skills([skills.Name] == name).Path;
                    aisdk.internal.throwError("aisdk:skills:DuplicateSkillName", name, existing + ", " + skillPath);
                end

                body = this.extractBody(content);
                resources = this.discoverResources(skillDir, this.MaxFolderDepth - skillDepths(index));
                skills(end+1) = aisdk.internal.Skill(name, description, skillPath, body, resources); %#ok<AGROW>
            end

            this.Skills = skills;
            this.buildCatalog();
            this.LastSnapshot = snapshot;
        end

        function [content, resolvedName] = loadSkillImpl(this, name, resourcePath)
        % Resolve a skill name or a name/resource pair.
        % The second output uses the model's frontmatter-name/resource syntax.
            arguments
                this
                name (1,1) string
                resourcePath (1,1) string = ""
            end
            resolvedName = name;
            if nargin == 3
                if resourcePath == ""
                    aisdk.internal.throwError("aisdk:skills:EmptyResourcePath");
                end
                skill = this.select(name);
                % Resource keys use forward slashes on every platform.
                resourceKey = replace(resourcePath, "\", "/");
                if numEntries(skill.Resources) == 0 || ~isKey(skill.Resources, resourceKey)
                    error("aisdk:skills:ResourceNotFound", "%s", ...
                        this.buildResourceNotFoundMessage(resourceKey, skill));
                end
                content = skill.Resources(resourceKey);
                resolvedName = skill.Name + "/" + resourceKey;
            else
                skill = this.select(name);
                content = skill.Body;
            end
        end

        function paths = resourceCompletions(this, name)
        % Return one skill's cached relative resource keys.
            paths = strings(1, 0);
            for skill = this.Skills
                if skill.Name == name && numEntries(skill.Resources) > 0
                    paths = reshape(string(keys(skill.Resources)), 1, []);
                    return
                end
            end
        end
    end

    methods (Access = {?tSkillRegistry})
        function msg = buildSkillNotFoundMessage(this, name)
            msg = aisdk.internal.MessageCatalog.getMessage( ...
                "aisdk:tool:SkillNotFound", name);
            if ~isempty(this.Skills) && numel(this.Skills) <= this.MaxListedInError
                msg = msg + " " + aisdk.internal.MessageCatalog.getMessage( ...
                    "aisdk:tool:AvailableSkills", join([this.Skills.Name], ", "));
            end
        end

        function contextual = buildFrontmatterException(~, original, skillPath)
        % Preserve the parsing failure while identifying the file to correct.
            contextual = MException(original.identifier, ...
                "Invalid frontmatter in %s:\n%s", skillPath, original.message);
            contextual = addCause(contextual, original);
        end

        function msg = buildResourceNotFoundMessage(this, relativePath, skill)
            msg = aisdk.internal.MessageCatalog.getMessage( ...
                "aisdk:tool:ResourceNotFound", relativePath, skill.Name);
            n = numEntries(skill.Resources);
            if n > 0 && n <= this.MaxListedInError
                msg = msg + " " + aisdk.internal.MessageCatalog.getMessage( ...
                    "aisdk:tool:AvailableResources", skill.Name, join(keys(skill.Resources), ", "));
            end
        end
    end

    methods (Access = private)
        function skill = select(this, name)
            if ~isempty(this.Skills)
                idx = [this.Skills.Name] == name;
                if any(idx)
                    skill = this.Skills(idx);
                    return
                end
            end
            error("aisdk:skills:SkillNotFound", "%s", this.buildSkillNotFoundMessage(name));
        end

        function resources = discoverResources(this, skillDir, remainingDepth)
        % Resource paths share the configured root's depth budget with the skill.
            resources = dictionary;
            % Nested skills own their entire subtree, but discovery still visits them.
            entries = aisdk.internal.boundedFilesystemEntries(string(skillDir), remainingDepth, ...
                StopAtFile="SKILL.md");
            prefix = string(skillDir) + filesep;
            for entry = entries(~[entries.isdir])'
                fullPath = string(fullfile(entry.folder, entry.name));
                relKey = replace(extractAfter(fullPath, strlength(prefix)), filesep, "/");
                % The starting skill's own declaration is not a supporting resource.
                if ~strcmpi(relKey, "SKILL.md")
                    resources(relKey) = string(this.FileReadFcn(fullPath));
                end
            end
        end

        function [name, description] = parseFrontmatter(this, content, skillPath)
        % Extracts name and description from the YAML frontmatter block.
            lines = splitlines(content);

            % Opening delimiter: first line must be "---"
            if isempty(lines) || strtrim(lines(1)) ~= "---"
                error("aisdk:skills:InvalidFrontmatter", ...
                    "SKILL.md missing YAML frontmatter: %s", skillPath);
            end

            % Closing delimiter: find the next "---" after line 1
            endIdx = 0;
            for i = 2:numel(lines)
                if strtrim(lines(i)) == "---"
                    endIdx = i;
                    break
                end
            end

            if endIdx == 0
                error("aisdk:skills:InvalidFrontmatter", ...
                    "SKILL.md frontmatter not closed: %s", skillPath);
            end

            % Parse key-value pairs from frontmatter lines.
            yamlLines = lines(2:endIdx-1);
            name = "";
            description = "";
            i = 1;
            try
                while i <= numel(yamlLines)
                    line = yamlLines(i);
                    if startsWith(line, "name:")
                        [name, i] = aisdk.internal.parseYAMLScalar(yamlLines, i, "name:");
                    elseif startsWith(line, "description:")
                        [description, i] = aisdk.internal.parseYAMLScalar(yamlLines, i, "description:");
                    else
                        i = i + 1;
                    end
                end
            catch exception
                if exception.identifier == "aisdk:skills:InvalidFrontmatter"
                    throw(this.buildFrontmatterException(exception, skillPath));
                end
                rethrow(exception);
            end

            if name == ""
                error("aisdk:skills:InvalidFrontmatter", ...
                    "SKILL.md missing required 'name' field: %s", skillPath);
            end
            if description == ""
                error("aisdk:skills:InvalidFrontmatter", ...
                    "SKILL.md missing required 'description' field: %s", skillPath);
            end
            if strlength(name) > 64 || isempty(regexp(name, "^[a-z0-9]+(-[a-z0-9]+)*$", "once"))
                error("aisdk:skills:InvalidFrontmatter", "%s", ...
                    aisdk.internal.MessageCatalog.getMessage( ...
                    "aisdk:skills:InvalidFrontmatterName", skillPath));
            end
            if strlength(description) > 1024
                error("aisdk:skills:InvalidFrontmatter", "%s", ...
                    aisdk.internal.MessageCatalog.getMessage( ...
                    "aisdk:skills:InvalidFrontmatterDescriptionLength", skillPath));
            end
        end

        function body = extractBody(~, content)
            % Opening "---" has no leading newline, so first \n---\n is the closing delimiter.
            closingDelimiter = newline + "---" + newline;
            body = strip(extractAfter(content, closingDelimiter), "left");
        end

        function buildCatalog(this)
        % Rebuilds CatalogText as a bullet list of skill names and descriptions.
            if isempty(this.Skills)
                this.CatalogText = "";
                return
            end
            % Flatten multiline descriptions so catalog stays one-line-per-skill.
            descriptions = replace([this.Skills.Description], newline, " ");
            lines = compose("- %s: %s", [this.Skills.Name]', descriptions');
            this.CatalogText = join(lines, newline);
        end
    end

    methods (Static, Access = private)
        function [skillPaths, skillDepths] = defaultDiscoverSkills(paths)
        % Find skills within the shared folder-depth boundary.
            skillPaths = string.empty(1, 0);
            skillDepths = zeros(1, 0);
            for path = paths
                if isfile(fullfile(path, "SKILL.md"))
                    aisdk.internal.throwError("aisdk:skills:SkillInRootDirectory", path);
                end
                [entries, folderDepths] = aisdk.internal.boundedFilesystemEntries(path, ...
                    aisdk.internal.SkillRegistry.MaxFolderDepth);
                folders = entries([entries.isdir]);
                depths = folderDepths([entries.isdir]) + 1;
                for index = 1:numel(folders)
                    folder = folders(index);
                    % Let the filesystem resolve the declaration's filename case.
                    candidate = string(fullfile(folder.folder, folder.name, "SKILL.md"));
                    if isfile(candidate)
                        skillPaths(end+1) = candidate; %#ok<AGROW>
                        skillDepths(end+1) = depths(index); %#ok<AGROW>
                    end
                end
            end
        end

        function snapshot = defaultSnapshot(paths)
        % Monitor within the same folder-depth limit as skills and resources.
            snapshot = aisdk.internal.filesystemSnapshot(paths, ...
                aisdk.internal.SkillRegistry.MaxFolderDepth);
        end
    end

end
