# Conclusion: Git SHA-256 versus SHA-1 repository initialization

## Outcome

The controlled experiment completed successfully on September 28, 2026. All
four private repositories were initialized by GitHub with SHA-1 object IDs:

| Sequence | Condition | Replicate | Initial files | Object-ID length | Clone format |
|---:|---|---|---|---:|---|
| 1 | README only | A | `README.md` | 40 | `sha1` |
| 2 | README plus MIT license | A | `LICENSE`, `README.md` | 40 | `sha1` |
| 3 | README plus MIT license | B | `LICENSE`, `README.md` | 40 | `sha1` |
| 4 | README only | B | `README.md` | 40 | `sha1` |

For every repository:

- the default-branch API returned a 40-character object ID;
- a fresh clone reported `sha1` from
  `git rev-parse --show-object-format`;
- the API and cloned `HEAD` object IDs were identical; and
- `git cat-file -t HEAD` reported `commit`.

## Repositories and request IDs

| Sequence | Repository | GitHub request ID |
|---:|---|---|
| 1 | `edburns/dd-3070264-object-format-20260928-122443-1-readme-only-a` | `D5F6:34B31A:72F00AE:17C361C0:6ABA5C8B` |
| 2 | `edburns/dd-3070264-object-format-20260928-122443-2-readme-plus-mit-a` | `BAB2:3246EB:44C85E4:E3927D7:6ABA5C92` |
| 3 | `edburns/dd-3070264-object-format-20260928-122443-3-readme-plus-mit-b` | `A05A:1EDC:6B4F77:164C154:6ABA5C98` |
| 4 | `edburns/dd-3070264-object-format-20260928-122443-4-readme-only-b` | `7C83:AFC68:48A657A:F1CAF6C:6ABA5C9E` |

The repositories are private and were deliberately retained for inspection or
GitHub Support escalation.

## Interpretation

The experiment found **no evidence that adding or omitting
`license_template: "mit"` deterministically selects the Git object format**.
Both README-only requests and both README-plus-license requests produced SHA-1
repositories.

The result matches hypothesis H3 from the experimental plan: the effective
default for all four controlled REST requests was SHA-1. It does not reproduce
the SHA-256 initialization previously observed for
`edburns/dd-3070093-simple-math-win32-x64-02`.

The prior SHA-256 repository therefore remains anomalous relative to the
controlled requests. Plausible explanations include:

1. a transient or staged GitHub rollout that was not active for these four
   requests;
2. a backend cohort or request-routing difference;
3. a repository-creation path different from the controlled
   `POST /user/repos` requests; or
4. another creation-time input that has not yet been identified.

This experiment makes a persistent README-only versus README-plus-license
initializer split unlikely. It cannot disprove a time-limited rollout or
cohort assignment because the sample contains only four repositories created
within approximately 19 seconds from one account and one machine.

## Environment

- Authenticated GitHub account: `edburns`
- GitHub CLI: `2.100.0`
- Git: `2.55.0.windows.3`
- Operating system: Windows NT `10.0.26200.0`
- Local `git init` default object format: `sha1`
- Experiment start: `2026-09-28T12:24:43.3648326Z`
- Experiment completion: `2026-09-28T12:25:08.5853398Z`

## Implications for `simple-math`

The experiment does not weaken the fixture finding. GitHub created and serves
the existing Windows test repository with SHA-256 object IDs, and a fresh clone
correctly reports `sha256`. The fixture's 40-character validation is therefore
not a valid repository-independent invariant.

The fixture should:

1. read `git rev-parse --show-object-format`;
2. accept exactly 40 hexadecimal characters for `sha1` and exactly 64 for
   `sha256`;
3. verify the object with `git rev-parse --verify '<id>^{commit}'`; and
4. refer to a full Git commit object ID rather than a 40-character SHA.

## Recommended follow-up

Open a GitHub Support request if determining the origin of the SHA-256
repository is important. Supply:

- the anomalous repository
  `edburns/dd-3070093-simple-math-win32-x64-02`;
- the four controlled repository URLs and numeric IDs from
  `observations.json`;
- UTC creation times;
- initial object IDs;
- the raw `responses/*.txt` files containing GitHub request IDs;
- the exact `requests/*.json` bodies;
- `experimental-plan.md`; and
- this conclusion.

GitHub Support can correlate request IDs and repository IDs with internal
feature flags, rollout cohorts, and backend routing that are not exposed
through public repository metadata.
