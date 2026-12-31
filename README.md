# Agent-based model of end-of-use mobile phone flows, Special Region of Yogyakarta



NetLogo model accompanying the manuscript “A Data-Driven Agent-Based Modeling Framework Linking Consumer Decisions to Operational and Economic Performance in Reverse Supply Chains”. It simulates consumers’ decisions to store, return, give away, or sell end-of-use mobile phones over 20 years (2024–2043), and the resulting material flows and processor economics.



## Requirements

NetLogo 6.3.0 (uses the bundled `csv` extension).



## Files

|File|Content|
|-|-|
|`smartphone\_waste\_yogyakarta.nlogo`|Model and BehaviorSpace experiments|
|`all\_outer.png`|Background map (optional)|
|`All\_scenarios\_data.xlsx`|Results of the baseline and intervention scenarios, including yearly values|
|`BehaviorSpace\_Results.xlsx`|Sensitivity and robustness results|

## 

## Data

The agent-level survey data (`agents.csv`, `agents\_rogers.csv`) are not included. They are available from the corresponding author on reasonable request, subject to participant consent. The model needs `agents.csv` (and `agents\_rogers.csv` for the Rogers case) in the same folder.

`agents.csv` columns, in this order: `x`, `y` (grid coordinates); `adopter` (`early-adopters`, `early-majority`, `late-majority`, `laggard`); `KN\_score`, `HE\_score`, `HF\_score`, `HS\_score`, `HJ\_score`, `HM\_score`, `HK\_score`, `HL\_score`, `HI\_score`, `HR\_score`, `HSN\_score` (knowledge, environmental awareness, remaining functionality, sentimental attachment, economic value, altruism, data security, accessibility, incentive, regulatory pressure, subjective norm; 1–4); `observed` (1 return, 2 store, 3 give, 4 sell); `phone\_age` (years).



## Single run

1. Open the model in NetLogo and keep `adopter-case` = `main`.
2. Choose a `scenario` (`baseline`, `knowledge`, `accessibility`, `incentive`, `wom`, `combined`), or `manual` to use the slider values. A chosen scenario overrides the sliders; `incentive` and `combined` use δ = 0.10.
3. Press `setup`, then `go`.



## Batch runs (BehaviorSpace)

Before running any experiment except `robustness\_adopter`, set `scenario` = `manual` and `adopter-case` = `main`. Then choose Tools > BehaviorSpace, select the experiment, and export the output. All experiments use seeds 1–100.



### Baseline and intervention scenarios

|Experiment|Setting|Runs|
|-|-|-|
|`baseline\_100`|δ = 0, γ = 1|100|
|`knowledge`|knowledge score +0.5|100|
|`accessibility`|19 added collection points, score +1|100|
|`incentive`|δ = 0.05, 0.10, 0.20|300|
|`wom`|γ = 2, γ₀ = 1|100|
|`combined`|δ = 0.05, 0.10, 0.20 with γ = 2, γ₀ = 1|300|

### 

### Sensitivity analysis (one parameter at a time)

|Experiment|Values tested|Runs|
|-|-|-|
|`sens\_gamma`|γ = γ₀ = 0, 0.5, 2, 3|400|
|`sens\_radius`|interaction radius 4, 12, 20|300|
|`sens\_secondlife`|second-life years 0, 1, 3, 4|400|
|`sens\_knowledge`|knowledge increment 0.25, 1|200|
|`sens\_access\_boost`|accessibility increment 0.5, 1.5|200|
|`sens\_access\_radius`|access radius 40|100|
|`sens\_wom`|γ = 1.5, 3 with γ₀ = 1|200|

The main values of each parameter are covered by the scenario experiments above.



### Robustness to replacement assumptions

`robustness\_adopter` runs 4 cases (sample mix, Rogers’ distribution, intervals −1 year, intervals +1 year) × 6 scenarios × 100 seeds = 2,400 runs. It sets the two choosers itself.



## Key assumptions

* Incentive: a share δ of non-return decisions shifts to returning; δ is not empirically estimated.
* Knowledge and accessibility scores are changed once, at initialisation.
* Each agent represents 7,075.38 units; each phone weighs 125 g.
* Processor profit assumes full material recovery, is undiscounted, and excludes intervention and transport costs.
* 

## Licence and citation

\[licence] · \[citation and DOI]

