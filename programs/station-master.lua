local modem = peripheral.find("modem")

local timer

while true do
    if timer == nil then
        timer = os.startTimer(300)
    end

    local event
    repeat
        event = {os.pullEvent()}
    until event[1] == "timer" and event[2] == timer or event[1] == "train_passing"

    if event[1] == "timer" then
        timer = nil
    else
        local train_name = event[2]
        modem.transmit(1, 0, {to = "station", train = train_name})
    end
end