local dfpwm = require("cc.audio.dfpwm")
local yaml = require("/programs/api/yaml")

local network_modem = peripheral.wrap("bottom")

local config_path = "/.data/speaker-system/config.yaml"
local config = yaml.load(config_path)
if config == nil then
    config = {
        audios = {
            ding = "",
            safety = "",
            incoming_1 = "",
            incoming_2 = "",
            incoming_3 = "",
            platform_1 = "",
            platform_2 = "",
            platform_3 = "",
            destination_1 = "",
            destination_2 = "",
            destination_3 = ""
        },
        destinations = {
            train_1 = "destination_1",
            train_2 = "destination_2",
            train_3 = "destination_3"
        },
        platforms = {
            0
        }
    }
    yaml.save(config, config_path)
    shell.run("edit " .. config_path)
    os.exit()
end

local audios = config["audios"]
local destinations = config["destinations"]
local platforms = config["platforms"]

local function play_audio(file)
    local decoder = dfpwm.make_decoder()
    local speakers = {peripheral.find("speaker")}
    for chunk in io.lines(file, 16*1024) do
        local buffer = decoder(chunk)
        local next_chunk
        repeat
            next_chunk = true
            for i, speaker in pairs(speakers) do
                next_chunk = speaker.playAudio(buffer) and next_chunk
            end
            if not next_chunk then
                os.pullEvent("speaker_audio_empty")
            end
        until next_chunk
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

network_modem.open(1)

while true do
    local evt, side, channel, reply_channel, message
    repeat
        evt, side, channel, reply_channel, message = os.pullEvent("modem_message")
    until message ~= nil and type(message) == "table" and message["to"] == "speaker"

    local announcement = message["announcement"]
    local type = announcement["type"]

    if type == "safety" then
        play_audio(audios["ding"])
        play_audio(audios["safety"])
    elseif type == "train" and is_platform(announcement["platform"]) then
        local platform = ("platform_%d"):format(announcement["platform"])
        local train_name = announcement["train"]
        local destination = destinations[train_name]
        play_audio(audios["ding"])
        play_audio(audios["incoming_1"])
        play_audio(audios[platform])
        play_audio(audios["incoming_2"])
        play_audio(audios[destination])
        play_audio(audios["incoming_3"])
        play_audio(audios["safety"])
    end
end