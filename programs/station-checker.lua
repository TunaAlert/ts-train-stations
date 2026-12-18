local yaml = require("/programs/api/yaml")

local modem = peripheral.find("modem")
local stations = {peripheral.find("Create_Station")}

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
    return
end

local platform = config["platform"]

local function is_train_approaching()
    for i, station in pairs(stations) do
        if station.isTrainEnroute() then
            return true
        end
    end
    return false
end

local depart_timeout = nil

modem.open(1)

while true do
    local evt = {os.pullEvent()}

    if evt[1] == "timer" then
        if evt[2] == depart_timeout then
            depart_timeout = nil
        end
    elseif evt[1] == "train_departure" then
        depart_timeout = os.startTimer(config["depart_timeout"])
    elseif evt[1] == "train_imminent" then
        if config["check_imminent"] then
            local train_name = evt[3]
            modem.transmit(1, 0, {to = "speaker", announcement = {train = train_name, platform = platform}})
        end
    elseif evt[1] == "train_passing" then
        if depart_timeout == nil then
            local train_name = evt[3]
            if is_train_approaching() then
                modem.transmit(1, 0, {to = "speaker", announcement = {train = train_name, platform = platform}})
            end
        end
    end
end