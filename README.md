# ts-train-stations
Train station announcement system

## System Components

### Station Checker
The computers per platform connected to each station block. Checks if the station is busy, meaning either a train is imminent, stationary or just leaving, or if a train is navigating to it.

### Speaker System
The computers connected to the speakers at each platform.

## The Core Concept

### Timer
- The **Speaker System** has not received incoming train information for 5 minutes. It makes a safety announcement

### Incoming Train
1. The **Station Checker** detects an incoming train from a train observer. It emits a {to="speaker",announcement={train="&lt;train name&gt;",platform=&lt;platform number&gt;}} message.
2. The **Speaker System** fetches the message, checks if it is registered to that platform, and then makes an annoucnement for the incoming train.