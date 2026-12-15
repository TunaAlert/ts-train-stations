local yaml = require("/programs/api/yaml")

local modem = peripheral.find("modem")
local signal = peripheral.find("Create_Signal")

local config_path = "/.data/signal-checker/config.yaml"
local config = yaml.load(config_path)
if config == nil then
    config = {
        platform = 0
    }
    yaml.save(config, config_path)
    shell.run("edit " .. config_path)
    os.exit()
end

local platform = config["platform"]

modem.open(1)

while true do
    local evt, side, channel, reply_channel, message
    repeat
        evt, side, channel, reply_channel, message = os.pullEvent("modem_message")
    until message ~= nil and type(message) == "table" and message["to"] == "signal"

    if message["platform"] == platform and signal.getState() == "RED" then
        modem.transmit(1, 0, {to = "speaker", announcement = {type = "train", platform = platform, train = message["train"]}})
    end
end