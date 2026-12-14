<!--
One plugin per pull request. A new plugin adds plugins/<id>.toml; a new
version changes its `commit`. Run `wisp-plugin index try` in your plugin's
folder first, and `wisp-plugin index entry` prints a ready entry.
-->

## What changes

<!-- The plugin, and what this version adds or fixes. -->

## Why it asks for what it asks

<!-- One line for every capability it asks for, and every one this version
adds: what the plugin does with it. The Check comment lists them. -->

## Reviewer checklist

The Check workflow comments with the plugin's report and labels. Before
approving, a maintainer checks:

- [ ] The license is open source.
- [ ] The source at this commit uses what it asks for, and no more.
- [ ] Every capability added has a reason in the pull request.
- [ ] The description is honest.
- [ ] The id and the name don't mislead.
- [ ] Language servers download from their project's own releases.
- [ ] The build reproduced, and the check passed (or a maintainer's label
      explains why not: `owner-override`, `maintainers`, `batch`).
- [ ] Nothing outside `plugins/` changes, or, with `touches-ci`, a
      maintainer reviewed every changed file by hand and ran the check
      and builds as Check would.
