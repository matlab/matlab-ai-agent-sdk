function [observation, workspace] = configureCTLEFromGPZ(workspace, nvp)
%configureCTLEFromGPZ Configure a CTLE gain-pole-zero entry from vectors.
%   Gain is in dB; Poles and Zeros are in GHz. Existing entries are kept
%   unless ConfigurationIndex selects one or ResetFamily is true.

% Copyright 2026 The MathWorks, Inc.

    arguments (Input)
        workspace struct
        nvp.Gain double = []                 % Gain in dB
        nvp.Poles (1,:) double = []          % Pole frequencies in GHz
        nvp.Zeros (1,:) double = []          % Zero frequencies in GHz
        nvp.ConfigurationIndex double = [] % Existing entry to update (1-based)
        nvp.ResetFamily (1,1) logical = false
    end
    arguments (Output)
        observation (1,1) string
        workspace (1,1) struct
    end

    hasValues = ~isempty(nvp.Gain) || ~isempty(nvp.Poles) || ~isempty(nvp.Zeros);
    if ~hasValues
        if ~isempty(nvp.ConfigurationIndex) || nvp.ResetFamily
            observation = "Supply Gain, Poles, and Zeros to update or reset a CTLE configuration.";
            return;
        end
        if hasCTLE(workspace)
            observation = "Existing CTLE preserved; no gain-pole-zero values supplied.";
            return;
        end
        workspace = addCTLE(workspace);
        observation = "Created a CTLE with toolbox-default settings; no custom configuration added.";
        return;
    end

    if ~isscalar(nvp.Gain) || ~isfinite(nvp.Gain) || ...
            numel(nvp.Poles) < 2 || numel(nvp.Zeros) ~= numel(nvp.Poles)-1 || ...
            ~allfinite(nvp.Poles) || ~allfinite(nvp.Zeros)
        observation = "Supply one finite Gain, at least two finite Poles, and one fewer finite Zeros than Poles.";
        return;
    end
    if nvp.ResetFamily && ~isempty(nvp.ConfigurationIndex)
        observation = "Choose ConfigurationIndex to update an entry or ResetFamily=true to replace the family, not both.";
        return;
    end

    if hasCTLE(workspace)
        idx = find(workspace.rxBlockTypes == "CTLE", 1);
        obj = workspace.rxBlocks{idx};
    else
        obj = serdes.CTLE;
    end
    existing = obj.GPZ;
    if ~isempty(nvp.ConfigurationIndex) && ...
            (~isscalar(nvp.ConfigurationIndex) || ~isfinite(nvp.ConfigurationIndex) || ...
             nvp.ConfigurationIndex ~= fix(nvp.ConfigurationIndex) || ...
             nvp.ConfigurationIndex < 1 || nvp.ConfigurationIndex > size(existing,1))
        observation = sprintf("ConfigurationIndex must be an integer from 1 to %d.", size(existing,1));
        return;
    end

    % Each row is [gain, pole1, zero1, ..., poleN]. Zero-pad shorter
    % existing rows so the new family remains a rectangular MATLAB matrix.
    poleHz = nvp.Poles * 1e9;
    zeroHz = nvp.Zeros * 1e9;
    row = [nvp.Gain, reshape([poleHz(1:end-1); zeroHz], 1, []), poleHz(end)];
    width = max(size(existing,2), numel(row));
    if nvp.ResetFamily
        family = row;
        affected = 1;
        action = "replaced";
    else
        family = [existing, zeros(size(existing,1), width-size(existing,2))];
        row(end+1:width) = 0;
        if isempty(nvp.ConfigurationIndex)
            affected = size(family,1)+1;
            family(end+1,:) = row;
            action = "appended";
        else
            affected = nvp.ConfigurationIndex;
            family(affected,:) = row;
            action = "updated";
        end
    end

    % Validate the complete family on a clone before changing workspace state.
    candidate = clone(obj);
    if isLocked(candidate)
        release(candidate);
    end
    try
        candidate.Specification = "GPZ Matrix";
        if nvp.ResetFamily && candidate.Mode == 1
            candidate.ConfigSelect = 0;
        end
        candidate.GPZ = family;
    catch ex
        observation = "CTLE rejected the proposed gain-pole-zero configuration: " + string(ex.message);
        return;
    end

    if ~hasCTLE(workspace)
        workspace = addCTLE(workspace);
        idx = find(workspace.rxBlockTypes == "CTLE", 1);
        obj = workspace.rxBlocks{idx};
    end
    if isLocked(obj)
        release(obj);
    end
    obj.Specification = "GPZ Matrix";
    if nvp.ResetFamily && obj.Mode == 1
        obj.ConfigSelect = 0;
    end
    obj.GPZ = family;
    workspace.rxBlocks{idx} = obj;

    staleFields = ["sys","analysisResults","metrics","channelImpulse","eqImpulse"];
    present = staleFields(isfield(workspace, staleFields));
    if ~isempty(present)
        workspace = rmfield(workspace, cellstr(present));
    end
    observation = sprintf("CTLE GPZ entry %d %s; family size: %d. Specification set to GPZ Matrix; Mode unchanged. Previous analysis results are stale; runAnalysis again.", ...
        affected, action, size(family,1));
end

function tf = hasCTLE(workspace)
    tf = isfield(workspace, 'rxBlocks') && isfield(workspace, 'rxBlockTypes') && ...
        any(workspace.rxBlockTypes == "CTLE");
end

function workspace = addCTLE(workspace)
    if ~isfield(workspace, 'rxBlocks') || isempty(workspace.rxBlocks)
        workspace.rxBlocks = {serdes.CTLE};
        workspace.rxBlockTypes = "CTLE";
    else
        workspace.rxBlocks = [{serdes.CTLE}, workspace.rxBlocks];
        workspace.rxBlockTypes = ["CTLE", workspace.rxBlockTypes];
    end
    workspace.rxModel = Receiver('Blocks', workspace.rxBlocks);
end
