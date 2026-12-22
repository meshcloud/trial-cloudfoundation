A trial of try.meshstack.io, ordered by the signup app at setup.try.meshstack.io.

Each building block creates the meshUser of the person who signed up, unless it already exists, and orders a **Trial Signup
Workspace** building block for their workspace, with a payment method, the owner binding and the
`TrialEnd` tag. The workspace is destroyed with its contents once **Trial Days** have passed.

- **Extend a trial:** raise **Trial Days**. Edit this building block, not the workspace building block:
  the next run here overwrites its inputs.
- **Switch the variant:** `stackit-university` sets `Company=stackit-university`, turns platform
  builder access off and adds the STACKIT sandbox project. The project stays after a switch back to
  `trial` until the trial ends.
- **Delete:** deletes the workspace building block, then the meshUser and its login if this building
  block created them.
- **Adopt an old trial:** `adopt_workspace_identifier` takes over a trial that the signup app
  created before this building block, see `foundations/meshstack-trial/trial-signup/adopt` in
  trial-cloudfoundation.
