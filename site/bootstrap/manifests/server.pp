# Configure puppet server
class bootstrap::server (
  Optional[Array[String]] $dns_alt_names = undef,
  Boolean $autosign                      = true,
  Optional[String] $environment          = undef,
  String $postgres_version               = '17',
) inherits bootstrap {
  include bootstrap::ha
  include bootstrap::enc

  # dnfmodule was deprecated in EL10
  if versioncmp ($facts['os']['release']['major'], '10') < 0 {
    package { 'postgresql-module':
      ensure   => disabled,
      name     => 'postgresql',
      provider => 'dnfmodule',
      before   => [Class['openvoxdb'], Class['postgresql::server']],
    }
  }

  # puppetlabs/postgresql ships only the x86_64 PGDG key
  if $facts['os']['architecture'] == 'aarch64' {
    Yumrepo <| title == 'yum.postgresql.org' or title == 'pgdg-common' |> {
      gpgkey => 'https://download.postgresql.org/pub/repos/yum/keys/PGDG-RPM-GPG-KEY-AARCH64-RHEL',
    }
  }

  $db_params = $bootstrap::ha::role ? {
    'primary' => { 'database_listen_address' => '0.0.0.0' },
    'replica' => {
      'manage_dbserver'    => false,
      'manage_database'    => false,
      'database_host'      => $bootstrap::ha::db_writer,
      'database_validate'  => false,
      'read_database_host' => 'localhost',
    },
    default   => {},
  }

  class { 'openvoxdb':
    manage_firewall         => false,
    listen_port             => 8080,
    disable_update_checking => true,
    postgres_version        => $postgres_version,
    *                       => $db_params,
  }

  class { 'bootstrap::ha::postgresql':
    postgres_version => $postgres_version,
  }

  # Replaces puppet::server::puppetdb, which hardcodes puppetlabs/puppetdb classes.
  class { 'openvoxdb::master::config':
    puppetdb_server             => $trusted['certname'],
    puppetdb_soft_write_failure => $bootstrap::ha::role != 'standalone',
    manage_storeconfigs         => false,
    restart_puppet              => false,
  }
  Class['openvoxdb::master::puppetdb_conf'] ~> Class['puppet::server::service']

  # The module writes a single URL; list the local PuppetDB first, then its peer.
  $puppetdb_urls = ([$trusted['certname']] + ($bootstrap::ha::servers - [$trusted['certname']])).map |$s| {
    "https://${s}:8081/"
  }
  Ini_setting <| title == 'puppetdbserver_urls' |> {
    value => $puppetdb_urls.join(','),
  }

  class { 'puppet':
    autosign              => $autosign,
    dns_alt_names         => $dns_alt_names,
    environment           => $environment,
    hiera_config          => "${settings::confdir}/hiera.yaml",
    runmode               => 'unmanaged',
    server                => true,
    server_foreman        => false,
    server_reports        => 'puppetdb',
    server_storeconfigs   => true,
    agent_server_list     => $bootstrap::ha::servers,
    ca_server             => $bootstrap::ha::ca_server,
    server_ca             => $bootstrap::ha::is_ca,
    server_ca_crl_sync    => !$bootstrap::ha::is_ca,
    server_external_nodes => $bootstrap::enc::script,
  }
  Class['bootstrap::enc'] -> Class['puppet::server::service']

  include bootstrap::ha::ca_sync

  # workaround for choria expecting puppet in PATH
  file { '/usr/bin/puppet':
    ensure => 'link',
    target => '/opt/puppetlabs/bin/puppet',
  }
}
