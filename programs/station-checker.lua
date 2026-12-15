local yaml = require("/programs/api/yaml")

local modem = peripheral.find("modem")
local station = peripheral.find("Create_Station")

local config_path = "/.data/station-checker/config.yaml"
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
    until message ~= nil and type(message) == "table" and message["to"] == "station"

    if not station.isTrainPresent() then
        modem.transmit(1, 0, {to = "signal", train = message["train"], platform = platform})
    end
end