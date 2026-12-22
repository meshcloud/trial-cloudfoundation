# Tag definitions are admin objects, and a login acts with admin rights only in this workspace.
provider "meshstack" {
  endpoint  = "https://api.try.meshstack.io"
  workspace = "cloudfoundation-admin"
}
