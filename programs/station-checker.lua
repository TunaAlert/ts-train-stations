local yaml = require("/programs/api/yaml")

local modem = peripheral.find("modem")
local station = peripheral.find("Create_Station")

local config_path = "/.data/station-checker/config.yaml"
local config = yaml.load(config_path)
if config == nil then
    config = {
        platform = 0,
        depart_timeout = 5,
        check_imminent = false
    }
    yaml.save(config, config_path)
    shell.run("edit " .. config_path)
    os.exit()
end

local platform = config["platform"]

local depart_timeout = nil

modem.open(1)

while true do
    local evt = {os.pullEvent()}

    if evt[1] == "modem_message" then
        local message = evt[5]
        if depart_timeout == nil and message ~= nil and type(message) == "table" and message["to"] == "station" and not station.isTrainPresent() then
            modem.transmit(1, 0, {to = "signal", train = message["train"], platform = platform})
        end
    elseif evt[1] == "timer" then
        if evt[2] == depart_timeout then
            depart_timeout = nil
        end
    elseif evt[1] == "train_departure" then
        depart_timeout = os.startTimer(config["depart_timeout"])
    elseif evt[1] == "train_imminent" then
        if config["check_imminent"] then
            modem.transmit(1, 0, {to = "speaker", announcement = {type = "train", train = evt[4], platform = platform}})
        end
    end
end