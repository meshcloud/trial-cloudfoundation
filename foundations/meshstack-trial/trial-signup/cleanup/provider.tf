# The restricted Company tag needs the admin workspace; the objects stay owned by meshcloud.
provider "meshstack" {
  endpoint  = "https://api.try.meshstack.io"
  workspace = "cloudfoundation-admin"
}
