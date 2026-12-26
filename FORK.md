# About this fork

This repository is a fork of [realm/realm-dart](https://github.com/realm/realm-dart).
This file is its maintenance runbook: what the fork is for, how its
repositories, branches and releases fit together, and how to do the jobs that
come back (bump the version, cut a release, move CI to another runner image,
take a fix from upstream). Everything not mentioned here is upstream's and is
left as it is.

File and line references were checked against commit
`82ac93719f92b698138a996775e731ddce976ca7` (tag `20.2.1`). Values read from
GitHub were read on 2026-12-26. Workflow files are in `.github/workflows/`, and
`ci.yml:84` means line 84 of `.github/workflows/ci.yml`.

## Purpose and scope

MongoDB has deprecated Realm and no longer develops it as a product. The
upstream repositories, and the CDN (`static.realm.io`) that the published SDK
downloads its native binaries from, can change or disappear.

This fork keeps the 20.x line of the SDK (branch `community`, the line without
Atlas Device Sync) buildable and installable without the upstream repositories
and without that CDN, for an app that uses Realm as a local database.

What the fork changed, compared with upstream's `community` branch
([diff](https://github.com/realm/realm-dart/compare/community...thanakhi:realm-dart-ais:community)):

- Realm Core is built from the fork
  [thanakhi/realm-core-ais](https://github.com/thanakhi/realm-core-ais) instead
  of `realm/realm-core` (`.gitmodules`).
- `dart run realm install` downloads the native binaries from this repository's
  [Releases](https://github.com/thanakhi/realm-dart-ais/releases) instead of
  `static.realm.io`, and it can install into a package that is used as a git
  dependency.
- CI builds the native binaries from source and publishes them as a GitHub
  Release. Workflows that only work in upstream's organization were removed,
  and runner images that GitHub retired were replaced.
- Package metadata and the README point at this fork. The package version is
  20.2.1.

The SDK's API and behavior are those of upstream 20.2.0 (see `CHANGELOG.md`).

What the fork does not do:

- New features are not developed here.
- There are no Windows binaries. CI does not build the Windows native library
  (`ci.yml:24-28`) and a release has no `windows.tar.gz`, so
  `dart run realm install` fails for a Windows target.
- `main` (the 3.x line with Device Sync, version 3.5.0) is not maintained. See
  [Branches, tags, releases and branch rules](#branches-tags-releases-and-branch-rules).
- Nothing is published to pub.dev. The newest `realm` and `realm_dart` there
  are upstream's 20.2.0. Version 20.2.1 exists only in this repository.
- The issue tracker is disabled.

"Without upstream" means Realm's repositories and `static.realm.io`. A build
still needs GitHub (hosted runners, Releases, the core fork), pub.dev, and the
tools the workflows download, such as puro
(`.github/actions/setup-runner/action.yml:54`) and the Android NDK
(`build-native.yml:55`).

## Repositories

```
an app (dependency override, pinned to the commit of a release tag)
└─ thanakhi/realm-dart-ais          branch community, tag and release 20.2.1
   ├─ Releases: <os>.tar.gz         downloaded by `dart run realm install`
   └─ submodule packages/realm_dart/src/realm-core
      └─ thanakhi/realm-core-ais    branch ais/20.0.1
         └─ release deps-mirror     prebuilt dependencies, downloaded by CMake
```

| Repository | Role | State on 2026-12-26 |
|---|---|---|
| [thanakhi/realm-dart-ais](https://github.com/thanakhi/realm-dart-ais) (this one) | The SDK and its native binaries. | Default branch `community`. A fork of `realm/realm-dart` in GitHub's fork network. |
| [thanakhi/realm-core-ais](https://github.com/thanakhi/realm-core-ais) | Realm Core, built from source through the submodule. | The submodule is pinned to `5b033ddc9c3643929879f6d1933517beff7b1b8c`, the head of [`ais/20.0.1`](https://github.com/thanakhi/realm-core-ais/tree/ais/20.0.1): upstream tag `v20.0.1` plus one commit that makes the build download its prebuilt dependencies from that repository's `deps-mirror` release and check their SHA-256. Its rules are in its own [FORK.md](https://github.com/thanakhi/realm-core-ais/blob/community/FORK.md). |
| [thanakhi/realm-swift-ais](https://github.com/thanakhi/realm-swift-ais), [thanakhi/realm-kotlin-ais](https://github.com/thanakhi/realm-kotlin-ais) | Forks of the Swift and Kotlin SDKs. | Not adapted. Neither has a fork commit, and both still take Realm Core from `https://github.com/realm/realm-core.git`. This repository does not use them. |
| [thanakhi/realm-generator-ais](https://github.com/thanakhi/realm-generator-ais) | A standalone copy of `realm_generator` for newer analyzer versions. | Not a GitHub fork and not built from this repository. This file does not cover it. |

Where the native binaries come from:

- `packages/realm_dart/lib/src/cli/install/install_command.dart:86` builds the
  download URL:
  `https://github.com/thanakhi/realm-dart-ais/releases/download/<version>/<os>.tar.gz`.
- `<version>` is the version in the `pubspec.yaml` of the resolved `realm`
  package (Flutter) or `realm_dart` package (Dart), read at
  `install_command.dart:148-154`. A release tag therefore has to equal the
  package version.
- `<os>` is `android`, `ios`, `macos` or `linux`.
- A Flutter build runs the installer by itself:
  `packages/realm/ios/realm.podspec:42` and `:46`,
  `packages/realm/macos/realm.podspec:60`, and the `downloadRealmBinaries` task
  in `packages/realm/android/build.gradle:84-90`. A Dart project runs
  `dart run realm_dart install`.
- The installer does not check a checksum. `SHA256SUMS.txt` in a release is for
  people.

## Branches, tags, releases and branch rules

The default branch is `community`.

| Branch | Content |
|---|---|
| `community` | Upstream's `community` branch (20.x, no Device Sync) plus the fork's commits. The only maintained branch. |
| `main` | Upstream's `main` branch (3.x) plus three fork commits, at version 3.5.0. Not maintained, see below. |
| `ais/<name>` | A short-lived work branch. It is merged into `community` through a pull request. Merged work branches are still on the remote. |

`main` has none of the changes this file describes. At
`b3f2886f9ba7c3322136f3dd970e686415f8c0ad` its submodule points at
`realm/realm-core`, its installer downloads from `static.realm.io`, and it
still has upstream's workflows and retired runner labels. Do not start a
workflow on `main`: the publish job in its `ci.yml` runs on every manual run
and uploads to the `3.5.0` release with `--clobber`, which replaces the assets
of a published release.

Tags and releases. A tag and its release have the same name, the package
version. The publish job creates both (see
[Cutting a release](#cutting-a-release)); tags are lightweight. The fork does
not carry upstream's tags.

| Tag and release | Commit | Branch | Published |
|---|---|---|---|
| [`20.2.1`](https://github.com/thanakhi/realm-dart-ais/releases/tag/20.2.1) (latest) | `82ac93719f92b698138a996775e731ddce976ca7` | `community` | 2026-12-25 |
| [`20.2.0`](https://github.com/thanakhi/realm-dart-ais/releases/tag/20.2.0) | `9067c43298484ef3c3d6219ab98cb6cf16b8ed6c` | `community` | 2026-08-17 |
| [`3.5.0`](https://github.com/thanakhi/realm-dart-ais/releases/tag/3.5.0) | `b3f2886f9ba7c3322136f3dd970e686415f8c0ad` | `main` | 2026-08-17 |

Every release has five assets: `android.tar.gz`, `ios.tar.gz`, `macos.tar.gz`,
`linux.tar.gz` and `SHA256SUMS.txt`. Releases `20.2.0` and `3.5.0` were
published by an earlier version of the publish job that could replace assets,
and the assets of both were uploaded again after the release was published.
Since [pull request 9](https://github.com/thanakhi/realm-dart-ais/pull/9) the
job on `community` cannot do that.

What GitHub enforces: one ruleset, `protect-long-lived-branches`, is active on
`main` and `community` with no bypass actors. Its two rules, `deletion` and
`non_fast_forward`, stop anyone from deleting or force-pushing those branches.
It does not cover tags, releases or other branches, and it does not require
pull requests or status checks. To read it:

```bash
gh api repos/thanakhi/realm-dart-ais/rulesets
gh api repos/thanakhi/realm-dart-ais/rules/branches/community
```

What the fork follows by agreement:

- History is only added to. No force pushes, no rebasing of pushed commits, no
  moving or deleting of tags.
- A published release, its assets and its tag are never deleted or replaced.
- Changes reach `community` through a pull request from an `ais/<name>` branch.
- A pull request is merged when every job that got a runner is green and the
  only jobs missing are jobs that could not get a runner (see
  [macOS runners](#macos-runners)). A release needs every job green.

When CI runs (`ci.yml:3-8`): on a pull request, on a manual run, and on a push
to `main`. A push to `community`, including the merge of a pull request, does
not start a run.

## Bumping the version

A release cannot be replaced, so anything that changes the native binaries or
the package code an app should receive needs a new version. The version has to
be a plain `x.y.z` (`ci.yml:113`). No workflow stamps it. Thirteen lines carry
it, and the publish job refuses to run unless all of them agree
(`ci.yml:108-142`):

| File | Line | What carries the version |
|---|---|---|
| `packages/realm/pubspec.yaml` | 3 | `version:` |
| `packages/realm/pubspec.yaml` | 15 | `realm_dart: ^<version>` |
| `packages/realm_common/pubspec.yaml` | 6 | `version:` |
| `packages/realm_dart/pubspec.yaml` | 3 | `version:` |
| `packages/realm_dart/pubspec.yaml` | 25 | `realm_common: ^<version>` |
| `packages/realm_dart/pubspec.yaml` | 26 | `realm_generator: ^<version>` |
| `packages/realm_generator/pubspec.yaml` | 6 | `version:` |
| `packages/realm_generator/pubspec.yaml` | 19 | `realm_common: ^<version>` |
| `packages/realm/example/pubspec.yaml` | 14 | `realm: ^<version>` |
| `packages/realm_dart/lib/src/handles/native/realm_library.dart` | 14 | `const libraryVersion` |
| `packages/realm_dart/src/realm_dart.cpp` | 84 | `realm_dart_library_version()` |
| `packages/realm/ios/realm.podspec` | 22 | `s.version` |
| `packages/realm/macos/realm.podspec` | 39 | `s.version` |

To check a bump, search for the old and the new version from the repository
root. Leave out the changelog and this file, which both name earlier versions.
The old version must give no line and the new one thirteen. For the bump from
20.2.0 to 20.2.1:

```bash
git grep -n -F '20.2.0' -- . ':!CHANGELOG.md' ':!FORK.md'
git grep -n -F '20.2.1' -- . ':!CHANGELOG.md' ':!FORK.md'
```

In `CHANGELOG.md`, add a `## <version> (<date>)` section below the
`## vNext (TBD)` template. Say what changed for an app, and keep the
`Using Core <version>.` line under `Internal` correct.

Notes:

- The native library reports the version compiled into `realm_dart.cpp`, and
  the Dart side throws when it differs from `libraryVersion`
  (`realm_library.dart:16-22`). Binaries of one release only work with the
  packages of the same version.
- Changing `realm_dart.cpp` changes the cache key of the native builds
  (`build-native.yml:42`), so the next CI run builds every binary from source.
- The `ejson*` packages have their own version (0.4.1) and are not part of the
  check.

Example: [pull request 9](https://github.com/thanakhi/realm-dart-ais/pull/9)
bumped 20.2.0 to 20.2.1.

## Cutting a release

Do this after the version bump is in `community` and while no release and no
tag of that version exist.

1. Start one manual run of `ci.yml` on `community`:

   ```bash
   gh workflow run ci.yml --repo thanakhi/realm-dart-ais --ref community
   ```

2. Watch it. Re-run the jobs that could not get a runner until every job is
   green:

   ```bash
   gh run list --repo thanakhi/realm-dart-ais --workflow ci.yml --event workflow_dispatch --limit 5
   gh run view <run-id> --repo thanakhi/realm-dart-ais
   gh run rerun <run-id> --failed --repo thanakhi/realm-dart-ais
   ```

3. Check the release (list below).

What the publish job does (`publish-binaries`, `ci.yml:82-237`):

- It runs only on a manual run of `refs/heads/community` (`ci.yml:84`). On a
  pull request and on any other branch it is skipped.
- It waits for twelve jobs (`ci.yml:85-97`): the macOS and Linux builds, the
  Android and iOS combine jobs (which wait for their builds), the six Dart and
  Flutter test jobs, the generator tests and the web compile. If one of them
  fails or is cancelled, it is skipped.
- It compares the thirteen version lines (`ci.yml:108-142`).
- It refuses to continue when a release of that version exists, drafts
  included, or a tag of that name exists, or when it cannot look either up
  (`ci.yml:144-185`). A manual run on `community` whose version is already
  released therefore ends red at this step and changes nothing.
- It downloads the four binary artifacts, packs `<os>.tar.gz` and writes
  `SHA256SUMS.txt` (`ci.yml:187-221`).
- It creates the release with one `gh release create` command, without
  `--clobber`, targeting the commit of the run (`ci.yml:228-237`). GitHub
  creates the tag when the release is published.

Rules:

- Start one run per version and re-run that run. Do not start a second run
  while the first can still finish.
- Never delete or replace a published release, its assets or its tag. Apps pin
  a version, the installer does not check a checksum, and a machine keeps the
  binaries it has already downloaded for that version. If a release is wrong,
  bump the version and cut a new one.
- Re-run only jobs that were cancelled for lack of a runner. A job that is red
  for a real reason needs a fix through a pull request, and then a new run.

Telling a missing runner from a real failure: the job is `cancelled`, it has no
steps, and its annotation reads
`The job was not acquired by Runner of type hosted even after multiple attempts`.

```bash
gh run view <run-id> --repo thanakhi/realm-dart-ais --json jobs --jq '.jobs[] | [.databaseId, .conclusion, .name] | @tsv'
gh api repos/thanakhi/realm-dart-ais/check-runs/<job-id>/annotations --jq '.[].message'
```

Limits on a run:

- GitHub allows 50 re-runs of one run, and a re-run of only the failed jobs
  counts ([GitHub docs](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/re-run-workflows-and-jobs)).
  A run can be re-run until 30 days after it first ran.
- The build artifacts are kept for 7 days (`retention-days: 7` at
  `build-native.yml:75`, `binary-combine-android.yml:35` and
  `binary-combine-ios.yml:38`). The test jobs and the publish job download
  artifacts that an earlier attempt uploaded, so a run has 7 days from its
  first build job to finish. The repository's maximum is 90 days.
- Nothing re-runs a run automatically. If a person or a script is re-running
  it, that machine has to stay awake and online.

If the publish step is interrupted: `gh release create` first creates a draft,
and according to the comment at `ci.yml:223-227` it deletes that draft when an
upload or the publish call fails. If the runner dies in the middle of an
upload, a draft can be left behind. The next attempt then refuses to publish,
because drafts count. A person has to look at the draft first
(`gh release list --repo thanakhi/realm-dart-ais` marks it `Draft`). Only a
draft that has no tag and was left by an interrupted run may be deleted, and
only then is the publish job re-run.

Checks after the release exists:

```bash
gh release view <version> --repo thanakhi/realm-dart-ais --json tagName,isDraft,targetCommitish,assets
git ls-remote https://github.com/thanakhi/realm-dart-ais.git refs/tags/<version> refs/heads/community
gh release download <version> --repo thanakhi/realm-dart-ais --dir <an empty directory>
(cd <that directory> && shasum -a 256 -c SHA256SUMS.txt)
for os in android ios macos linux; do
  curl -sIL -o /dev/null -w "%{http_code} $os\n" "https://github.com/thanakhi/realm-dart-ais/releases/download/<version>/$os.tar.gz"
done
```

- The release is not a draft and has the five assets.
- The tag points at the commit the run built (`targetCommitish`). That is the
  head of `community` unless something was merged after the run started.
- Every archive matches `SHA256SUMS.txt` (`sha256sum -c` on Linux).
- Each of the four installer URLs answers 200.
- CI does not run the installer against a release, so run it once from a
  project (see [Using the fork from an app](#using-the-fork-from-an-app)).

## macOS runners

Eight of the 21 jobs of a CI run need a GitHub-hosted macOS runner: the macOS
build, the two iOS builds, the iOS combine job, the Dart and Flutter tests on
macOS, the Flutter tests on iOS, and the generator tests on macOS. The publish
job waits for all of them.

What happened in this repository in December 2026: jobs that asked for a macOS
arm64 runner were often cancelled after waiting 15 to 20 minutes, without
running a step, with the annotation quoted above and a notice about capacity
constraints on macOS arm64 runners. Public reports of the same go back to
November 2026.

- The first run meant to cut `20.2.1`
  ([run 51527258961](https://github.com/thanakhi/realm-dart-ais/actions/runs/51527258961),
  2026-12-24) asked for a macOS runner 66 times in 39 attempts and got one 7
  times. Its artifacts, then kept for one day, expired before the last job got
  a runner, and it published nothing.
- The run that did cut `20.2.1`
  ([run 51791461985](https://github.com/thanakhi/realm-dart-ais/actions/runs/51791461985),
  2026-12-25) asked 50 times in 18 attempts and got a runner 8 times. It took
  about six and a half hours.
- No job in either run failed for a real reason.
- In this fork's nine CI runs of August 2026, 74 macOS jobs got a runner. The
  only ones that did not were 10 jobs that named the `macos-13` label.

What GitHub has said:

- In [community discussion 211885](https://github.com/orgs/community/discussions/211885),
  a GitHub staff member answered on 2026-12-13 that usage had outgrown the Mac
  capacity, that queue times were long enough for jobs to be cancelled, that
  more Mac capacity was planned for January 2027, and that service in public
  repositories should be roughly back to normal over January and February. The
  answer calls this a plan, not a commitment.
- In [actions/runner-images issue 15291](https://github.com/actions/runner-images/issues/15291)
  (opened 2026-11-10, still open), the reply of 2026-11-20 from the
  runner-images side says that this is a capacity problem of the macOS hosted
  runners and not a problem of the images, that it was seen on `macos-15` and
  `macos-26` and sometimes on `macos-15-intel`, and that re-running does not
  reliably help.

What our own measurements suggest. GitHub has not confirmed this, the figures
were recorded on 2026-12-25, and the raw data was not kept:

- Jobs in forks got a macOS arm64 runner far less often than jobs in
  repositories that are not forks. In a sample of small public repositories,
  76 of 103 requests from forks were not served within 15 minutes (74%),
  against 20 of 141 from other repositories (14%).
- The same one-step workflow got a `macos-15` runner within 3 seconds in two
  repositories that are not forks, and no runner within 15 minutes in this fork
  and in the core fork.
- Intel labels were served. In the core fork, `macos-15-intel` and
  `macos-26-intel` got a runner in under two minutes while `macos-15` and
  `macos-26` in the same run got none
  ([run 51799813831](https://github.com/thanakhi/realm-core-ais/actions/runs/51799813831)).

GitHub's pages on
[hosted runners](https://docs.github.com/en/actions/reference/runners/github-hosted-runners)
and on [Actions limits](https://docs.github.com/en/actions/reference/limits)
say nothing about forks being served later, and they give no maximum queue time
for hosted runners.

If it happens again:

1. Keep re-running the cancelled jobs, within the limits in
   [Cutting a release](#cutting-a-release). This is what produced `20.2.1`.
2. Wait. If GitHub adds the capacity it announced, a run in or after February
   2027 should need fewer attempts.
3. Try an Intel label, `macos-15-intel`. This has not been tried with this
   repository's build. Before relying on it, check at least: whether Xcode 16.4
   is on that image (`build-native.yml:62`), the `arch: arm64` inputs of the
   desktop test jobs (`ci.yml:249` and `ci.yml:270`), which a step compares
   with the runner's architecture, and whether the macOS and iOS binaries built
   there cover the same architectures as the ones built on arm64.
4. Leaving the fork network. This was considered on 2026-12-25 and decided
   against for now. According to
   [GitHub's documentation](https://docs.github.com/en/pull-requests/collaborating-with-pull-requests/working-with-forks/detaching-a-fork)
   it is permanent, and a repository that leaves through its settings does not
   keep its pull requests (GitHub Support can detach a fork and keep them). The
   documentation does not say what happens to releases, tags or workflow runs.
   That it would help is an inference from the measurements above and has not
   been tested.

## Runner images and pins

| What | Value | Where |
|---|---|---|
| Image of the macOS and iOS native builds | `macos-15` | `ci.yml:39`, `ci.yml:63` |
| Xcode of the native builds | 16.4 | `build-native.yml:62` |
| Image of the Dart and Flutter tests on macOS | `macos-15`, with `arch: arm64` | `ci.yml:248-249`, `ci.yml:269-270` |
| Image of the Flutter tests on iOS | `macos-15` | `ci.yml:282` |
| iOS simulator | `iPhone SE (3rd generation)`, `os_version: "^18.0"` | `ci.yml:317`, `ci.yml:322` |
| Image of the iOS combine job | `macos-latest` | `binary-combine-ios.yml:10` |
| Images of the generator tests | `ubuntu-latest`, `macos-latest`, `windows-latest` | `ci.yml:434`, `ci.yml:440` |
| Image of the Linux and Android native builds | `ubuntu-22.04` | `ci.yml:47`, `ci.yml:55` |
| Image of the other Linux jobs | `ubuntu-latest` | `ci.yml:98`, `ci.yml:258`, `ci.yml:279`, `ci.yml:341`, `ci.yml:498`, `ci.yml:509`, `binary-combine-android.yml:10` |
| Android NDK of the native builds | 27.2.12479018 | `build-native.yml:55-56` |
| Android emulator of the Flutter tests | API 31, x86_64 | `ci.yml:402-403`, `ci.yml:413-414` |
| Flutter | 3.35.5 | `.github/actions/setup-runner/action.yml:11` |

Some pins belong together:

- The native builds use `macos-15` because Xcode 16.4 is installed on that
  image (comment at `ci.yml:39`).
- The simulator is pinned to iOS 18 because `macos-15` also carries iOS 26
  runtimes and the simulator action boots the first device that matches
  (comment at `ci.yml:319-321`). The release run for `20.2.1` booted iOS 18.5.
- The `arch` input has to match the runner's architecture, or the
  `Check runner.arch` step fails (`dart-desktop-tests.yml:30-32`,
  `flutter-desktop-tests.yml:34-36`).
- The `-latest` labels move when GitHub changes its default image. A job that
  starts failing without a commit can be that.

When GitHub retires an image:

1. The symptom is a job cancelled before any step with an annotation of the
   form `The configuration '<image>' is not supported`. That is not the
   capacity annotation of [macOS runners](#macos-runners).
2. Read the labels GitHub offers:
   <https://docs.github.com/en/actions/reference/runners/github-hosted-runners>
   and <https://github.com/actions/runner-images/blob/main/README.md>. On
   2026-12-26 the macOS labels included `macos-15`, `macos-26` and
   `macos-latest` (arm64), and `macos-15-intel` and `macos-26-intel`.
3. Change every line of the table that names the retired label. For a macOS
   image, read the image's Readme in `actions/runner-images` for the Xcode
   versions and simulator runtimes it has, and change the Xcode line and the
   simulator pin with it.
4. Open a pull request. The jobs that changed have to run and be green on it.
   The runner label is part of the cache key of the native builds
   (`build-native.yml:42`), so a new label builds from source.

Example: GitHub retired `macos-14`, and
[pull request 5](https://github.com/thanakhi/realm-dart-ais/pull/5) moved the
jobs to `macos-15` and pinned the simulator.

## Tracking upstream

The SDK. `realm/realm-dart` was last pushed to on 2025-10-23. At tag `20.2.1`
this fork's `community` was upstream's `community` plus 26 commits and behind
by none. To read the current numbers:

```bash
gh api repos/realm/realm-dart/compare/community...thanakhi:realm-dart-ais:community --jq '{ahead_by, behind_by}'
```

If upstream's `community` gets new commits, merge them into this fork's
`community` through a pull request. Do not rebase.

Realm Core. `realm/realm-core` still gets a fix now and then on `master`:

| Upstream commit | Date | Title |
|---|---|---|
| `5b090bdf25` | 2026-12-22 | Handle short key arrays in ArrayMixed insert, erase and move (#8108) |
| `14d70a3f61` | 2026-12-22 | Escape $regularExpression patterns in Bson Extended JSON output (#8107) |
| `c54ef64b21` | 2026-12-22 | Validate chunk sizes in the HTTP parser (#8106) |
| `97c460c480` | 2026-12-22 | Fix one byte overflow in base64_decode on misplaced padding (#8105) |
| `fac094d67b` | 2026-12-24 | Reject $binary UUID values that do not decode to 16 bytes (#8104) |
| `ed5aec2417` | 2026-12-24 | Bound compressed body size in DOWNLOAD message parsing (#8102) |

- None of them is in `ais/20.0.1`, the branch this repository builds, and none
  is in an upstream version tag. The newest upstream tag, `v20.1.5`, does not
  contain them.
- Whether any of them matters for the code this SDK builds from `v20.0.1` has
  not been evaluated.
- The core fork's `master` follows upstream's `master` by fast-forward. It is
  not synchronized automatically. On 2026-12-26 it was at `97c460c480`, two
  commits behind upstream.

To see what is new:

```bash
git ls-remote https://github.com/realm/realm-core.git refs/heads/master
git ls-remote https://github.com/thanakhi/realm-core-ais.git refs/heads/master refs/heads/ais/20.0.1
gh api "repos/realm/realm-core/commits?sha=master&per_page=10" --jq '.[] | .sha[0:10] + " " + .commit.committer.date + " " + (.commit.message | split("\n")[0])'
```

Taking a fix:

1. Evaluate it. Find out whether the code it changes exists at `v20.0.1` and is
   part of what this SDK builds.
2. Get it onto an `ais/<core version>` branch of the core fork. This repository
   only builds such a branch. The core fork's FORK.md describes how one is
   prepared for another upstream version, in
   [Preparing the next `ais/<core version>` branch](https://github.com/thanakhi/realm-core-ais/blob/community/FORK.md#preparing-the-next-aiscore-version-branch),
   and its branch rules say what may be committed to an existing one. No fix
   has been taken so far.
3. Re-pin the submodule here, in a pull request:

   ```bash
   git submodule update --init packages/realm_dart/src/realm-core
   git -C packages/realm_dart/src/realm-core fetch origin
   git -C packages/realm_dart/src/realm-core checkout <new commit>
   git add packages/realm_dart/src/realm-core
   ```

   If the branch name changed, change `branch =` in `.gitmodules` too. CI then
   builds every binary from source, because the cache key covers the submodule
   (`build-native.yml:42`).
4. Bump the version and cut a release. The binaries changed, and a published
   release is never replaced.

Example of a re-pin:
[pull request 4](https://github.com/thanakhi/realm-dart-ais/pull/4) moved the
submodule from `v20.0.1` to the head of `ais/20.0.1` and changed two paths, the
submodule and `.gitmodules`.

## Using the fork from an app

Override the four packages in the app's `pubspec_overrides.yaml` (or under
`dependency_overrides` in its `pubspec.yaml`). All four are needed, because
they depend on each other at a version that pub.dev does not have.

```yaml
dependency_overrides:
  realm:
    git:
      url: https://github.com/thanakhi/realm-dart-ais.git
      ref: 82ac93719f92b698138a996775e731ddce976ca7 # tag 20.2.1
      path: packages/realm
  realm_common:
    git:
      url: https://github.com/thanakhi/realm-dart-ais.git
      ref: 82ac93719f92b698138a996775e731ddce976ca7
      path: packages/realm_common
  realm_dart:
    git:
      url: https://github.com/thanakhi/realm-dart-ais.git
      ref: 82ac93719f92b698138a996775e731ddce976ca7
      path: packages/realm_dart
  realm_generator:
    git:
      url: https://github.com/thanakhi/realm-dart-ais.git
      ref: 82ac93719f92b698138a996775e731ddce976ca7
      path: packages/realm_generator
```

- `ref` is the commit a release tag points at:
  `git ls-remote https://github.com/thanakhi/realm-dart-ais.git refs/tags/<version>`.
- Use the same commit for all four packages.
- Pin the commit of a release tag, not the head of `community`. The installer
  takes the version from the package, and a commit whose version has no release
  yet has no binaries to download.

After `dart pub get` or `flutter pub get`, each of the four packages in
`pubspec.lock` comes from git at that commit:

```yaml
  realm:
    dependency: "direct overridden"
    description:
      path: "packages/realm"
      ref: "82ac93719f92b698138a996775e731ddce976ca7"
      resolved-ref: "82ac93719f92b698138a996775e731ddce976ca7"
      url: "https://github.com/thanakhi/realm-dart-ais.git"
    source: git
    version: "20.2.1"
```

The `dependency:` line depends on how the app declares the package.

The native binaries are downloaded from the release named like the package
version, here
<https://github.com/thanakhi/realm-dart-ais/releases/tag/20.2.1>. They are
stored inside the package's checkout in the pub cache
(`<pub cache>/git/realm-dart-ais-<commit>/`), with a `realm_version.txt` next
to them. While that file names the same version, the download is skipped.

What was checked on 2026-12-26, with a new Dart project and Dart 3.12.2:
`dart pub get` gave the lock entries above for all four packages, and
`dart run realm_dart install` downloaded `macos.tar.gz` of `20.2.1` and skipped
the download on the second run. Building a Flutter app for iOS or Android with
this override was not part of that check, and this repository's CI does not do
it either. The steps a particular app needs beyond the override are that app's
own and are not in this file.

## Known gaps

- **Windows.** No Windows binary is built or published, and the three Windows
  build and test jobs were removed from CI (`ci.yml:24-28`). The generator
  tests still run on `windows-latest`.
- **`main` and `3.5.0`.** Not maintained, and its `ci.yml` can replace the
  assets of release `3.5.0`. See
  [Branches, tags, releases and branch rules](#branches-tags-releases-and-branch-rules).
- **The installer is not tested against a release.** The CI test jobs take the
  binaries from the build artifacts. Their test apps depend on the package by
  path, and for a path dependency the installer skips the download
  (`install_command.dart:139-142`). Nothing in CI downloads a release, and the
  installer checks no checksum.
- **Coverage upload.** `Dart Tests Linux` sends a coverage report to
  coveralls.io through a third-party action (`dart-desktop-tests.yml:70-87`),
  and the `coverage-finished` job closes it (`ci.yml:495-505`). This is
  upstream's setup, kept as it was. The fork does not use the result. The
  upload step has no `continue-on-error`, and the publish job waits for
  `Dart Tests Linux`.
- **Issue templates.** `.github/ISSUE_TEMPLATE/config.yml` still links to
  MongoDB's forum and support portal (lines 4 and 7). The issue tracker is
  disabled, so the templates are not reachable.
- **`build-ais-binaries.yml`.** A manual workflow from before the publish job.
  It builds the Android and iOS binaries and keeps them as a workflow artifact
  for 30 days. It publishes nothing, has no recorded run, and is not part of
  the release procedure.
- **`auto-assign.yml`.** Runs when a pull request is opened and assigns it to
  its author (`.github/auto_assign.yml`). It works. The comment at its top
  about a synchronization service is upstream's.
- **A workflow without a file.** GitHub Actions lists a ninth workflow,
  `macOS runner probe`. Its file is on no branch. It is left from a test branch
  used on 2026-12-25, and nothing can start it.
- **Setup cache.** The `Save cache` step of the setup action only runs on
  `main` (`.github/actions/setup-runner/action.yml:92`), so a run on
  `community` or on a pull request never saves that cache.
- **Links to upstream.** Comments, messages and documentation in the tree still
  link to `github.com/realm/`. They are not on a build path.
- **Realm Core.** The Linux cross-compilation toolchain file of the core fork
  still names `static.realm.io`. This repository's builds do not use it. See
  the core fork's
  [FORK.md](https://github.com/thanakhi/realm-core-ais/blob/community/FORK.md#dependency-mirror).
- **The Swift and Kotlin forks.** Not adapted, see
  [Repositories](#repositories).
