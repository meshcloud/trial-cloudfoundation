A trial of try.meshstack.io, ordered by the signup app at setup.try.meshstack.io.

Each building block creates the meshUser of the person who signed up, unless it already exists, and orders a **Trial Signup
Workspace** building block for their workspace, with a payment method, the owner binding and the
`TrialEnd` tag. The workspace is destroyed with its contents once **Trial Days** have passed.

HubSpot: once the workspace exists, a signup with the `trial` variant creates the contact and the "(Trial)"
deal and enrolls the contact in the onboarding sequence, unless a contact with this workspace exists already.
A later switch to `trial` creates none. In the first 7 days after the end date, the daily run of a `trial`
building block enrolls the contact in the "trial expired" sequence, once per end date.
E2e signups (suffix `-e2e`) only print the HubSpot requests.

**Deletion Grace Days** (1 for e2e signups) after the end date, the run destroys the workspace building block and
the meshUser it created, then deletes this building block.

- **Extend a trial:** raise **Trial Days**. Edit this building block, not the workspace building block:
  the next run here overwrites its inputs.
- **Switch the variant:** `stackit-university` sets `Company=stackit-university`, turns platform
  builder access off and adds the STACKIT sandbox project. The project stays after a switch back to
  `trial` until the trial ends.
- **End a trial early:** lower **Trial Days**. The cleanup follows after the grace days.
- **Delete:** only purges this building block. The workspace building block, its workspace and the
  meshUser stay, because the definition deletes in `PURGE` mode so that a run can delete its own
  building block. To remove everything, lower **Trial Days** instead.
- **Adopted trials:** a building block with `adopt_workspace_identifier` took over a trial that the
  signup app created before this building block. The input keeps that workspace's identifier.
