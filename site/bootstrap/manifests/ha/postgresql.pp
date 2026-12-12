# Postgres streaming replication from primary to replica
class bootstrap::ha::postgresql (
  String $postgres_version = '17',
  String $user             = 'replicator',
  String $slot             = 'replica',
) {
  case $bootstrap::ha::role {
    'primary': {
      postgresql::server::role { $user:
        replication   => true,
        password_hash => postgresql::postgresql_password(
          $user, $bootstrap::ha::replication_password, true, 'scram-sha-256'
        ),
      }

      postgresql::server::pg_hba_rule { 'replication from replica':
        type        => 'host',
        database    => 'replication',
        user        => $user,
        address     => $bootstrap::ha::replica, # needs matching reverse DNS
        auth_method => 'scram-sha-256',
      }

      # Caps WAL retained for a dead replica.
      postgresql::server::config_entry { 'max_slot_wal_keep_size':
        value => '2GB',
      }

      # postgresql_replication_slot needs psql in PATH, absent on the first apply.
      postgresql_psql { "create replication slot ${slot}":
        command => "SELECT pg_create_physical_replication_slot('${slot}')",
        unless  => "SELECT 1 FROM pg_replication_slots WHERE slot_name = '${slot}'",
        require => Class['postgresql::server::service'],
      }
    }
    'replica': {
      class { 'postgresql::globals':
        manage_dnf_module   => false,
        manage_package_repo => true,
        version             => $postgres_version,
      }

      class { 'postgresql::server':
        ip_mask_allow_all_users => '0.0.0.0/0',
        password_encryption     => 'scram-sha-256',
        needs_initdb            => false,
      }

      # Avoids PuppetDB read queries being cancelled by recovery conflicts.
      postgresql::server::config_entry { 'hot_standby_feedback':
        value => 'on',
      }

      $pgpass  = '/var/lib/pgsql/.pgpass'
      $datadir = $postgresql::server::datadir
      $pw      = $bootstrap::ha::replication_password.unwrap

      file { $pgpass:
        ensure    => file,
        owner     => 'postgres',
        group     => 'postgres',
        mode      => '0600',
        show_diff => false,
        content   => Sensitive("${bootstrap::ha::primary}:5432:replication:${user}:${pw}\n"),
        require   => Class['postgresql::server::install'],
      }

      # -R writes standby.signal and primary_conninfo; walreceiver reads .pgpass.
      exec { 'pg_basebackup':
        command     => "${postgresql::params::bindir}/pg_basebackup -h ${bootstrap::ha::primary} -U ${user} -D ${datadir} -R -S ${slot} -X stream",
        user        => 'postgres',
        cwd         => '/var/lib/pgsql',
        environment => ["PGPASSFILE=${pgpass}"],
        creates     => "${datadir}/PG_VERSION",
        timeout     => 1800,
        require     => [File[$pgpass], Class['postgresql::server::initdb']],
        before      => Class['postgresql::server::config'],
      }

      Class['postgresql::server'] -> Class['openvoxdb::server']
    }
    default: {}
  }
}
