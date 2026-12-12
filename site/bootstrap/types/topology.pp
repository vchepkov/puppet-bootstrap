# HA server layout; no replica means a standalone server
type Bootstrap::Topology = Struct[{
  primary           => Stdlib::Fqdn,
  Optional[replica] => Optional[Stdlib::Fqdn],
}]
