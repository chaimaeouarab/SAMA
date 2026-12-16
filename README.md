# SAMA · سما

**Agricultural advice for Moroccan farmers in Darija, Arabic, French and English.**

A farmer asks **« شنو نزرع هاد العام؟ »** ("What should I plant this year?"). SAMA uses the field location and daily NASA POWER records dating back to 1984 to compare crops and sowing dates. The farmer can read the answer or play it aloud.

[Web app](frontend/) · [Flutter app](lib/) · [API setup](backend/README.md) · [Models and evaluation](ml/README.md) · [Deployment](docs/DEPLOIEMENT.md)

## What farmers can do

| Question | How SAMA helps |
| --- | --- |
| How wet has this season been? | Compare rainfall since 1 October with the historical average for the same period. |
| When should I sow? | Check the usual sowing window and see when a recommendation applies to the next season. |
| How much water should I plan for? | Review estimated crop water needs and the irrigation shortfall in millimetres and cubic metres per hectare. |
| What did I do last season? | Review sowing, irrigation, treatment and harvest records by season, then revisit conversations and replay answers. |

Both interfaces support right-to-left navigation, large labelled controls and adjustable speech speed and volume. Farmers type a question or choose a suggested one. The written answer remains available if speech synthesis is unavailable.

## Architecture

```mermaid
flowchart LR
    W[Angular] --> N[Nginx · HTTPS]
    M[Flutter] --> N
    N --> A[Spring Boot · Java 17]
    A --> P[(PostgreSQL)]
    A --> C[NASA POWER]
    A --> I[FastAPI · Python]
    I --> L[scikit-learn]
    I --> T[Piper speech synthesis]
```

The [Spring Boot API](backend/) authenticates requests with JWT and manages field records, climate updates and conversations. The [Python service](ml/) classifies questions, computes recommendations and generates audio. Piper runs on the server with locally installed voices.

## How to interpret the results

SAMA estimates crop water use with FAO-56 and relates water stress to relative yield with FAO-33. A logistic regression calibrates the crop assessment. The model defines a favourable season as a simulated relative yield of at least 80%. [NASA POWER](https://power.larc.nasa.gov/) provides gridded climate data. Conditions on a particular farm can differ from those of its grid cell.

**These recommendations describe past seasons. They cannot predict the weather or guarantee a harvest.**

In a [test of 100 synthetic questions](ml/rapport/intention_test_final.md), the topic classifier identified 93 topics correctly, requested clarification four times and made three incorrect classifications. It identified 33 of 40 Latin-script Darija questions correctly. Testing with farmers remains necessary. These figures measure question classification, not crop yield accuracy.

## Run and test

1. Start the [FastAPI service](ml/README.md) and install the optional Piper voices.
2. Set up PostgreSQL and start the [Spring Boot API](backend/README.md). Keep credentials outside the repository.
3. Run the client checks from the repository root with Flutter and Node.js installed.

```bash
flutter pub get
flutter analyze
flutter test
cd frontend
npm ci
npm test -- --watch=false
npm run build
```

## Delivery

The [GitLab pipeline](.gitlab-ci.yml) runs on three virtual machines. `gitlab-vm` hosts the repository and schedules jobs. The runner on `build-vm` tests the API, Python service, Angular and Flutter before building the Android APK and release package. A manual job deploys to `prod-vm`. The GitHub repository is maintained separately from the GitLab deployment workflow.

## Project background

SAMA began at NASA Space Apps Challenge 2026 in Meknès, Morocco, for *Field Shift: Adapting Farms with NASA Data*. The original prototype bundled data for selected locations. V4 adds accounts, field-specific climate records, a shared API and multilingual voice output.

**Original team · The Astravia, Euromed University of Fes**  
Hajar Belghali (team leader) · Chaimae Ouarab · Houda Fattouh

The team directed the original design, data selection, testing and review. Development used AI coding assistance, including Claude Code and Codex. AI tools also assisted with draft translations and presentation artwork.

### Resources and licences

- See [model and voice notes](ml/README.md) for training data, attribution and non-commercial use restrictions.
- The original prototype used illustrative crop photographs with unverified licences. Verify rights before reuse.
- Fraunces, DM Sans and Tajawal are bundled locally under the SIL Open Font License. See [web fonts](frontend/public/v4/) and [Flutter assets](assets/design/v2/).
