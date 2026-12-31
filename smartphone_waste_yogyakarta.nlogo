extensions [csv]
globals [B-return B-give B-sell year
  n-store n-return n-give n-sell n-replace n-secondhand y-store y-return y-give y-sell
  kg-collected inventory-kg kg-processed
  revenue total-cost net-profit first-processing-year breakeven-year]
breed [consumers consumer]
breed [ccs cc]
consumers-own [adopter interval age scores p-store p-return p-give p-sell behavior norm0 share0 pending]
ccs-own [stock-kg]

to setup
  clear-all
  random-seed seed
  apply-case
  if file-exists? "all_outer.png" [ import-drawing "all_outer.png" ]
  ;; MNL coefficients, reference = store. Order: intercept KN HE HF HS HJ HM HK HL HI HR HSN
  set B-return [-4.399303 -0.556834 0.801279 0.639053 -0.486406 -0.003483 -0.576632 0.021331 0.803614 -0.364025 -0.255431 0.883809]
  set B-give [-2.324911 -0.452707 0.662883 -0.212984 -0.440912 -0.013001 1.190706 -0.054988 -0.168010 0.040720 -0.025636 -0.127084]
  set B-sell [1.015783 -0.776631 0.126988 -0.231212 -1.109424 1.109586 -0.396276 0.643516 -0.126223 0.012343 0.220332 -0.515181]
  set year start-year
  setup-consumers
  ask consumers [ set share0 return-share ]
  setup-ccs
  apply-interventions
  reset-ticks
end

to apply-case  ;; "manual" keeps the interface values
  if scenario = "manual" [ stop ]
  set knowledge-boost 0 set add-cc 0 set delta 0 set gamma 1 set gamma-base 1
  set access-boost 1 set access-radius 8 set radius 8 set second-life 2
  if scenario = "knowledge" [ set knowledge-boost 0.5 ]
  if scenario = "accessibility" [ set add-cc 1 ]
  if scenario = "incentive" or scenario = "combined" [ set delta 0.1 ]
  if scenario = "wom" or scenario = "combined" [ set gamma 2 ]
end

to setup-consumers
  let rows but-first csv:from-file (ifelse-value (adopter-case = "rogers") [ "agents_rogers.csv" ] [ "agents.csv" ])
  foreach rows [ row ->
    create-consumers 1 [
      setxy item 0 row item 1 row
      set adopter item 2 row
      set interval interval-of adopter
      if adopter-case = "shorter" [ set interval interval - 1 ]
      if adopter-case = "longer" [ set interval interval + 1 ]
      set age item 15 row              ;; phone age reported in the 2024 survey (years)
      set scores sublist row 3 14
      set behavior item (item 14 row - 1) ["return" "store" "give" "sell"]  ;; survey behaviour
      set norm0 item 10 scores
      set pending []
      set shape "person"
      set color grey
      set size 4
      set-probabilities
    ]
  ]
end

to-report interval-of [ a ]
  if a = "early-adopters" [ report 2 ]
  if a = "early-majority" [ report 3 ]
  if a = "late-majority" [ report 4 ]
  if a = "laggard" [ report 5 ]
  error (word "Unknown adopter category: " a)
end

to-report utility [ b ]
  report first b + sum (map [ [coef s] -> coef * s ] but-first b scores)
end

to set-probabilities  ;; Equations (1)-(2)
  let er exp utility B-return
  let eg exp utility B-give
  let es exp utility B-sell
  let denom 1 + er + eg + es
  set p-store 1 / denom
  set p-return er / denom
  set p-give eg / denom
  set p-sell es / denom
end

to-report return-share  ;; share of neighbours whose latest behaviour is return
  let nb other consumers in-radius radius
  if not any? nb [ report 0 ]
  report count nb with [behavior = "return"] / count nb
end

to update-norm  ;; social influence; equals the survey value when gamma = gamma-base and shares are unchanged
  let gb ifelse-value (gamma-base < 0) [ gamma ] [ gamma-base ]  ;; -1 ties the baseline value to gamma
  let v norm0 + gamma * return-share - gb * share0
  set scores replace-item 10 scores max list 1 min list 4 v
  set-probabilities
end

to apply-interventions
  ;; Knowledge: raise every agent's score (assumption), capped at 4
  if knowledge-boost > 0 [ ask consumers [
    set scores replace-item 0 scores min list 4 (item 0 scores + knowledge-boost)
    set-probabilities ] ]
  ;; Accessibility: 19 additional collection points; agents who gain one within reach get a higher score
  if add-cc > 0 [
    let without-access consumers with [ not any? ccs in-radius access-radius ]
    let new-points turtle-set nobody
    foreach [[-78 29] [-42 20] [-42 -12] [15 16] [142 5] [115 -30] [54 -25] [21 -65] [-103 -38] [-125 -18] [-99 9] [-125 28] [-35 56] [-35 85] [2 79] [2 54] [-27 25] [-11 26] [-20 41]] [ xy ->
      create-ccs 1 [
        setxy item 0 xy item 1 xy
        set shape "house"
        set color orange
        set size 5
        set stock-kg 0
        set new-points (turtle-set new-points self)
      ]
    ]
    ask without-access with [ any? new-points in-radius access-radius ] [
      set scores replace-item 7 scores min list 4 (item 7 scores + access-boost)
      set-probabilities ]
  ]
end

to setup-ccs  ;; 27 baseline collection points
  foreach [[-28 11] [-64 0] [-5 23] [-6 2] [-20 -7] [-55 -50] [81 -52] [78 -25] [64 -46]
    [67 -80] [105 -54] [-110 35] [-120 2] [-143 -13] [-97 -20] [-56 70] [-60 43] [-49 35]
    [-15 73] [-13 48] [12 28] [19 64] [10 85] [-2 90] [-21 27] [-16 24] [-15 33]] [ xy ->
    create-ccs 1 [
      setxy item 0 xy item 1 xy
      set shape "house"
      set color yellow
      set size 5
      set stock-kg 0
    ]
  ]
end

to go
  if ticks >= horizon [ stop ]
  let s0 n-store
  let r0 n-return
  let g0 n-give
  let x0 n-sell
  ask consumers [ update-norm ]  ;; all agents update before anyone decides
  ask consumers [  ;; hand-me-down phones reaching end of use
    let due length filter [ d -> d = year ] pending
    set pending filter [ d -> d != year ] pending
    set n-secondhand n-secondhand + due
    repeat due [ decide ]
  ]
  ask consumers [
    if age >= interval [ replace-phone ]  ;; overdue phones are replaced in the first year
    set age age + 1
  ]
  set y-store n-store - s0
  set y-return n-return - r0
  set y-give n-give - g0
  set y-sell n-sell - x0
  run-processor
  set year year + 1
  tick
end

to replace-phone  ;; each replaced phone is counted exactly once
  set age 0
  set n-replace n-replace + 1
  decide
end

to decide  ;; one end-of-use decision for one phone
  let u random-float 1
  let pr p-return + delta * (1 - p-return)  ;; external incentive assumption; delta = 0 is no incentive
  let keep-share 1 - delta
  ifelse u < pr [ set behavior "return" set color green
    set n-return n-return + 1
    let kg phone-mass-g / 1000 * agent-weight
    ask min-one-of ccs [ distance myself ] [ set stock-kg stock-kg + kg ]
    set kg-collected kg-collected + kg
  ] [ ifelse u < pr + p-give * keep-share [ set behavior "give" set color blue set n-give n-give + 1 give-phone ]
    [ ifelse u < pr + (p-give + p-sell) * keep-share [ set behavior "sell" set color red set n-sell n-sell + 1 ]
      [ set behavior "store" set color grey set n-store n-store + 1 ] ] ]
end

to give-phone  ;; recipient uses the phone as a second phone for second-life years
  if second-life < 1 [ stop ]
  let nb other consumers in-radius radius
  if any? nb [
    let due year + second-life
    ask one-of nb [ set pending lput due pending ]
  ]
end

to run-processor  ;; annual accounting; inventory carries over below the threshold
  let collected-now sum [stock-kg] of ccs - inventory-kg
  set inventory-kg sum [stock-kg] of ccs
  let batch 0
  if inventory-kg >= threshold-kg [
    set batch inventory-kg
    ask ccs [ set stock-kg 0 ]
    set inventory-kg 0
    set kg-processed kg-processed + batch
    if first-processing-year = 0 [ set first-processing-year year ]
  ]
  let income batch * revenue-per-kg
  let cost fixed-cost + batch * process-cost-per-kg + collected-now * purchase-cost-per-kg
  set revenue revenue + income
  set total-cost total-cost + cost
  set net-profit revenue - total-cost
  if net-profit > 0 and breakeven-year = 0 [ set breakeven-year year ]
end
@#$#@#$#@
GRAPHICS-WINDOW
210
10
699
404
-1
-1
1.2
1
10
1
1
1
0
0
0
1
-200
200
-160
160
1
1
1
years
30.0

INPUTBOX
720
10
880
65
gamma-base
1
1
0
Number

INPUTBOX
720
65
880
120
gamma
1
1
0
Number

INPUTBOX
720
120
880
175
radius
8
1
0
Number

INPUTBOX
720
175
880
230
second-life
2
1
0
Number

PLOT
210
585
480
805
Decisions per year
year
agents
2024.0
2043.0
0.0
10.0
true
true
"" ""
PENS
"store" 1.0 0 -7500403 true "" "if ticks > 0 [ plotxy (year - 1) y-store ]"
"return" 1.0 0 -10899396 true "" "if ticks > 0 [ plotxy (year - 1) y-return ]"
"give" 1.0 0 -13345367 true "" "if ticks > 0 [ plotxy (year - 1) y-give ]"
"sell" 1.0 0 -2674135 true "" "if ticks > 0 [ plotxy (year - 1) y-sell ]"

PLOT
490
585
760
805
Agents by latest behaviour
ticks
agents
0.0
20.0
0.0
10.0
true
true
"" ""
PENS
"store" 1.0 0 -7500403 true "" "plot count consumers with [behavior = \"store\"]"
"return" 1.0 0 -10899396 true "" "plot count consumers with [behavior = \"return\"]"
"give" 1.0 0 -13345367 true "" "plot count consumers with [behavior = \"give\"]"
"sell" 1.0 0 -2674135 true "" "plot count consumers with [behavior = \"sell\"]"

PLOT
890
10
1240
210
Material per year
year
tonnes
2024.0
2043.0
0.0
10.0
true
true
"" ""
PENS
"collected" 1.0 0 -10899396 true "" "if ticks > 0 [ plotxy (year - 1) y-return * phone-mass-g * agent-weight / 1000000 ]"
"threshold" 1.0 0 -2674135 true "" "if ticks > 0 [ plotxy (year - 1) threshold-kg / 1000 ]"

PLOT
890
220
1240
420
Cumulative material
year
tonnes
2024.0
2043.0
0.0
10.0
true
true
"" ""
PENS
"collected" 1.0 0 -10899396 true "" "if ticks > 0 [ plotxy (year - 1) kg-collected / 1000 ]"
"processed" 1.0 0 -13345367 true "" "if ticks > 0 [ plotxy (year - 1) kg-processed / 1000 ]"

PLOT
890
430
1240
630
Cumulative net profit
year
IDR billion
2024.0
2043.0
0.0
10.0
true
true
"" ""
PENS
"profit" 1.0 0 -16777216 true "" "if ticks > 0 [ plotxy (year - 1) net-profit / 1000000000 ]"
"zero" 1.0 0 -7500403 true "" "if ticks > 0 [ plotxy (year - 1) 0 ]"

INPUTBOX
720
230
880
285
delta
0
1
0
Number

INPUTBOX
720
290
880
345
knowledge-boost
0
1
0
Number

INPUTBOX
720
345
880
400
add-cc
0
1
0
Number

INPUTBOX
720
400
880
455
access-boost
1
1
0
Number

INPUTBOX
720
455
880
510
access-radius
8
1
0
Number

BUTTON
10
10
195
43
NIL
setup
NIL
1
T
OBSERVER
NIL
NIL
NIL
NIL
1

BUTTON
10
45
195
78
NIL
go
T
1
T
OBSERVER
NIL
NIL
NIL
NIL
1

INPUTBOX
10
85
195
140
seed
1
1
0
Number

INPUTBOX
10
140
195
195
start-year
2024
1
0
Number

INPUTBOX
10
195
195
250
horizon
20
1
0
Number

INPUTBOX
10
250
195
305
agent-weight
7075.38
1
0
Number

INPUTBOX
10
305
195
360
phone-mass-g
125
1
0
Number

INPUTBOX
10
360
195
415
threshold-kg
1000
1
0
Number

INPUTBOX
10
415
195
470
revenue-per-kg
120022
1
0
Number

INPUTBOX
10
470
195
525
process-cost-per-kg
54360
1
0
Number

INPUTBOX
10
525
195
580
purchase-cost-per-kg
13233
1
0
Number

INPUTBOX
10
580
195
635
fixed-cost
30000000
1
0
Number

MONITOR
210
415
330
460
year
year
3
1
11

MONITOR
335
415
455
460
n-replace
n-replace
3
1
11

MONITOR
460
415
580
460
n-return
n-return
3
1
11

MONITOR
585
415
705
460
n-store
n-store
3
1
11

MONITOR
210
470
330
515
n-give
n-give
3
1
11

MONITOR
335
470
455
515
n-sell
n-sell
3
1
11

MONITOR
460
470
580
515
kg-collected
kg-collected
3
1
11

MONITOR
585
470
705
515
inventory-kg
inventory-kg
3
1
11

MONITOR
210
525
330
570
kg-processed
kg-processed
3
1
11

MONITOR
335
525
455
570
net-profit
net-profit
3
1
11

MONITOR
460
525
580
570
first-processing-year
first-processing-year
3
1
11

MONITOR
585
525
705
570
breakeven-year
breakeven-year
3
1
11

CHOOSER
10
700
190
745
adopter-case
adopter-case
"main" "rogers" "shorter" "longer"
0

CHOOSER
10
750
190
795
scenario
scenario
"manual" "baseline" "knowledge" "accessibility" "incentive" "wom" "combined"
0

@#$#@#$#@
## Baseline model
MNL-based choice (reference = store). One tick = one year. Scenarios are not yet included.
Economic inputs are provisional and must be verified.
@#$#@#$#@
default
true
0
Polygon -7500403 true true 150 5 40 250 150 205 260 250

airplane
true
0
Polygon -7500403 true true 150 0 135 15 120 60 120 105 15 165 15 195 120 180 135 240 105 270 120 285 150 270 180 285 210 270 165 240 180 180 285 195 285 165 180 105 180 60 165 15

arrow
true
0
Polygon -7500403 true true 150 0 0 150 105 150 105 293 195 293 195 150 300 150

box
false
0
Polygon -7500403 true true 150 285 285 225 285 75 150 135
Polygon -7500403 true true 150 135 15 75 150 15 285 75
Polygon -7500403 true true 15 75 15 225 150 285 150 135
Line -16777216 false 150 285 150 135
Line -16777216 false 150 135 15 75
Line -16777216 false 150 135 285 75

bug
true
0
Circle -7500403 true true 96 182 108
Circle -7500403 true true 110 127 80
Circle -7500403 true true 110 75 80
Line -7500403 true 150 100 80 30
Line -7500403 true 150 100 220 30

butterfly
true
0
Polygon -7500403 true true 150 165 209 199 225 225 225 255 195 270 165 255 150 240
Polygon -7500403 true true 150 165 89 198 75 225 75 255 105 270 135 255 150 240
Polygon -7500403 true true 139 148 100 105 55 90 25 90 10 105 10 135 25 180 40 195 85 194 139 163
Polygon -7500403 true true 162 150 200 105 245 90 275 90 290 105 290 135 275 180 260 195 215 195 162 165
Polygon -16777216 true false 150 255 135 225 120 150 135 120 150 105 165 120 180 150 165 225
Circle -16777216 true false 135 90 30
Line -16777216 false 150 105 195 60
Line -16777216 false 150 105 105 60

car
false
0
Polygon -7500403 true true 300 180 279 164 261 144 240 135 226 132 213 106 203 84 185 63 159 50 135 50 75 60 0 150 0 165 0 225 300 225 300 180
Circle -16777216 true false 180 180 90
Circle -16777216 true false 30 180 90
Polygon -16777216 true false 162 80 132 78 134 135 209 135 194 105 189 96 180 89
Circle -7500403 true true 47 195 58
Circle -7500403 true true 195 195 58

circle
false
0
Circle -7500403 true true 0 0 300

circle 2
false
0
Circle -7500403 true true 0 0 300
Circle -16777216 true false 30 30 240

cow
false
0
Polygon -7500403 true true 200 193 197 249 179 249 177 196 166 187 140 189 93 191 78 179 72 211 49 209 48 181 37 149 25 120 25 89 45 72 103 84 179 75 198 76 252 64 272 81 293 103 285 121 255 121 242 118 224 167
Polygon -7500403 true true 73 210 86 251 62 249 48 208
Polygon -7500403 true true 25 114 16 195 9 204 23 213 25 200 39 123

cylinder
false
0
Circle -7500403 true true 0 0 300

dot
false
0
Circle -7500403 true true 90 90 120

face happy
false
0
Circle -7500403 true true 8 8 285
Circle -16777216 true false 60 75 60
Circle -16777216 true false 180 75 60
Polygon -16777216 true false 150 255 90 239 62 213 47 191 67 179 90 203 109 218 150 225 192 218 210 203 227 181 251 194 236 217 212 240

face neutral
false
0
Circle -7500403 true true 8 7 285
Circle -16777216 true false 60 75 60
Circle -16777216 true false 180 75 60
Rectangle -16777216 true false 60 195 240 225

face sad
false
0
Circle -7500403 true true 8 8 285
Circle -16777216 true false 60 75 60
Circle -16777216 true false 180 75 60
Polygon -16777216 true false 150 168 90 184 62 210 47 232 67 244 90 220 109 205 150 198 192 205 210 220 227 242 251 229 236 206 212 183

fish
false
0
Polygon -1 true false 44 131 21 87 15 86 0 120 15 150 0 180 13 214 20 212 45 166
Polygon -1 true false 135 195 119 235 95 218 76 210 46 204 60 165
Polygon -1 true false 75 45 83 77 71 103 86 114 166 78 135 60
Polygon -7500403 true true 30 136 151 77 226 81 280 119 292 146 292 160 287 170 270 195 195 210 151 212 30 166
Circle -16777216 true false 215 106 30

flag
false
0
Rectangle -7500403 true true 60 15 75 300
Polygon -7500403 true true 90 150 270 90 90 30
Line -7500403 true 75 135 90 135
Line -7500403 true 75 45 90 45

flower
false
0
Polygon -10899396 true false 135 120 165 165 180 210 180 240 150 300 165 300 195 240 195 195 165 135
Circle -7500403 true true 85 132 38
Circle -7500403 true true 130 147 38
Circle -7500403 true true 192 85 38
Circle -7500403 true true 85 40 38
Circle -7500403 true true 177 40 38
Circle -7500403 true true 177 132 38
Circle -7500403 true true 70 85 38
Circle -7500403 true true 130 25 38
Circle -7500403 true true 96 51 108
Circle -16777216 true false 113 68 74
Polygon -10899396 true false 189 233 219 188 249 173 279 188 234 218
Polygon -10899396 true false 180 255 150 210 105 210 75 240 135 240

house
false
0
Rectangle -7500403 true true 45 120 255 285
Rectangle -16777216 true false 120 210 180 285
Polygon -7500403 true true 15 120 150 15 285 120
Line -16777216 false 30 120 270 120

leaf
false
0
Polygon -7500403 true true 150 210 135 195 120 210 60 210 30 195 60 180 60 165 15 135 30 120 15 105 40 104 45 90 60 90 90 105 105 120 120 120 105 60 120 60 135 30 150 15 165 30 180 60 195 60 180 120 195 120 210 105 240 90 255 90 263 104 285 105 270 120 285 135 240 165 240 180 270 195 240 210 180 210 165 195
Polygon -7500403 true true 135 195 135 240 120 255 105 255 105 285 135 285 165 240 165 195

line
true
0
Line -7500403 true 150 0 150 300

line half
true
0
Line -7500403 true 150 0 150 150

pentagon
false
0
Polygon -7500403 true true 150 15 15 120 60 285 240 285 285 120

person
false
0
Circle -7500403 true true 110 5 80
Polygon -7500403 true true 105 90 120 195 90 285 105 300 135 300 150 225 165 300 195 300 210 285 180 195 195 90
Rectangle -7500403 true true 127 79 172 94
Polygon -7500403 true true 195 90 240 150 225 180 165 105
Polygon -7500403 true true 105 90 60 150 75 180 135 105

plant
false
0
Rectangle -7500403 true true 135 90 165 300
Polygon -7500403 true true 135 255 90 210 45 195 75 255 135 285
Polygon -7500403 true true 165 255 210 210 255 195 225 255 165 285
Polygon -7500403 true true 135 180 90 135 45 120 75 180 135 210
Polygon -7500403 true true 165 180 165 210 225 180 255 120 210 135
Polygon -7500403 true true 135 105 90 60 45 45 75 105 135 135
Polygon -7500403 true true 165 105 165 135 225 105 255 45 210 60
Polygon -7500403 true true 135 90 120 45 150 15 180 45 165 90

sheep
false
15
Circle -1 true true 203 65 88
Circle -1 true true 70 65 162
Circle -1 true true 150 105 120
Polygon -7500403 true false 218 120 240 165 255 165 278 120
Circle -7500403 true false 214 72 67
Rectangle -1 true true 164 223 179 298
Polygon -1 true true 45 285 30 285 30 240 15 195 45 210
Circle -1 true true 3 83 150
Rectangle -1 true true 65 221 80 296
Polygon -1 true true 195 285 210 285 210 240 240 210 195 210
Polygon -7500403 true false 276 85 285 105 302 99 294 83
Polygon -7500403 true false 219 85 210 105 193 99 201 83

square
false
0
Rectangle -7500403 true true 30 30 270 270

square 2
false
0
Rectangle -7500403 true true 30 30 270 270
Rectangle -16777216 true false 60 60 240 240

star
false
0
Polygon -7500403 true true 151 1 185 108 298 108 207 175 242 282 151 216 59 282 94 175 3 108 116 108

target
false
0
Circle -7500403 true true 0 0 300
Circle -16777216 true false 30 30 240
Circle -7500403 true true 60 60 180
Circle -16777216 true false 90 90 120
Circle -7500403 true true 120 120 60

tree
false
0
Circle -7500403 true true 118 3 94
Rectangle -6459832 true false 120 195 180 300
Circle -7500403 true true 65 21 108
Circle -7500403 true true 116 41 127
Circle -7500403 true true 45 90 120
Circle -7500403 true true 104 74 152

triangle
false
0
Polygon -7500403 true true 150 30 15 255 285 255

triangle 2
false
0
Polygon -7500403 true true 150 30 15 255 285 255
Polygon -16777216 true false 151 99 225 223 75 224

truck
false
0
Rectangle -7500403 true true 4 45 195 187
Polygon -7500403 true true 296 193 296 150 259 134 244 104 208 104 207 194
Rectangle -1 true false 195 60 195 105
Polygon -16777216 true false 238 112 252 141 219 141 218 112
Circle -16777216 true false 234 174 42
Rectangle -7500403 true true 181 185 214 194
Circle -16777216 true false 144 174 42
Circle -16777216 true false 24 174 42
Circle -7500403 false true 24 174 42
Circle -7500403 false true 144 174 42
Circle -7500403 false true 234 174 42

turtle
true
0
Polygon -10899396 true false 215 204 240 233 246 254 228 266 215 252 193 210
Polygon -10899396 true false 195 90 225 75 245 75 260 89 269 108 261 124 240 105 225 105 210 105
Polygon -10899396 true false 105 90 75 75 55 75 40 89 31 108 39 124 60 105 75 105 90 105
Polygon -10899396 true false 132 85 134 64 107 51 108 17 150 2 192 18 192 52 169 65 172 87
Polygon -10899396 true false 85 204 60 233 54 254 72 266 85 252 107 210
Polygon -7500403 true true 119 75 179 75 209 101 224 135 220 225 175 261 128 261 81 224 74 135 88 99

wheel
false
0
Circle -7500403 true true 3 3 294
Circle -16777216 true false 30 30 240
Line -7500403 true 150 285 150 15
Line -7500403 true 15 150 285 150
Circle -7500403 true true 120 120 60
Line -7500403 true 216 40 79 269
Line -7500403 true 40 84 269 221
Line -7500403 true 40 216 269 79
Line -7500403 true 84 40 221 269

wolf
false
0
Polygon -16777216 true false 253 133 245 131 245 133
Polygon -7500403 true true 2 194 13 197 30 191 38 193 38 205 20 226 20 257 27 265 38 266 40 260 31 253 31 230 60 206 68 198 75 209 66 228 65 243 82 261 84 268 100 267 103 261 77 239 79 231 100 207 98 196 119 201 143 202 160 195 166 210 172 213 173 238 167 251 160 248 154 265 169 264 178 247 186 240 198 260 200 271 217 271 219 262 207 258 195 230 192 198 210 184 227 164 242 144 259 145 284 151 277 141 293 140 299 134 297 127 273 119 270 105
Polygon -7500403 true true -1 195 14 180 36 166 40 153 53 140 82 131 134 133 159 126 188 115 227 108 236 102 238 98 268 86 269 92 281 87 269 103 269 113

x
false
0
Polygon -7500403 true true 270 75 225 30 30 225 75 270
Polygon -7500403 true true 30 75 75 30 270 225 225 270
@#$#@#$#@
NetLogo 6.3.0
@#$#@#$#@
@#$#@#$#@
@#$#@#$#@
<experiments>
  <experiment name="baseline_100" repetitions="1" runMetricsEveryStep="true">
    <setup>setup</setup>
    <go>go</go>
    <timeLimit steps="20"/>
    <metric>n-replace</metric>
    <metric>n-return</metric>
    <metric>n-store</metric>
    <metric>n-give</metric>
    <metric>n-sell</metric>
    <metric>y-store</metric>
    <metric>y-return</metric>
    <metric>y-give</metric>
    <metric>y-sell</metric>
    <metric>kg-collected</metric>
    <metric>kg-processed</metric>
    <metric>net-profit</metric>
    <metric>first-processing-year</metric>
    <metric>breakeven-year</metric>
    <steppedValueSet variable="seed" first="1" step="1" last="100"/>
    <enumeratedValueSet variable="delta">
      <value value="0"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="gamma">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="gamma-base">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="radius">
      <value value="8"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="horizon">
      <value value="20"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="second-life">
      <value value="2"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="agent-weight">
      <value value="7075.38"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="revenue-per-kg">
      <value value="120022"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="purchase-cost-per-kg">
      <value value="13233"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="knowledge-boost">
      <value value="0"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="add-cc">
      <value value="0"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="access-boost">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="access-radius">
      <value value="8"/>
    </enumeratedValueSet>
  </experiment>
  <experiment name="incentive" repetitions="1" runMetricsEveryStep="true">
    <setup>setup</setup>
    <go>go</go>
    <timeLimit steps="20"/>
    <metric>n-replace</metric>
    <metric>n-return</metric>
    <metric>n-store</metric>
    <metric>n-give</metric>
    <metric>n-sell</metric>
    <metric>y-store</metric>
    <metric>y-return</metric>
    <metric>y-give</metric>
    <metric>y-sell</metric>
    <metric>kg-collected</metric>
    <metric>kg-processed</metric>
    <metric>net-profit</metric>
    <metric>first-processing-year</metric>
    <metric>breakeven-year</metric>
    <steppedValueSet variable="seed" first="1" step="1" last="100"/>
    <enumeratedValueSet variable="delta">
      <value value="0.05"/>
      <value value="0.1"/>
      <value value="0.2"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="gamma">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="gamma-base">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="radius">
      <value value="8"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="horizon">
      <value value="20"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="second-life">
      <value value="2"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="agent-weight">
      <value value="7075.38"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="revenue-per-kg">
      <value value="120022"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="purchase-cost-per-kg">
      <value value="13233"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="knowledge-boost">
      <value value="0"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="add-cc">
      <value value="0"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="access-boost">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="access-radius">
      <value value="8"/>
    </enumeratedValueSet>
  </experiment>
  <experiment name="wom" repetitions="1" runMetricsEveryStep="true">
    <setup>setup</setup>
    <go>go</go>
    <timeLimit steps="20"/>
    <metric>n-replace</metric>
    <metric>n-return</metric>
    <metric>n-store</metric>
    <metric>n-give</metric>
    <metric>n-sell</metric>
    <metric>y-store</metric>
    <metric>y-return</metric>
    <metric>y-give</metric>
    <metric>y-sell</metric>
    <metric>kg-collected</metric>
    <metric>kg-processed</metric>
    <metric>net-profit</metric>
    <metric>first-processing-year</metric>
    <metric>breakeven-year</metric>
    <steppedValueSet variable="seed" first="1" step="1" last="100"/>
    <enumeratedValueSet variable="delta">
      <value value="0"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="gamma">
      <value value="2"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="gamma-base">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="radius">
      <value value="8"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="horizon">
      <value value="20"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="second-life">
      <value value="2"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="agent-weight">
      <value value="7075.38"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="revenue-per-kg">
      <value value="120022"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="purchase-cost-per-kg">
      <value value="13233"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="knowledge-boost">
      <value value="0"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="add-cc">
      <value value="0"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="access-boost">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="access-radius">
      <value value="8"/>
    </enumeratedValueSet>
  </experiment>
  <experiment name="combined" repetitions="1" runMetricsEveryStep="true">
    <setup>setup</setup>
    <go>go</go>
    <timeLimit steps="20"/>
    <metric>n-replace</metric>
    <metric>n-return</metric>
    <metric>n-store</metric>
    <metric>n-give</metric>
    <metric>n-sell</metric>
    <metric>y-store</metric>
    <metric>y-return</metric>
    <metric>y-give</metric>
    <metric>y-sell</metric>
    <metric>kg-collected</metric>
    <metric>kg-processed</metric>
    <metric>net-profit</metric>
    <metric>first-processing-year</metric>
    <metric>breakeven-year</metric>
    <steppedValueSet variable="seed" first="1" step="1" last="100"/>
    <enumeratedValueSet variable="delta">
      <value value="0.05"/>
      <value value="0.1"/>
      <value value="0.2"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="gamma">
      <value value="2"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="gamma-base">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="radius">
      <value value="8"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="horizon">
      <value value="20"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="second-life">
      <value value="2"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="agent-weight">
      <value value="7075.38"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="revenue-per-kg">
      <value value="120022"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="purchase-cost-per-kg">
      <value value="13233"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="knowledge-boost">
      <value value="0"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="add-cc">
      <value value="0"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="access-boost">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="access-radius">
      <value value="8"/>
    </enumeratedValueSet>
  </experiment>
  <experiment name="knowledge" repetitions="1" runMetricsEveryStep="true">
    <setup>setup</setup>
    <go>go</go>
    <timeLimit steps="20"/>
    <metric>n-replace</metric>
    <metric>n-return</metric>
    <metric>n-store</metric>
    <metric>n-give</metric>
    <metric>n-sell</metric>
    <metric>y-store</metric>
    <metric>y-return</metric>
    <metric>y-give</metric>
    <metric>y-sell</metric>
    <metric>kg-collected</metric>
    <metric>kg-processed</metric>
    <metric>net-profit</metric>
    <metric>first-processing-year</metric>
    <metric>breakeven-year</metric>
    <steppedValueSet variable="seed" first="1" step="1" last="100"/>
    <enumeratedValueSet variable="delta">
      <value value="0"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="gamma">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="gamma-base">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="radius">
      <value value="8"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="horizon">
      <value value="20"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="second-life">
      <value value="2"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="agent-weight">
      <value value="7075.38"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="revenue-per-kg">
      <value value="120022"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="purchase-cost-per-kg">
      <value value="13233"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="knowledge-boost">
      <value value="0.5"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="add-cc">
      <value value="0"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="access-boost">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="access-radius">
      <value value="8"/>
    </enumeratedValueSet>
  </experiment>
  <experiment name="accessibility" repetitions="1" runMetricsEveryStep="true">
    <setup>setup</setup>
    <go>go</go>
    <timeLimit steps="20"/>
    <metric>n-replace</metric>
    <metric>n-return</metric>
    <metric>n-store</metric>
    <metric>n-give</metric>
    <metric>n-sell</metric>
    <metric>y-store</metric>
    <metric>y-return</metric>
    <metric>y-give</metric>
    <metric>y-sell</metric>
    <metric>kg-collected</metric>
    <metric>kg-processed</metric>
    <metric>net-profit</metric>
    <metric>first-processing-year</metric>
    <metric>breakeven-year</metric>
    <steppedValueSet variable="seed" first="1" step="1" last="100"/>
    <enumeratedValueSet variable="delta">
      <value value="0"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="gamma">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="gamma-base">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="radius">
      <value value="8"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="horizon">
      <value value="20"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="second-life">
      <value value="2"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="agent-weight">
      <value value="7075.38"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="revenue-per-kg">
      <value value="120022"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="purchase-cost-per-kg">
      <value value="13233"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="knowledge-boost">
      <value value="0"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="add-cc">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="access-boost">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="access-radius">
      <value value="8"/>
    </enumeratedValueSet>
  </experiment>
  <experiment name="sens_gamma" repetitions="1" runMetricsEveryStep="false">
    <setup>setup</setup>
    <go>go</go>
    <timeLimit steps="20"/>
    <metric>n-return</metric>
    <metric>n-store</metric>
    <metric>n-give</metric>
    <metric>n-sell</metric>
    <metric>kg-collected</metric>
    <metric>kg-processed</metric>
    <metric>net-profit</metric>
    <metric>first-processing-year</metric>
    <steppedValueSet variable="seed" first="1" step="1" last="100"/>
    <enumeratedValueSet variable="delta">
      <value value="0"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="gamma">
      <value value="0"/>
      <value value="0.5"/>
      <value value="2"/>
      <value value="3"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="gamma-base">
      <value value="-1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="radius">
      <value value="8"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="horizon">
      <value value="20"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="second-life">
      <value value="2"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="agent-weight">
      <value value="7075.38"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="revenue-per-kg">
      <value value="120022"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="purchase-cost-per-kg">
      <value value="13233"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="knowledge-boost">
      <value value="0"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="add-cc">
      <value value="0"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="access-boost">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="access-radius">
      <value value="8"/>
    </enumeratedValueSet>
  </experiment>
  <experiment name="sens_radius" repetitions="1" runMetricsEveryStep="false">
    <setup>setup</setup>
    <go>go</go>
    <timeLimit steps="20"/>
    <metric>n-return</metric>
    <metric>n-store</metric>
    <metric>n-give</metric>
    <metric>n-sell</metric>
    <metric>kg-collected</metric>
    <metric>kg-processed</metric>
    <metric>net-profit</metric>
    <metric>first-processing-year</metric>
    <steppedValueSet variable="seed" first="1" step="1" last="100"/>
    <enumeratedValueSet variable="delta">
      <value value="0"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="gamma">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="gamma-base">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="radius">
      <value value="4"/>
      <value value="12"/>
      <value value="20"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="horizon">
      <value value="20"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="second-life">
      <value value="2"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="agent-weight">
      <value value="7075.38"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="revenue-per-kg">
      <value value="120022"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="purchase-cost-per-kg">
      <value value="13233"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="knowledge-boost">
      <value value="0"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="add-cc">
      <value value="0"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="access-boost">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="access-radius">
      <value value="8"/>
    </enumeratedValueSet>
  </experiment>
  <experiment name="sens_secondlife" repetitions="1" runMetricsEveryStep="false">
    <setup>setup</setup>
    <go>go</go>
    <timeLimit steps="20"/>
    <metric>n-return</metric>
    <metric>n-store</metric>
    <metric>n-give</metric>
    <metric>n-sell</metric>
    <metric>kg-collected</metric>
    <metric>kg-processed</metric>
    <metric>net-profit</metric>
    <metric>first-processing-year</metric>
    <steppedValueSet variable="seed" first="1" step="1" last="100"/>
    <enumeratedValueSet variable="delta">
      <value value="0"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="gamma">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="gamma-base">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="radius">
      <value value="8"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="horizon">
      <value value="20"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="second-life">
      <value value="0"/>
      <value value="1"/>
      <value value="3"/>
      <value value="4"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="agent-weight">
      <value value="7075.38"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="revenue-per-kg">
      <value value="120022"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="purchase-cost-per-kg">
      <value value="13233"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="knowledge-boost">
      <value value="0"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="add-cc">
      <value value="0"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="access-boost">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="access-radius">
      <value value="8"/>
    </enumeratedValueSet>
  </experiment>
  <experiment name="sens_knowledge" repetitions="1" runMetricsEveryStep="false">
    <setup>setup</setup>
    <go>go</go>
    <timeLimit steps="20"/>
    <metric>n-return</metric>
    <metric>n-store</metric>
    <metric>n-give</metric>
    <metric>n-sell</metric>
    <metric>kg-collected</metric>
    <metric>kg-processed</metric>
    <metric>net-profit</metric>
    <metric>first-processing-year</metric>
    <steppedValueSet variable="seed" first="1" step="1" last="100"/>
    <enumeratedValueSet variable="delta">
      <value value="0"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="gamma">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="gamma-base">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="radius">
      <value value="8"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="horizon">
      <value value="20"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="second-life">
      <value value="2"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="agent-weight">
      <value value="7075.38"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="revenue-per-kg">
      <value value="120022"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="purchase-cost-per-kg">
      <value value="13233"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="knowledge-boost">
      <value value="0.25"/>
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="add-cc">
      <value value="0"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="access-boost">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="access-radius">
      <value value="8"/>
    </enumeratedValueSet>
  </experiment>
  <experiment name="sens_access_boost" repetitions="1" runMetricsEveryStep="false">
    <setup>setup</setup>
    <go>go</go>
    <timeLimit steps="20"/>
    <metric>n-return</metric>
    <metric>n-store</metric>
    <metric>n-give</metric>
    <metric>n-sell</metric>
    <metric>kg-collected</metric>
    <metric>kg-processed</metric>
    <metric>net-profit</metric>
    <metric>first-processing-year</metric>
    <steppedValueSet variable="seed" first="1" step="1" last="100"/>
    <enumeratedValueSet variable="delta">
      <value value="0"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="gamma">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="gamma-base">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="radius">
      <value value="8"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="horizon">
      <value value="20"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="second-life">
      <value value="2"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="agent-weight">
      <value value="7075.38"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="revenue-per-kg">
      <value value="120022"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="purchase-cost-per-kg">
      <value value="13233"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="knowledge-boost">
      <value value="0"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="add-cc">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="access-boost">
      <value value="0.5"/>
      <value value="1.5"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="access-radius">
      <value value="8"/>
    </enumeratedValueSet>
  </experiment>
  <experiment name="sens_access_radius" repetitions="1" runMetricsEveryStep="false">
    <setup>setup</setup>
    <go>go</go>
    <timeLimit steps="20"/>
    <metric>n-return</metric>
    <metric>n-store</metric>
    <metric>n-give</metric>
    <metric>n-sell</metric>
    <metric>kg-collected</metric>
    <metric>kg-processed</metric>
    <metric>net-profit</metric>
    <metric>first-processing-year</metric>
    <steppedValueSet variable="seed" first="1" step="1" last="100"/>
    <enumeratedValueSet variable="delta">
      <value value="0"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="gamma">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="gamma-base">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="radius">
      <value value="8"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="horizon">
      <value value="20"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="second-life">
      <value value="2"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="agent-weight">
      <value value="7075.38"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="revenue-per-kg">
      <value value="120022"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="purchase-cost-per-kg">
      <value value="13233"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="knowledge-boost">
      <value value="0"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="add-cc">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="access-boost">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="access-radius">
      <value value="40"/>
    </enumeratedValueSet>
  </experiment>
  <experiment name="sens_wom" repetitions="1" runMetricsEveryStep="false">
    <setup>setup</setup>
    <go>go</go>
    <timeLimit steps="20"/>
    <metric>n-return</metric>
    <metric>n-store</metric>
    <metric>n-give</metric>
    <metric>n-sell</metric>
    <metric>kg-collected</metric>
    <metric>kg-processed</metric>
    <metric>net-profit</metric>
    <metric>first-processing-year</metric>
    <steppedValueSet variable="seed" first="1" step="1" last="100"/>
    <enumeratedValueSet variable="delta">
      <value value="0"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="gamma">
      <value value="1.5"/>
      <value value="3"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="gamma-base">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="radius">
      <value value="8"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="horizon">
      <value value="20"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="second-life">
      <value value="2"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="agent-weight">
      <value value="7075.38"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="revenue-per-kg">
      <value value="120022"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="purchase-cost-per-kg">
      <value value="13233"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="knowledge-boost">
      <value value="0"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="add-cc">
      <value value="0"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="access-boost">
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="access-radius">
      <value value="8"/>
    </enumeratedValueSet>
  </experiment>
<experiment name="robustness_adopter" repetitions="1" runMetricsEveryStep="false">
    <setup>setup</setup>
    <go>go</go>
    <timeLimit steps="20"/>
    <metric>n-return</metric>
    <metric>n-store</metric>
    <metric>n-give</metric>
    <metric>n-sell</metric>
    <metric>kg-collected</metric>
    <metric>kg-processed</metric>
    <metric>net-profit</metric>
    <metric>first-processing-year</metric>
    <steppedValueSet variable="seed" first="1" step="1" last="100"/>
    <enumeratedValueSet variable="horizon">
      <value value="20"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="agent-weight">
      <value value="7075.38"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="revenue-per-kg">
      <value value="120022"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="purchase-cost-per-kg">
      <value value="13233"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="adopter-case">
      <value value="&quot;main&quot;"/>
      <value value="&quot;rogers&quot;"/>
      <value value="&quot;shorter&quot;"/>
      <value value="&quot;longer&quot;"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="scenario">
      <value value="&quot;baseline&quot;"/>
      <value value="&quot;knowledge&quot;"/>
      <value value="&quot;accessibility&quot;"/>
      <value value="&quot;incentive&quot;"/>
      <value value="&quot;wom&quot;"/>
      <value value="&quot;combined&quot;"/>
    </enumeratedValueSet>
  </experiment>
</experiments>
@#$#@#$#@
@#$#@#$#@
default
0.0
-0.2 0 0.0 1.0
0.0 1 1.0 0.0
0.2 0 0.0 1.0
link direction
true
0
Line -7500403 true 150 150 90 180
Line -7500403 true 150 150 210 180
@#$#@#$#@
0
@#$#@#$#@
