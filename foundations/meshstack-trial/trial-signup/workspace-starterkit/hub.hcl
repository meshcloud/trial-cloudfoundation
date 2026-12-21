locals {
  git_ref = "081730ec0df297ad716b0e38730025f5928511e4"

  # Vital: keeps this BBD in draft. A draft BBD is only orderable from its owning workspace
  # (meshcloud), never published to the marketplace. Only the trial signup building block orders it.
  bbd_draft = true
}
