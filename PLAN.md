# PulseCore plan

An iPhone and Apple Watch app that explains your body in plain words, using what Apple Health already has. What is done, what is left and how to build it: [AGENTS.md](AGENTS.md).
Everything is worked out on the phone. There is no account, no server and no tracking.

## 1. Rules every screen follows

1. One screen answers one question. The answer is the title, in plain words.
2. A number never stands alone: it sits next to what is normal for this person.
3. Each subject has one deep color. The chart is chosen for the question, so charts differ from screen to screen.
4. Axes are labeled, and one line under the chart says what it means.
5. No jargon, and one name for each thing everywhere. A lab name such as TSH always has a plain line under it.
6. Recovery, energy and stress are PulseCore's own estimates and say so.
7. Too little data shows as "not enough yet" with what is missing. Never a made-up number.
8. A pattern is never called a cause. Nothing is a diagnosis.
9. No streaks, no red failures, no guilt. Missing days are just missing.
10. Optional subjects stay out of sight until someone asks for them.
11. A page starts with what changed. What stayed the same waits behind one row.
12. Nothing empty is shown to someone who has no watch. What works for them comes first.

## 2. Where things live

Five tabs with their names, and You behind the person button on Today.

| Place | Question it answers | What is there |
|---|---|---|
| **Today** | How am I doing right now? | Recovery, how you feel, last night, energy, anything unusual, tonight |
| **Body** | How is each part of me doing? | Sleep, heart, energy and stress, recovery, movement, then anything you added, then Look back |
| **Training** | How much am I moving, and is it working? | Your week, workouts, strength, fitness, the + button to start or add |
| **Journal** | What did I do, and does it matter? | Check-in, days, patterns, trying something for 2 weeks, goals |
| **Ask** | Just tell me | Questions answered from your own results |
| **You** (person button on Today) | Change how this works | About you, what you see, breaks, reminders, Apple Health, privacy, how it works |

Rules for getting around: every pushed screen has a back button, every sheet has Cancel or Done, and every
card with an arrow opens the screen that explains it. A card without an arrow has nothing more behind it.

## 3. The journeys, step by step

**First open.** The first screen says it is a health app for iPhone and Apple Watch and shows three real parts of it: how rested you are, how you
slept, what helps you. *Get started* leads to *Connect Apple Health*: what it is for, what you get, one button, and *Not now*. If Health doesn't know
the birth year and sex, one more page asks. The last page says what works today and what comes later, and it depends on what Health really holds:

| Who | What the last page says | What Today leads with |
|---|---|---|
| Months of data | Everything is ready, and what each tab is for | Recovery |
| Some nights | Most of it works, and how many nights Recovery still needs | Nights so far |
| A new watch | Wear it tonight: tomorrow sleep, after 14 nights Recovery | Steps, and wearing the watch to bed |
| No watch | A lot works with just your iPhone | Steps, then what you can start or add |
| Health not shared | You can start right away | How to share it, then what you can start or add |

*See an example* goes straight to Today with a made-up person and a bar on top that says so and removes it.

**First visit to a tab.** One line at the top says what the tab is for. It is closed with one tap and never comes back.

**First mornings.** Today says "Getting to know you" with how many nights it has and how many it needs. What is already
true is shown at once: last night's sleep, resting heart rate, movement. Recovery appears after 14 nights.

**An ordinary day.** Open, read one sentence, tap how you feel, close. Under a minute. In the evening Today turns
to the day you had and when to go to bed.

**What recovery is.** Today explains it on a card until its page has been opened, and for a week at most. Then only *See why* is left.

**Something’s different.** A card appears on Today only when a sign is clearly outside this person's own range. It opens a
screen with which sign, how far, for how many nights, what often goes along with it, a way to note what was going on, and
when to talk to a doctor. It never names an illness.

**Logging.** Today or Journal, *Check in*: how you feel, energy, stress, then the habits you chose. Each habit has Yes, No
and nothing. Nothing means not recorded and is never counted as No. Done at any point.

**A workout.** Training, +, choose *Start a workout*, *Strength*, or *Add a past one*. The live screen shows time, heart rate, effort
and distance, and keeps going on the Lock Screen. *Finish* leads to the result: what it was like for your body next to your usual.

**A lab report.** Body, *Add to Body*, Lab results (without a watch also from Today) (or Ask "labs"). *Add a report*: photo, PDF or type it in. The phone reads
it, then shows every value next to the original line to check. Nothing is saved until you confirm. Results are grouped by what they
are about, each with the lab's own range, and each opens its history.

**Trying something for 2 weeks.** From a pattern (*Find out for yourself*) or Journal. Pick what to try and what to watch. PulseCore picks the days at
random. Each day says if it is a "do" or "don't" day. The end says what changed, or honestly that it can't tell.

**Turning things off.** You: only words, choose what you see, take a break, reminders, delete everything. A break stops recovery, reminders and
goals until the date you choose, and those days are left out of your usual range.

**Too early to compare.** With fewer than 14 nights, Look back says so instead of calling a month steady, and Today leaves it out.

**No data.** Each screen says which data it needs, where that comes from, and has one button that helps. Screens that work without a watch
(journal, strength, labs, weight) work fully.

**Permission refused.** Apple does not tell apps when reading was refused, so the app says "Apple Health isn’t shared yet", shows how to turn it
on, and puts what works without it right under that.

## 4. Screens

Merged from the original 52: week, month and year reports are one Look back screen. ECG and heartbeat variation are opened from Heart.
Bedtime is part of Sleep. "The future band" is dropped.

- **Start:** Welcome, Connect Apple Health, About you (only if needed), What works today
- **Today:** morning, evening, getting to know you, only words, on a break, a new watch, no watch, Health not shared; Recovery; Something’s different
- **Sleep:** Last night (any night), Over time, Tonight
- **Heart:** Heart, Heartbeat variation, Heart recordings, Blood pressure
- **Energy and stress:** Energy and stress, A day of stress, Slow breathing
- **Training:** Your week, All workouts, One workout, Start, Live workout, Add a past workout, Strength log, Choose an exercise, One exercise, Strength, Fitness
- **Body, always there:** Body, Movement
- **Body, only if wanted:** Weight, Food and drinks, Cycle, Pregnancy and after, Menopause, Lab results, Add a report, Check the values, One result, Medicines
- **Journal:** Journal, Check in, One day, Edit check-in, Patterns, One pattern, Goals, Try it for 2 weeks, Trying it, What you found
- **Look back:** Week, month, year; Over the years
- **Ask:** Questions, An answer
- **You:** You, About you, Choose what you see, Take a break, Reminders, Apple Health, Privacy and your data, How it works
- **Beyond the app:** Watch app (today, workout, check-in), watch complications, Home Screen and Lock Screen widgets, Lock Screen workout, Siri and Shortcuts

## 5. What Apple Health gives

Checked against Apple's HealthKit documentation and the iOS 27.2 SDK (the full table is in `Docs/healthkit.md`).

| Data | Type | From | Notes |
|---|---|---|---|
| Sleep stages | `sleepAnalysis` | iOS 16 | in bed, awake, REM, core, deep |
| Heart rate | `heartRate` | iOS 8 | every 5 seconds on Series 12, about every 5 minutes on older watches. Read as 5 minute averages |
| Resting, walking heart rate | `restingHeartRate`, `walkingHeartRateAverage` | iOS 11 | one a day |
| Heartbeat variation | `heartRateVariabilitySDNN` | iOS 11 | the one every watch writes |
| Heartbeat variation, RMSSD | `heartRateVariabilityRMSSD` | iOS 27 | newer watches. Never mixed with SDNN |
| Heart recording | `HKElectrocardiogram` | iOS 14 | Apple's result is shown as Apple wrote it |
| Breathing, oxygen, wrist temperature | `respiratoryRate`, `oxygenSaturation`, `appleSleepingWristTemperature` | iOS 8, 8, 16 | |
| Fitness | `vo2Max`, `heartRateRecoveryOneMinute` | iOS 11, 16 | |
| Workouts | `HKWorkout` | iOS 8 | Easy, steady, hard and very hard are PulseCore's own levels, the same for every workout |
| Workouts on iPhone | `HKWorkoutSession` | iOS 26 on iPhone | live workout without a watch |
| Walking quality | `walkingSpeed`, `walkingStepLength`, `walkingAsymmetryPercentage`, `appleWalkingSteadiness` | iOS 14 to 15 | |
| Period | `menstrualFlow`, `intermenstrualBleeding` | iOS 9 | only if the person follows it. Due date, birth and menopause are typed in |
| Food, weight, blood pressure, daylight, noise | dietary types, `bodyMass`, `bloodPressure`, `timeInDaylight`, audio exposure | | |

Not available to other apps: Apple's sleep score, Readiness and Health Age. Apple does not say whether reading was allowed.

The app needs iOS 26. The iOS 27 types are used where the phone has them.

## 6. How each result is worked out

All of it is in `Packages/PulseEngine`, which has no UI and no HealthKit and is tested on its own.

| Result | Method | Source |
|---|---|---|
| Your usual range | Median and median absolute deviation of the last 60 days, today left out. Shown as the middle 80%. Needs 14 values | Leys et al. 2013, J Exp Soc Psychol 49:764 |
| Heartbeat variation measures (in the engine, not shown) | SDNN, RMSSD, pNN50, SD1, SD2, intervals 300 to 2000 ms and jumps over 20% removed | Task Force 1996, Circulation 93:1043; Shaffer and Ginsberg 2017, Front Public Health 5:258; Brennan et al. 2001 |
| Recovery (own estimate) | How far last night was from your usual: heartbeat variation (log) 35%, resting heart rate 20%, sleep next to your need 25%, recent training 8%, breathing 7%, wrist temperature 5%. Missing parts are left out and lower the certainty | Direction of each input: Buchheit 2014, Front Physiol 5:73; Plews et al. 2013. Weights are our choice |
| Sleep need | 65th percentile of your own last 60 nights, kept inside the recommended range for your age | Hirshkowitz et al. 2015, Sleep Health 1:40 |
| Regular sleep | Chance of being in the same state, asleep or awake, 24 hours apart. -100 to 100 | Phillips et al. 2017, Sci Rep 7:3216 |
| Body clock, weekend shift | Middle of sleep on free days, corrected for catching up. Difference from work days | Roenneberg et al. 2004; Wittmann et al. 2006, Chronobiol Int 23:497 |
| Highest heart rate | 208 - 0.7 x age, or higher if it was really measured | Tanaka et al. 2001, J Am Coll Cardiol 37:153 |
| Effort levels | Share of heart rate reserve: easy under 60%, steady 60 to 75%, hard 75 to 90%, very hard above | Karvonen 1957; edges at 60% and 90%: Garber et al. 2011 (ACSM), Med Sci Sports Exerc 43:1334. The 75% edge is our choice |
| Training load | minutes x reserve x 0.64e^(1.92 x reserve) for men, 0.86e^(1.67 x reserve) for women, the average of both if unknown | Banister 1991 |
| Load without heart rate | minutes x how hard it felt, 0 to 10, scaled to your own workouts | Foster et al. 2001, J Strength Cond Res 15:109 |
| Recent next to usual load | Moving averages over 7 and 28 days, weight 2/(N+1). Only said in words. No injury forecast | Williams et al. 2017, Br J Sports Med 51:209 |
| Energy (own estimate) | Sleep pressure that builds while awake (18.2 h) and clears asleep (4.2 h), a daily rhythm with an afternoon dip, your recovery, and what you did | Borbely et al. 2016, J Sleep Res 25:131; Monk 2005 for the dip. The mix is our choice |
| Stress (own estimate) | Heart rate while still, next to your own still hours. Workouts, the 30 minutes after, and walking are left out. No data stays empty | Our choice |
| Strongest single lift | weight x (1 + reps / 30), only for sets of 10 or fewer | Epley 1985 |
| Resting energy use | 10 x kg + 6.25 x cm - 5 x age + 5 (men) or - 161 (women) | Mifflin et al. 1990, Am J Clin Nutr 51:241 |
| Next period | Middle of your last 6 cycles, with a range from how much they vary | Bull et al. 2019, npj Digit Med 2:83 (12.4 days after ovulation on average) |
| Pregnancy week | From the due date, 280 days | ACOG Committee Opinion 700 |
| Patterns | Difference between days with and without the habit, shuffled 2,000 to 10,000 times to see how often chance gives the same. What the day of the week explains is taken out first. Corrected for looking at many pairs | Benjamini and Hochberg 1995 |
| Trying it for 2 weeks | Days chosen at random, the same shuffle test | Randomized single person trials: Nikles and Mitchell 2015 |

How sure: *too early* under 10 days on either side or a result chance often gives; *fairly sure*; *very sure* needs 20 days on each side and a result
chance almost never gives.

## 7. How the app is built

- `Packages/PulseEngine`: models, calculations, words, sample person, lab report reader. Swift only.
- `PulseCore`: the iPhone app. SwiftUI, Swift Charts, HealthKit, Vision, PDFKit, Foundation Models, App Intents.
- `PulseCoreWidgets`: widgets and the Lock Screen workout.
- `PulseCoreWatch`, `PulseCoreWatchWidgets`: watch app and complications.
- Your records are one protected file on the phone; what was read from Health is a second file that can be rebuilt at any time.
- A workout or a set of lifts under way is written down every few seconds. If the phone or watch closes the app, the workout goes on when it opens again. If it can't go on, it is saved up to the moment the app was closed.
- The colored bars of a workout and the minutes under them come from the same heart rate, so they always agree.
- No outside packages.

## 8. Left out on purpose

The band, Bluetooth pairing, other companies' accounts, outside AI, biological age, injury forecasts, weather and air quality (needs a server),
workout maps (needs a server), a fertility or birth control claim of any kind, cuffless blood pressure.
