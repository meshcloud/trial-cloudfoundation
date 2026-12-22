# Admin keys and the restricted Company tag need the admin workspace; the objects stay owned by meshcloud.
provider "meshstack" {
  endpoint  = "https://api.try.meshstack.io"
  workspace = "cloudfoundation-admin"
}
