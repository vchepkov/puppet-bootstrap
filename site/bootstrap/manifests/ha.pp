# HA topology shared by the puppet servers
class bootstrap::ha (
  Stdlib::Fqdn $primary                                   = 'primary.localdomain',
  Optional[Stdlib::Fqdn] $replica                         = undef,
  Optional[Stdlib::IP::Address::V4::Nosubnet] $replica_ip = undef,
  Sensitive[String[1]] $replication_password              = Sensitive('replicator'),
) {
  $role = $replica ? {
    undef   => 'standalone',
    default => $trusted['certname'] ? {
      $primary => 'primary',
      $replica => 'replica',
      default  => fail("${trusted['certname']} is neither HA primary nor replica"),
    },
  }

  if $role == 'primary' and $replica_ip =~ Undef {
    fail('bootstrap::ha::replica_ip is required with a replica')
  }

  $members = [$primary, $replica].filter |$s| { $s =~ NotUndef }

  # ENC parameter from local state on the compiling server; only a promoted replica sets it.
  $promoted  = $replica =~ NotUndef and getvar('ha_promoted') == true
  $servers   = $promoted ? { true => [$replica], default => $members }
  $ca_server = $promoted ? { true => $replica, default => $primary }
  $is_ca     = $role ? {
    'primary' => !$promoted,
    'replica' => $promoted,
    default   => true,
  }
  $db_writer = ($role == 'replica' and !$promoted) ? { true => $primary, default => 'localhost' }
}
