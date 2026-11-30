classdef tSystem_OpenAIChatCompletions < hSystemOpenAICommon
% tSystem_OpenAIChatCompletions - Tests verifying the high-level requirements for the OpenAI Chat Completions API.
%   The provider is "openai", the name existing user code passes, so the
%   shared cases inherited from hSystemOpenAICommon guard the path that must
%   keep working. Running them here and in tSystem_OpenAIResponses puts the
%   two APIs side by side: a behavior one client gets right and the other
%   gets wrong shows up as the same case name passing in one suite and
%   failing in the other.

%   Copyright 2026 The MathWorks, Inc.

    properties (Constant)
        Provider = "openai"
        ModelName = "gpt-6-luna"
        ClientClass = "aisdk.client.OpenAIClient"
        EndpointPath = "chat/completions"
    end
end
