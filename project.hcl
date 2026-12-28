locals {
  # Project-level constants shared across every environment and region.
  project_name = "net-lodge104-docs"
  domain       = "lodge104.net"

  # Public hosted zone for the apex domain. Used for the docs.<domain>
  # delegation (global/route53-parent); the docs zone itself lives in
  # global/route53-docs.
  parent_zone_id = "Z02518842QX1X2K88785A"
}
