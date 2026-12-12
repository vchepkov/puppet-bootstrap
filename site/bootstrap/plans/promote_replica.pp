# Promote the HA replica to primary
#
# @param replica replica certname
# @param primary old primary certname
# @param postgres_version PostgreSQL major version
# @param force promote even if the primary still answers
plan bootstrap::promote_replica (
  Stdlib::Fqdn $replica    = 'replica.localdomain',
  Stdlib::Fqdn $primary    = 'primary.localdomain',
  String $postgres_version = '17',
  Boolean $force           = false,
) {
  $target  = get_target($replica)
  $bindir  = "/usr/pgsql-${postgres_version}/bin"
  $datadir = "/var/lib/pgsql/${postgres_version}/data"
  $psql    = "runuser -u postgres -- ${bindir}/psql -tAc"

  unless $force {
    $probe = run_command("timeout 5 bash -c '</dev/tcp/${primary}/8140'", $target, '_catch_errors' => true)
    if $probe.ok {
      fail_plan("${primary} still answers on 8140; stop it or pass force=true")
    }
  }

  $recovery = run_command("${psql} 'SELECT pg_is_in_recovery()'", $target).first['stdout'].strip
  if $recovery == 't' {
    run_command("runuser -u postgres -- ${bindir}/pg_ctl promote -w -D ${datadir}", $target)
  }

  # Read by the replica's ENC; makes every catalog it compiles use the promoted topology.
  $enc_file = '/etc/puppetlabs/enc/local.d/ha_promoted.yaml'
  write_file("defaults:\n  parameters:\n    ha_promoted: true\n", $enc_file, $target)
  # file_transfer creates it 0600 root; puppetserver runs the ENC as puppet.
  run_command("chmod 0644 ${enc_file}", $target)

  run_command("/opt/puppetlabs/bin/puppet config set server_list ${replica} --section main", $target)
  # Exit code 2 means changes were applied.
  run_command('/opt/puppetlabs/bin/puppet agent -t; rc=$?; [ $rc -eq 0 ] || [ $rc -eq 2 ]', $target)

  out::message("${replica} promoted; rebuild ${primary} before rejoining it")
}
