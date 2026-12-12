# HA server layout; no replica means a standalone server
type Bootstrap::Topology = Struct[{
  primary              => Stdlib::Fqdn,
  Optional[replica]    => Optional[Stdlib::Fqdn],
  Optional[replica_ip] => Optional[Stdlib::IP::Address::V4::Nosubnet],
}]
