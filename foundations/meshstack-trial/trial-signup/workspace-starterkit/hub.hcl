locals {
  git_ref = "d5c0ef55c1efbf7b9bfd64698e3b892eedcb3326"

  # Vital: keeps this BBD in draft. A draft BBD is only orderable from its owning workspace
  # (meshcloud), never published to the marketplace. Only the trial signup building block orders it.
  bbd_draft = true
}
