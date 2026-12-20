local dfpwm = require("cc.audio.dfpwm")
local yaml = require("/programs/api/yaml")
local json = require("/programs/api/json")

local network_modem = peripheral.wrap("bottom")

local master_config_path = "/.data/speaker-system/master.yaml"
local config_path = "/.data/speaker-system/config.yaml"
local master_config = yaml.load(master_config_path)
local config = yaml.load(config_path)

local terminate = false
if master_config == nil then
    master_config = {
        audios = {
            ding = "/programs/train-station/STATIONNAME/ding.dfpwm",
            safety = "/programs/train-station/STATIONNAME/white_line.dfpwm",
            incoming_1 = "/programs/train-station/STATIONNAME/incoming_1.dfpwm",
            incoming_2 = "/programs/train-station/STATIONNAME/incoming_2.dfpwm",
            incoming_3 = "/programs/train-station/STATIONNAME/incoming_3.dfpwm",
            platform_1 = "/programs/train-station/STATIONNAME/1.dfpwm",
            platform_2 = "/programs/train-station/STATIONNAME/2.dfpwm",
            platform_3 = "/programs/train-station/STATIONNAME/3.dfpwm",
            destination_1 = "/programs/train-station/STATIONNAME/DESTINATION.dfpwm",
            destination_2 = "/programs/train-station/STATIONNAME/DESTINATION.dfpwm",
            destination_3 = "/programs/train-station/STATIONNAME/DESTINATION.dfpwm"
        },
        destinations = {
            train_1 = "destination_1",
            train_2 = {
                east = "destination_2",
                west = "destination_3"
            }
        }
    }
    yaml.save(master_config, master_config_path)
    shell.run("edit " .. master_config_path)
    terminate = true
end
if config == nil then
    config = {
        platforms = {
            0
        }
    }
    yaml.save(config, config_path)
    shell.run("edit " .. config_path)
    terminate = true
end

if terminate then
    return
end

local audios = master_config["audios"]
local destinations = master_config["destinations"]
local platforms = config["platforms"]

local function make_speaker_stream(speaker)
    return function(buffer)
        while not speaker.playAudio(buffer) do
            os.pullEvent("speaker_audio_empty")
        end
        return true
    end
end

local function bind(fn, arg)
    return function ()
        fn(arg)
    end
end

local function play_audio(file)
    local decoder = dfpwm.make_decoder()
    local speakers = {peripheral.find("speaker")}
    local streams = {}
    for i, speaker in pairs(speakers) do
        streams[#streams+1] = make_speaker_stream(speaker)
    end
    for chunk in io.lines(file, 16*1024) do
        local buffer = decoder(chunk)
        local buffer_streams = {}
        for i, stream in pairs(streams) do
            buffer_streams[#buffer_streams+1] = bind(stream, buffer)
        end
        parallel.waitForAll(table.unpack(buffer_streams))
    end
end

local function is_platform(platform)
    for i, pl in pairs(platforms) do
        if pl == platform then
            return true
        end
    end
    return false
end

local function stop_audio()
    local speakers = {peripheral.find("speaker")}
    for i, speaker in pairs(speakers) do
        speaker.stop()
    end
end

local function get_destination(train, from)
    local train_data = destinations[train]
    if type(train_data) == "table" then
        local destination = train_data[from]
        if destination then
            return destination:lower():gsub("%s", "-"):gsub("[^a-z-_]", "")
        end
    elseif type(train_data) == "string" then
        return train_data:lower():gsub("%s", "-"):gsub("[^a-z-_]", "")
    end
    return nil
end

local function safey_announcement()
    play_audio(audios["ding"])
    play_audio(audios["safety"])
end

local function train_announcement(platform, destination)
    play_audio(audios["ding"])
    play_audio(audios["incoming_1"])
    play_audio(audios[platform])
    play_audio(audios["incoming_2"])
    play_audio(audios[destination])
    play_audio(audios["incoming_3"])
end

network_modem.open(1)
stop_audio()

local function main_loop()
    local timer = os.startTimer(300)

    local event = {os.pullEvent()}

    if event[1] == "modem_message" then
        local source = event[4]
        local message = event[5]
        if message ~= nil and type(message) == "table" and message["to"] == "speaker" then
            stop_audio()
            os.cancelTimer(timer)
            local announcement = message["announcement"]
            if is_platform(announcement["platform"]) then
                local platform = ("platform_%d"):format(announcement["platform"])
                local train_name = announcement["train"]:lower():gsub("%s", "-"):gsub("[^a-z-_]", "")
                local from = announcement["from"]:lower():gsub("%s", "-"):gsub("[^a-z-_]", "")
                local destination = get_destination(train_name, from)
                if destination then
                    if type(audios[destination]) == "string" then
                        local status, err = pcall(train_announcement, platform, destination)
                        if not status then
                            local err_str = json.encode(err)
                            print(err_str)
                            network_modem.transmit(source, 1, {type = "error", text = err_str})
                        end
                        sleep(0.05)
                    else
                        local err = "unknown audio "..destination
                        print(err)
                        network_modem.transmit(source, 1, {type = "error", text = err})
                    end
                else
                    local err = "unknown train "..train_name .. " (from " .. from .. ")"
                    print(err)
                    network_modem.transmit(source, 1, {type = "error", text = err})
                end
            end
        end
    elseif event[1] == "timer" then
        if event[2] == timer then
            stop_audio()
            safey_announcement()
            sleep(0.05)
        end
    end
end

while true do
    local status, err = pcall(main_loop)
    if err == "Terminated" then
        return
    end
    if not status then
        local err_str = type(err) == "string" and err or json.encode(err)
        print(err_str)
    end
end