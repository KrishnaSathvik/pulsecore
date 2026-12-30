# What PulseCore reads from Apple Health

A subject is only asked for when the person follows it. Reading is one way: PulseCore writes nothing to Health unless the person starts a workout here or turns on
*Save what I add to Apple Health*.

## Once a day

Sums use Apple's own totals, so steps counted by both phone and watch are not counted twice.

| PulseCore | Apple's name | Subject | Each day |
|---|---|---|---|
| steps | `stepCount` | Movement | sum |
| distance | `distanceWalkingRunning` | Movement | sum |
| flights | `flightsClimbed` | Movement | sum |
| activeEnergy | `activeEnergyBurned` | Training | sum |
| restingEnergy | `basalEnergyBurned` | Training | sum |
| exerciseMinutes | `appleExerciseTime` | Training | sum |
| standMinutes | `appleStandTime` | Movement | sum |
| pushes | `pushCount` | Movement | sum |
| wheelchairDistance | `distanceWheelchair` | Movement | sum |
| cyclingDistance | `distanceCycling` | Training | sum |
| swimmingDistance | `distanceSwimming` | Training | sum |
| restingHeart | `restingHeartRate` | Heart | average |
| walkingHeart | `walkingHeartRateAverage` | Heart | average |
| bodyTemp | `bodyTemperature` | Heart | average |
| basalTemp | `basalBodyTemperature` | Cycle | average |
| fitness | `vo2Max` | Training | average |
| heartRecovery | `heartRateRecoveryOneMinute` | Training | average |
| weight | `bodyMass` | Weight | average |
| bodyFat | `bodyFatPercentage` | Weight | average |
| leanMass | `leanBodyMass` | Weight | average |
| waist | `waistCircumference` | Weight | average |
| glucose | `bloodGlucose` | Food and drinks | average |
| energyIn | `dietaryEnergyConsumed` | Food and drinks | sum |
| protein | `dietaryProtein` | Food and drinks | sum |
| carbs | `dietaryCarbohydrates` | Food and drinks | sum |
| fat | `dietaryFatTotal` | Food and drinks | sum |
| fiber | `dietaryFiber` | Food and drinks | sum |
| sugar | `dietarySugar` | Food and drinks | sum |
| sodium | `dietarySodium` | Food and drinks | sum |
| water | `dietaryWater` | Food and drinks | sum |
| caffeine | `dietaryCaffeine` | Food and drinks | sum |
| alcohol | `numberOfAlcoholicBeverages` | Food and drinks | sum |
| walkingSpeed | `walkingSpeed` | Movement | average |
| stepLength | `walkingStepLength` | Movement | average |
| asymmetry | `walkingAsymmetryPercentage` | Movement | average |
| doubleSupport | `walkingDoubleSupportPercentage` | Movement | average |
| steadiness | `appleWalkingSteadiness` | Movement | average |
| sixMinuteWalk | `sixMinuteWalkTestDistance` | Movement | average |
| stairsUp | `stairAscentSpeed` | Movement | average |
| stairsDown | `stairDescentSpeed` | Movement | average |
| daylight | `timeInDaylight` | Movement | sum |
| noise | `environmentalAudioExposure` | Movement | average |
| headphones | `headphoneAudioExposure` | Movement | average |

## Overnight

Averaged only over the time asleep: `heartRate`, `heartRateVariabilitySDNN`, `heartRateVariabilityRMSSD` (iOS 27), `respiratoryRate`, `oxygenSaturation`,
`appleSleepingWristTemperature`.

## Everything else

| What | Apple's name | How it is used |
|---|---|---|
| Sleep | `sleepAnalysis` | Pieces from one source are joined into nights. If two devices recorded the same night, the one with more detail wins |
| Heart rate through the day | `heartRate` | 5 minute averages, for the ring on Today, Heart, and stress |
| Workouts | `HKWorkout` and its samples | Heart rate and pace in up to 100 points |
| Heart recordings | `HKElectrocardiogram` | The first 10 seconds and Apple's own words |
| Beat to beat | `HKHeartbeatSeriesSample` | Only in Advanced data |
| Blood pressure | `bloodPressure` | As measured by a cuff |
| Period | `menstrualFlow`, `intermenstrualBleeding` | Joined with what was typed in |
| Slow breathing | `mindfulSession` | Minutes |
| Birth date, sex, height | characteristics | Fill in About you. Can be changed or skipped |

## Good to know

- Apple does not tell an app whether reading was refused. No data and no permission look the same, so the app explains both.
- History is read in one go the first time, then only what changed in the last days, and whenever Health tells the app about something new.
- Apple's sleep score, Readiness and Health Age are not available to other apps.
- PulseCore reads up to five years of days and the last 100 days in detail. Older days stay in Health.
