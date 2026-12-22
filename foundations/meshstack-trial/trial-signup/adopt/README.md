# Adopt trials from before the Trial Signup building block

Until meshcloud/meshstack-trial#46, the signup app created a trial with single API calls: the
workspace with its `TrialEnd` and `Referrer` tags, the payment method, the meshUser and a Workspace
Owner binding. The new app only knows Trial Signup building blocks, so it neither extends, notifies
nor deletes such a trial. `adopt.sh` puts one under a Trial Signup building block, as if its user had
signed up through it:

1. It reads the trial: the user (owner binding or the `trial-workspace` tag on the meshUser), the
   workspace display name as company name, `Referrer`, the creation time and `TrialEnd`.
2. It orders a Trial Signup building block in `meshcloud` with `variant = trial` and
   `adopt_workspace_identifier`. `trial_days` makes creation plus `trial_days` equal `TrialEnd`. The
   building block takes the workspace identifier from that input and imports the meshUser, so
   deleting it deletes the user, as for a new signup.
3. The run of its Trial Signup Workspace building block fails because the workspace exists. The
   script imports workspace, payment method, owner binding and the creation time (`time_static.created`)
   into that building block's state with `meshstack bb tfstate exec`, checks the plan and runs it,
   then runs the Trial Signup building block again. The run gives the owner binding the starterkit's
   name, `<workspace>-owner`.

`tfstate exec` runs against a checkout of the module at the definition version's `refName`, with the
building block's inputs as variables. It reads and writes the state as `meshcloud`, which owns the
definition; the provider logs in through the CLI profile in `cloudfoundation-admin`, because the
imports read objects of other workspaces.

It is safe to run again after a failure: every step checks what is done already. `--dry-run` reads
the trial and prints what the script would do.

## STACKIT University trials

A `Company=stackit-university` workspace has its own workspace starterkit building block of the old
STACKIT University definition, with the STACKIT project, its tenant and the "STACKIT Project" tenant
building block. The script orders the Trial Signup building block with `variant = stackit-university`
and `trial_days` from the old building block. It copies the old building block's whole state into the
new workspace building block, because both run the same starterkit module with the same resource
addresses, and keeps a copy in `adopt-<uuid>.tfstate` in the current directory. The plan check then
accepts only in-place updates. At the end, the script empties the old building block's state and
deletes that building block, so its destroy run finds nothing. The
tenant building block has no parent building block, so the delete does not reach it.

The script refuses an expired STACKIT University trial, because its old building block destroys it.
It also refuses one whose project is not named `stackit-university`: the Trial Signup building block
always uses that name, so the plan would replace the project.

## When to run it

Right after the app from meshcloud/meshstack-trial#46 goes live, for every workspace with a `TrialEnd`
tag that has no Trial Signup building block:

```sh
meshstack workspace list -p try.meshstack.io -w cloudfoundation-admin --limit unlimited -o ndjson |
  jq -r 'select(.metadata.tags.TrialEnd) | .metadata.name' |
  while read -r ws; do ./adopt.sh --dry-run "$ws"; done
```

Check the output, then run it without `--dry-run`, one workspace after the other.

It needs a browser login to try.meshstack.io in profile `try.meshstack.io` (or `MESHSTACK_PROFILE`)
with a role in `meshcloud` and `cloudfoundation-admin`, plus `tofu`, `git` and `jq`.

## Expired trials

A trial whose `TrialEnd` lies in the past is adopted the same way, and the run in step 3 destroys its
workspace with all contents, as the daily run does for a trial that expires later. The app deletes the
Trial Signup building block, and with it the meshUser, 30 days after `TrialEnd`. A user who signs up
again before then gets the trial extended, and the next run recreates the workspace.

## Test

`e2e.sh` creates a trial the way the old app did, as `janny+adopt…@meshcloud.io` and an `e2e-…-e2e`
workspace, adopts it twice, and deletes the Trial Signup building block again. Never test against a
real trial. It does not cover STACKIT University trials.
