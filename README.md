# ts-train-stations
Train station announcement system

## System Components

### Station Master
The master computer of the station. Checks the observer at the entrance of the station for incoming trains and cycles the timer for regular safety announcements.

### Station Checker
The computers at each station block. Checks if the station is busy, meaning either a train is imminent, stationary or just leaving.

### Signal Checker
The computers at the entry signals of each platform. Checks if the signal is red.

### Speaker System
The computers connected to the speakers at each platform.

## The Core Concept

### Timer
1. The **Station Master** emits a {to:"speaker",announcement:{type:"safety"}} message every 5 minutes.
2. The **Speaker System**s queue a safety announcement and state it over the speakers when they are not busy.

### Incoming Train
1. The **Station Master** detects an incoming train and emits a {to:"station",train:"&lt;train name&gt;"} message.
2. The **Station Checker**s check if they are busy. If they are not, they emit a {to:"signal",platform:&lt;platform number&gt;,train:"&lt;train name&gt;"} message.
3. The **Signal Checker**s that match the free stations platform numbers check if the signal is red, in which case they emit a {to:"speaker",announcement:{type:"train",platform:&lt;platform number&gt;,train:"&lt;train name&gt;"}} message.
4. The **Speaker System** with a matching platform id makes the announcement.