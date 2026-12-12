# External node classifier for the puppet servers
#
# @param dir data directory; nodes.yaml is managed, local.d/*.yaml is host-local state
# @param script ENC executable
# @param defaults classes/parameters for every node; ha_topology is added
# @param nodes per-certname classes/parameters, merged over the HA server entries
class bootstrap::enc (
  Stdlib::Absolutepath $dir    = '/etc/puppetlabs/enc',
  Stdlib::Absolutepath $script = '/usr/local/bin/puppet-enc',
  Hash $defaults               = {},
  Hash[Stdlib::Fqdn, Hash] $nodes = {},
) {
  include bootstrap::ha

  $servers = Hash($bootstrap::ha::servers.map |$s| {
    [$s, { 'parameters' => { 'server_role' => 'puppetserver' } }]
  })

  # Persists the current layout, so a server compiling for itself or for agents agrees with the primary.
  $layout     = $bootstrap::ha::layout.filter |$k, $v| { $v =~ NotUndef }
  $parameters = get($defaults, 'parameters', {}) + { 'ha_topology' => $layout }

  file { [$dir, "${dir}/local.d"]:
    ensure => directory,
    owner  => 'root',
    group  => 'root',
    mode   => '0755',
  }

  file { "${dir}/nodes.yaml":
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => stdlib::to_yaml({
      'defaults' => $defaults + { 'parameters' => $parameters },
      'nodes'    => $servers + $nodes,
    }),
  }

  file { $script:
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0755',
    content => epp("${module_name}/puppet-enc.epp", { dir => $dir }),
  }
}
