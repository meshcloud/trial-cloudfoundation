locals {
  git_ref = "1ca52a664d669d70767b0384bb80ede89cdae09b"

  # Vital: keeps this BBD in draft. A draft BBD is only orderable from its owning workspace
  # (meshcloud), never published to the marketplace. Only the trial signup building block orders it.
  bbd_draft = true
}
