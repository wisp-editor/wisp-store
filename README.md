# Wisp plugin index

This repository is the Wisp Store's index: one file per plugin under
`plugins/`, which CI builds, checks, signs and publishes. Wisp reads the
result, `index.json` with its signature, from this repository's GitHub
Pages, and downloads each plugin from this repository's releases.

## What is here

- `plugins/<id>.toml` registers one plugin and pins its public source commit.
- `wisp-kit.json` pins the release CLI digest, Wisp revision, compiler
  versions and built-in pack IDs. The CLI contains the API compatibility
  history. The workflows download it from the same organization's
  `wisp-plugins` release tagged `kit-<commit>` and verify its digest.
  No job needs access to the editor repository.
- `bundles.json` and `guides.json` are reviewed alongside the registrations.
- `.github/workflows/pr.yml` (Check), `report.yml` (Report) and
  `publish.yml` (Publish): every step that does real work runs
  `wisp-plugin index ...`; the workflows only check out, download, list
  the build jobs, check what each build job uploaded, upload, comment,
  release and deploy.
- `.github/dependabot.yml`, and `.github/pull_request_template.md` with
  the reviewer checklist.

## An entry

```toml
repository = "https://github.com/OWNER/wisp-docker"
commit = "0123456789abcdef0123456789abcdef01234567"
path = "plugin"              # the folder holding wisp-plugin.toml, if not the root
owners = ["OWNER"]           # GitHub logins who may change this entry

[yanked]                     # versions taken back; they stay listed as yanked
"0.2.0" = { reason = "It lost settings on restart.", malicious = false }

[removed]                    # the plugin itself taken back; it stays listed
reason = "No longer maintained."
replacement = "containers"   # optional
malicious = false            # true: Wisp removes installed copies
link = "https://example.org/why"   # optional
```

There is no version in the entry: CI reads it from `wisp-plugin.toml` at
`commit`. The commit must be on a branch or tag of `repository`, and the
manifest's own `repository` must name the same repository.

## Submitting a plugin

1. In your plugin's folder, with its manifest's `description`, `license`
   (an SPDX expression, with a `LICENSE*` or `COPYING*` file) and
   `repository` filled in, and a committed `Cargo.lock` for a code plugin:
   - `wisp-plugin index try` builds `HEAD` from a clean clone as CI does,
     twice, and says what the Store would publish.
   - `wisp-plugin index entry` prints a ready `plugins/<id>.toml` from the
     folder's remote and `HEAD`.
2. Push that commit to your repository, then open a pull request here
   adding `plugins/<id>.toml`, with you among its `owners`. One plugin per
   pull request.
3. Say in the pull request why the plugin asks for each capability.

The first-party plugins use the SDK at `crates/wisp_sdk` in the public
plugin repository. Path dependencies must stay within the submitted
repository. CI builds from that repository alone.

## Updating a plugin

Open a pull request that changes the entry's `commit`. The new commit's
version must be higher than every version ever published for the id,
yanked ones included, and a plain version such as `1.2.0` (no pre-release).
The pull request must be opened or approved by one of the entry's `owners`.
Changing `repository` needs a maintainer.

## What CI does

Every plugin builds in a job of its own, on a fresh runner: a plugin's
build, its `build.rs` included, runs its own code, and that job can't
touch another plugin's files, the report, or the `wisp-plugin` the other
jobs use. The jobs that run no plugin code use no cache, since a build
job could write one, and take `wisp-plugin` and the published records
from the first job as one archive, checked against the sha256 that job
gives as an output.

On every pull request, **Check** (`pr.yml`), with a read-only token and no
secrets:

1. The check job verifies the pinned `wisp-plugin`, and
   `wisp-plugin index check` reads the entries the pull request changes:
   their format, the id (kebab-case, not `wisp`, `wisp-*` or a pack built
   into the pinned Wisp), the owners, one plugin per pull request, and no
   entry deleted or brought back. It lists the changed entries to build:
   all but removed ones and ids that aren't valid.
2. One build job per listed entry runs `wisp-plugin index build`: a bare
   clone of `repository`, the manifest's rules, then two `cargo build
   --release --locked --offline --target wasm32-wasip2` runs in different
   folders with the pinned Wisp's toolchain, which must give the same
   bytes; then the same checks as `wisp-plugin check` and `pack`. A build
   has 15 minutes; an archive at most 25 MiB. The job uploads its
   `build.json`, record and archive as `build-<id>`. A pull request that
   changes no entry to build has no build job.
3. The report job, which runs no plugin code, takes from each `build-<id>`
   only that entry's own `build.json` and the record and archive it names,
   then `wisp-plugin index report` writes the comment for every changed
   entry: what the plugin can do in the words Wisp's install dialog uses,
   what is new in this version, what it adds, its imports and whether
   they fit the pinned Wisp, sizes, sha256, toolchain, whether the two
   builds matched, and the reviewer checklist; and its labels. An entry
   whose build job uploaded no `build-<id>`, or one the report job
   refuses, counts as a failed build: the comment says why, with the
   label `build-failed`.

**Report** (`report.yml`) runs after Check and posts that comment and the
labels. It checks out nothing and runs no plugin code. A pull request
runs its own copy of `pr.yml`, so Report, which always runs from `main`,
lists the pull request's files itself. When any is outside `plugins/`
(a workflow, the `wisp-kit.json` pin, this README), it posts no report and no
labels from Check: only the label `touches-ci` and a fixed comment saying
that a maintainer must review the change by hand. Dependabot's pull
requests get it too.

Once `STORE_ENABLED` is true, on every push to `main` and weekly, **Publish** (`publish.yml`):

1. A plan job verifies `wisp-plugin` and lists the entries to build: every
   entry not removed whose commit and path no released record has. One
   run builds at most 256 entries, GitHub's limit for one job matrix; the
   next run builds the rest.
2. One build job per listed entry (no secrets, read-only) runs
   `wisp-plugin index build` and uploads its own `build-<id>`.
3. A publish job, in the protected `publish` environment that holds the
   signing key, runs no plugin code. From each build job that succeeded,
   it takes only that entry's new record and archive and writes their
   release notes with `wisp-plugin index report`. `wisp-plugin index
   assemble` then checks each new archive against its record's size and
   sha256, and writes `index.json`, `index.json.sig` and `imports.json`
   from every entry and every record; `wisp-plugin index verify` checks
   the signature with the keys the pinned Wisp trusts. It then makes one
   release per new version (tag `<id>-<version>`, the report as its body,
   the `.wisp` and its record as assets) and deploys `index.json` to
   Pages under `v1/`.

Before signing, Publish compares the reviewed revision to `main` and
the planned records to the current set of published release tags. Start
a fresh run from `main` if either changed, including after a partial
release. Each successful weekly run renews the signed `generated` time.
Wisp refuses an index older than the one in its verified cache.

## What reviewers check

The checklist is in the pull request template and in every Check comment:

- The license is open source.
- The source at this commit uses what it asks for, and no more.
- Every capability added has a reason in the pull request.
- The description is honest.
- The id and the name don't mislead.
- Language servers download from their project's own releases.

Every version is a pull request changing `commit`, and `main` requires a
maintainer's review, so every published version was reviewed. The labels
`capabilities-added`, `build-failed`, `owner-check-failed`,
`reserved-id` and `touches-ci` mark what needs a closer look. Maintainers add
`owner-override` (an owner is unreachable, after a long wait),
`maintainers` (a reserved id) and `batch` (more than one entry).

## Yanking and removing

- **Yank a version** with a `[yanked]` line in its entry: Wisp stops
  offering it, marks installed copies, and offers the newest version that
  isn't yanked. `malicious = true` makes Wisp remove installed copies.
- **Remove a plugin** with `[removed]`: it stays listed with nothing
  installable, so its id never comes back. `replacement` names a plugin
  Wisp offers instead; `malicious = true` makes Wisp remove installed
  copies.
- Entries are never deleted.

Owners may yank their own versions; removals are a maintainer's pull
request.

## Setting up the repository

1. Register reviewed source revisions from the public plugins repository.
   Check each plugin's license file, manifest URL, owner and build inputs.
   Keep service providers and consumers together. Include Prettier for
   the desktop installation check.
2. Verify the CLI digest against the original private build artifact.
   Review the release revision, compiler versions and reserved IDs in
   `wisp-kit.json`. Keep the kit in a separate release on `wisp-plugins`
   so that this repository's release history contains only plugin records.
3. Protect `main`, enable immutable releases and configure Pages via Actions.
   Restrict the `publish` environment to `main` with maintainer approval.
   Plugin build jobs have read-only access and no deployment secrets.
4. The custodian generates a key outside source control and backs it up
   offline. Ship Wisp with the production public key and canonical HTTPS
   Pages URL ending in `/v1/`. Use the CLI built at that same revision.
   The pin cannot prove that a corresponding client has been distributed.
5. After checking that client, provision `STORE_SIGNING_KEY` only in
   the protected environment. Enable the `STORE_ENABLED` repository variable,
   dispatch Publish on reviewed `main` and verify the reports before approval.
   Check release records, archive hashes and the served signature.

### Verification and key rotation

Run these commands at the Wisp root without `store-test-key`. The first
test uses two temporary key pairs in memory. The last one requires live
HTTPS and uses a temporary desktop profile with scripted review. It
verifies the signed index and cache, downloads the Prettier archive and
checks installation, activation and the Store receipt.

~~~sh
cargo test --locked -p wisp_plugin_cli production_
cargo test --locked -p wisp_index -p wisp_store
cargo build --locked --release -p wisp -p wisp_plugin_cli
cargo test --locked --release -p wisp --bin wisp -- production_catalog_install --ignored
~~~

For rotation, ship the old and new public keys together. Keep signing
with the old key until the supported clients have the new key and the
index pins the overlapping release. Switch the protected secret, run
Publish and verify the served signature's key ID and the desktop check.
Old-only clients reject the new signature and can only use a previously
verified cache. Retire the old public key in a later release. Clients
that drop it need a fresh signed catalog before an old cache will work.

For a failed switch, pause publication and inspect the failing check.
If the old key is still trusted and uncompromised, restore its secret
and republish the **current** reviewed history with a newer `generated`
time. Preserve withdrawals and immutable releases. A previous index
file can be rejected as stale. For a suspected compromise, disable the
secret, audit the history, ship a client removing the compromised key
and verify a fresh publication under an uncompromised key. Never restore
a compromised key.

## Optional collections

Maintainers can add a reviewed `bundles.json` array at the index root.
Each object has a stable `id`, a display `name` and one to 32 distinct
plugin IDs in `members`. An optional `primary` selects a required member.
`notes` maps member IDs to short descriptions of optional features or
recommendations. For example, a collection of two existing entries could
use the following definition.

~~~json
[
  {
    "id": "web",
    "name": "Web development",
    "primary": "angular",
    "members": ["angular", "prettier"],
    "notes": {"prettier": "Recommended formatter"}
  }
]
~~~

Review membership changes alongside registrations. `index assemble`
checks references against the assembled catalog and includes collections
in the signed index. Versions, permissions and service dependencies
remain properties of the individual releases.

## Release guides

The optional index-root file `guides.json` maps a plugin ID to an array
of guides. Each guide names a release version and provides plain text
for offline use. A guide can include a short tool requirement. Wisp
checks the plugin, version, duplicate entries, text lengths and control
characters before signing and on reading. Withdrawn and pruned versions
leave their notes out of the published index. Maintain the notes alongside
the releases in the catalog.

~~~json
{
  "angular": [{
    "version": "0.1.0",
    "documentation": "Use Go to Angular Project File from a file in the package.",
    "tools": "Package commands use the project's package manager.",
    "changelog": "Adds project navigation and package commands."
  }]
}
~~~
