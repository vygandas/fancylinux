-- Loaded only by the scene collection that owns these Source Record filters.
local obs = obslua
local filters = {
    ["Source Record - Clean Webcam"] = "webcam",
    ["Source Record - Clean Desktop"] = "desktop",
}
local previous_format
local previous_sources = {}

function script_description()
    return "Group the composition, webcam and desktop in a new timestamped folder under the OBS recording path."
end

local function set_sources(root, stamp)
    local sources = obs.obs_enum_sources()
    for _, source in ipairs(sources) do
        for name, role in pairs(filters) do
            local filter = obs.obs_source_get_filter_by_name(source, name)
            if filter then
                if obs.obs_source_get_id(filter) == "source_record_filter" then
                    local settings = obs.obs_source_get_settings(filter)
                    if stamp then
                        previous_sources[name] = previous_sources[name] or {
                            path = obs.obs_data_get_string(settings, "path"),
                            format = obs.obs_data_get_string(settings, "filename_formatting")
                        }
                        obs.obs_data_set_string(settings, "path", root)
                        obs.obs_data_set_string(settings, "filename_formatting", stamp .. "/" .. role .. "-" .. stamp)
                    elseif previous_sources[name] then
                        obs.obs_data_set_string(settings, "path", previous_sources[name].path)
                        obs.obs_data_set_string(settings, "filename_formatting", previous_sources[name].format)
                    end
                    obs.obs_data_release(settings)
                end
                obs.obs_source_release(filter)
            end
        end
    end
    obs.source_list_release(sources)
end

local function on_event(event)
    if event == obs.OBS_FRONTEND_EVENT_RECORDING_STARTING then
        local config = obs.obs_frontend_get_profile_config()
        local advanced = obs.config_get_string(config, "Output", "Mode") == "Advanced"
        local root = obs.config_get_string(config, advanced and "AdvOut" or "SimpleOutput",
                                          advanced and "RecFilePath" or "FilePath")
        if not root or root == "" then return end
        local base = os.date("%Y-%m-%d_%H-%M-%S")
        local stamp = base
        local n = 1
        while obs.os_file_exists(root .. "/" .. stamp) do
            n = n + 1
            stamp = base .. "-" .. n
        end
        previous_format = previous_format or obs.config_get_string(config, "Output", "FilenameFormatting")
        obs.config_set_string(config, "Output", "FilenameFormatting", stamp .. "/composition-" .. stamp)
        set_sources(root, stamp)
    elseif event == obs.OBS_FRONTEND_EVENT_RECORDING_STOPPED and previous_format then
        obs.config_set_string(obs.obs_frontend_get_profile_config(), "Output", "FilenameFormatting", previous_format)
        set_sources(nil, nil)
        previous_sources = {}
        previous_format = nil
    end
end

function script_load(settings)
    obs.obs_frontend_add_event_callback(on_event)
end
