# Controlled experiment: Git SHA-256 versus SHA-1 repository initialization

## Context

The Windows `simple-math` fixture failed after cloning
`edburns/dd-3070093-simple-math-win32-x64-02`. The repository and its new
baseline commit use 64-character SHA-256 object IDs, while the fixture accepts
only 40-character SHA-1 object IDs. Earlier Windows, macOS, and GNU/Linux
fixture repositories used SHA-1.

The observed repositories were not initialized identically:

- The SHA-256 repository initially contained only `README.md`.
- The contemporaneous SHA-1 repositories initially contained `README.md` and
  `LICENSE`.

Adding a license cannot itself change a repository's object format. However,
the `license_template` request parameter could select a different GitHub
repository-initialization path. The correlation could instead be coincidental,
including a staged rollout, backend cohort, or one-off initialization result.

## Question

Does an otherwise identical GitHub repository-creation request produce a
different Git object format when `license_template` is present, or do repeated
identical requests produce mixed formats consistent with a rollout or backend
cohort?

## Hypotheses

- **H1 - initialization-path effect:** README-only repositories consistently
  use one object format while README-plus-license repositories consistently use
  another.
- **H2 - rollout or backend cohort:** Identical requests produce mixed object
  formats, independent of `license_template`.
- **H3 - current uniform default:** All repositories use the same object
  format. The previously observed SHA-256 repository was created by another
  path or during a transient rollout.

## Controlled variables

All repositories will:

- be created by the same signed-in GitHub account, `edburns`;
- be created from the same Windows machine and PowerShell process;
- use the same GitHub CLI and REST API endpoint, `POST /user/repos`;
- be private and disposable;
- set `auto_init` to `true`;
- use names with the same prefix and timestamp;
- contain no locally pushed commit before inspection.

The only intentional request-body difference is whether
`license_template: "mit"` is present.

## Experimental matrix and order

Create four repositories in an interleaved order to reduce temporal bias:

1. README only, replicate A.
2. README plus MIT license, replicate A.
3. README plus MIT license, replicate B.
4. README only, replicate B.

Two replicates per condition can reveal an immediate inconsistency, although
they cannot characterize the probability of a staged rollout.

## Procedure

1. Record UTC start time, authenticated GitHub account, GitHub CLI version, Git
   version, and local Git default object format.
2. For each matrix entry, write the exact JSON request body to an artifact.
3. Create the private repository with `gh api --include --input`, preserving
   response headers and body. Do not include credentials in any artifact.
4. Record the GitHub response request ID, repository numeric ID, creation time,
   default branch, and initial commit object ID.
5. Determine the initial object-ID length through the branch API.
6. Clone the repository with `gh repo clone`.
7. Record `git rev-parse --show-object-format`, `git rev-parse HEAD`, and
   `git cat-file -t HEAD` from the clone.
8. Confirm that the observed API object-ID length and cloned object format
   agree.
9. Preserve the private repositories and evidence until the result has been
   reviewed or supplied to GitHub Support. Do not delete them automatically.
10. Write the observations and conclusion to `conclusion.md`.

## Evidence retained

- `environment.json`: tool versions, account, local defaults, and timestamps.
- `requests/*.json`: exact repository-creation request bodies.
- `responses/*.txt`: raw GitHub response headers and response bodies.
- `observations.json`: normalized repository and object-format observations.
- `clones/`: local clones used for format verification.
- `conclusion.md`: analysis, limitations, and recommended follow-up.

## Interpretation

| Observation | Interpretation |
|---|---|
| README-only is consistently SHA-256 and licensed is consistently SHA-1 | Strong evidence that creation parameters select different initialization paths. |
| Identical replicates differ | Evidence consistent with a staged rollout, experiment, or backend cohort. |
| All four are SHA-256 | Evidence that SHA-256 is now the effective default for this creation path. |
| All four are SHA-1 | Evidence that the earlier SHA-256 result was transient or used another path. |

Regardless of outcome, the `simple-math` fixture must not assume SHA-1. Git
supports both 40-character SHA-1 and 64-character SHA-256 object IDs, and the
fixture should validate the repository's declared object format and verify that
the supplied object resolves to a commit.

## Escalation criteria

If identical requests produce mixed formats, or if results cannot be explained
by the controlled request difference, open a GitHub Support request containing:

- repository URLs and numeric IDs;
- exact UTC creation times;
- initial commit object IDs;
- raw response headers, especially `X-GitHub-Request-Id`;
- exact request bodies;
- GitHub CLI and Git versions;
- this plan and `conclusion.md`.
