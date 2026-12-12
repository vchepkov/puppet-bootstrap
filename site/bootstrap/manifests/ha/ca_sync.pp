# Mirror the CA and eyaml keys from the CA server to a non-CA replica
class bootstrap::ha::ca_sync {
  $dir = '/etc/puppetlabs/puppetserver'

  file { $settings::fileserverconfig:
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => "# Managed by Puppet\n[ha_sync]\n  path ${dir}\n",
    notify  => Class['puppet::server::service'],
  }

  if $bootstrap::ha::role == 'replica' and !$bootstrap::ha::is_ca {
    ['ca', 'keys'].each |$d| {
      file { "${dir}/${d}":
        ensure    => directory,
        source    => "puppet:///ha_sync/${d}", # lint:ignore:puppet_url_without_modules
        recurse   => true,
        owner     => 'puppet',
        group     => 'puppet',
        mode      => '0640', # directories get x where r is set
        backup    => false,
        show_diff => false,
        require   => Class['puppet::server::install'],
        before    => Class['puppet::server::service'],
      }
    }
  } else {
    file { "${dir}/keys":
      ensure  => directory,
      owner   => 'puppet',
      group   => 'puppet',
      mode    => '0750',
      require => Class['puppet::server::install'],
    }
  }
}
