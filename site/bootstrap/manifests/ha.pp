# HA topology shared by the puppet servers
#
# @param topology initial layout; the ENC parameter ha_topology overrides it
# @param replication_password postgres replication password
class bootstrap::ha (
  Bootstrap::Topology $topology              = { 'primary' => 'primary.localdomain' },
  Sensitive[String[1]] $replication_password = Sensitive('replicator'),
) {
  # Set by the promote/add_replica plans via the ENC, so roles change without a code deploy.
  $layout     = assert_type(Bootstrap::Topology, getvar('ha_topology', $topology))
  $primary    = $layout['primary']
  $replica    = $layout['replica']
  $replica_ip = $layout['replica_ip']

  $role = $replica ? {
    undef   => 'standalone',
    default => $trusted['certname'] ? {
      $primary => 'primary',
      $replica => 'replica',
      default  => fail("${trusted['certname']} is neither HA primary nor replica"),
    },
  }

  if $role == 'primary' and $replica_ip =~ Undef {
    fail('HA replica_ip is required with a replica')
  }

  $servers   = [$primary, $replica].filter |$s| { $s =~ NotUndef }
  $ca_server = $primary
  $is_ca     = $role != 'replica'
  $db_writer = $role ? { 'replica' => $primary, default => 'localhost' }
}
